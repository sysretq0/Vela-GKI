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
keeping affected layouts compatible; it must be checked with a full LTO
build, strict KMI gate, struct-offset comparison against stock
android12-5.10, and real-device testing with zram/swap and memcg activity.

If MGLRU causes reclaim or cgroup problems, disable it at runtime with
`echo 0 > /sys/kernel/mm/lru_gen/enabled` and report a dmesg trace.

## Device status

Tested on device (2026-12-29): MGLRU worked well with this older v14 backport;
the known limitations above still apply.
