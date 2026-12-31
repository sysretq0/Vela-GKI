# MGLRU on Vela-GKI 5.10

Vela-GKI carries a backport of the Multi-Gen LRU (MGLRU) reclaim
implementation for Android 12 / Linux 5.10.

Status on 6.1/6.12: MGLRU is native upstream in both trees and enabled via
`CONFIG_LRU_GEN=y`/`CONFIG_LRU_GEN_ENABLED=y`; this document describes only the
5.10 backport and its ABI constraints.

## Provenance

- Base: Google Android Common Kernel backport of Yu Zhao's MGLRU v14
  series, originally shipped on `android13-5.10` (including Android
  speculative-fault, low-swap and swap-full adjustments and the
  `ANDROID: GKI: MGLRU ABI Fixup` work).
- Additional GKI ABI-restoration commits for `android12-5.10` from
  `lifeats666ln/kernel_common-5.10`: new MGLRU members are appended to
  the affected structs, per-lruvec state is stored at the tail of
  `mem_cgroup_per_node` / `pglist_data` instead of inside `struct lruvec`,
  per-mm state is allocated separately and referenced through
  `mm_struct`'s `ANDROID_KABI_RESERVE(1)` slot, and new members/includes
  are hidden from genksyms so existing symbol CRCs stay stable.
- Extra fixes ported on top of that tree:
  - `android13-5.10`: MGLRU `inc_min_seq()` race (`df2ac088e`), per-zone
    reclaim (`61d784111`), skip ineligible CMA pages (`a759d58f4`).
  - mainline: no stack pointers for PUD/PMD page-table walks
    (`65a9bf08a3e`), avoid `nr_scanned` underflow/div-by-zero in
    `evict_pages()` (`8b671fe1a87`).
  - mainline `5da226dbfce3` (patch 0090): classic-LRU `isolate_lru_pages()`
    also skips MIGRATE_CMA pages when the allocation context cannot use them;
    the helper already existed in the MGLRU backport for `page_inc_gen()`.
    Runtime fallback: `echo 0 > /sys/kernel/mm/lru_gen/enabled` exercises the
    classic path covered by patch 0090.

## Configuration and runtime

- `CONFIG_LRU_GEN=y`
- `CONFIG_LRU_GEN_ENABLED=y` (MGLRU is enabled by default)
- Runtime kill switch: `/sys/kernel/mm/lru_gen/enabled`
  (expected value is `0x0003`: main switch + leaf accessed-bit clearing;
  the non-leaf bit `0x0004` is not enabled, so don't expect `0x0007`.
  Write `0` to fall back to the classic active/inactive LRU)
- Root-only debugfs: `/sys/kernel/debug/lru_gen` (working-set estimation
  and proactive reclaim)

## Known limitations

This is a 5.10 page-based backport based on the 2022 MGLRU v14 code, not
the current mainline MGLRU. Newer upstream MGLRU fixes that depend on
post-v14 refactors (folio conversion, LRU-refs rework, memcg reparenting
infrastructure, large-folio handling, 2025 workingset/reclaim rework) are
**not** included. In particular, newer fixes for memcg lifetime during
reclaim/migration, `memcg_lru` locking, and several protection/watermark
and accounting corrections from 2023-2026 mainline are still missing.

The ABI-restoration approach relies on `#ifndef __GENKSYMS__` hiding and
keeping affected layouts compatible. 5.10 builds CRCs with genksyms, so
the guards are effective there; the audit above records the offset check
against stock. Re-run that audit (and a full LTO build) before extending
the guard to any additional ABI-visible type.

If MGLRU causes reclaim or cgroup problems, disable it at runtime with
`echo 0 > /sys/kernel/mm/lru_gen/enabled` and report a dmesg trace.

## ABI / layout audit

Audited 2026-12-31 against the CI-built 5.10 `vmlinux` `.BTF` (run
52984820640, commit `e95e172`) and the stock android12-5.10 ABI XML at
pin `5d61024e` (`android/abi_gki_aarch64.xml`):

| struct | stock | Vela | offset check |
|---|---:|---:|---|
| `task_struct` | 4736 B | 4736 B | all named offsets unchanged; `in_lru_fault` is bit 11336 in the existing bitfield padding before `atomic_flags` (bit 11392); slot 6 is the SYSVIPC pointer at its existing offset |
| `mm_struct` | 952 B | 952 B | `ANDROID_KABI_USE(1, lru_gen)` replaces reserve slot 1; no size/offset change |
| `lruvec` | 136 B | 136 B | unchanged |
| `mem_cgroup` | 2944 B | 2944 B | unchanged |
| `page` | 64 B | 64 B | unchanged layout |
| `mem_cgroup_per_node` | 648 B | 1736 B (+1088) | every existing member offset unchanged; `lrugen`/`mm_state`/`mm_list` appended at bits 5184/12736/13696 |
| `pglist_data` | 5696 B | 6912 B (+1216) | every existing member offset unchanged; `mm_walk`/`lrugen`/`mm_state` appended at bits 45504/46784/54336 |
| `reclaim_state` | 8 B | 16 B (+8) | `reclaimed_slab` still at offset 0; `mm_walk` appended at bit 64 |

Conclusion: no existing member offset moved or shrank; the `task_struct`
and `mm_struct` ABI layouts are unchanged; the only growth is appended MGLRU
state in internal node/reclaim structs, hidden from genksyms by the documented
guards. Full CI build and strict KMI gate pass; device testing was reported
on 2026-12-29. The remaining documented risk is a vendor module that embeds
or allocates `mem_cgroup_per_node`, `pglist_data`, or `reclaim_state` by
value (they are internal MM containers and no stock module is expected to).

## Device status

Tested on device (2026-12-29): MGLRU worked well with this older v14 backport;
the known limitations above still apply.
