# Compression and mm backport candidates (CloudFox-Kernel survey)

> Status: 5.10 series through 0200 (Reflex CPUFreq) plus the Droidspaces config set and NetHunter/KernelSU integration; latest 5.10 on-device validation was 2026-12-29 (BORE default off after heat regression). Pre-reflex features missing from 6.1/6.12 have been propagated where applicable (see "6.1/6.12 propagation" below); the KernelSU kernel side (`sysretq0/KernelSU` fork, pinned in `versions/*.conf`) and NetHunter built-ins are included on all three series. Backport sources
> are our own CloudFox-Kernel
> (https://github.com/CloudFox-INC/CloudFox-Kernel) branch
> `android12-5.10-cloudfox` (73 commits ahead of its
> `android12-5.10-stable` base) plus the upstream mainline commits cited
> below. CloudFox-Kernel is maintained by the same author as Vela-GKI
> (CoreShift), so it is documented as provenance, not third-party credit.
> BPF backports (0040-0055) are covered in `docs/ANDROID17-QPR2-BPF.md`.

KMI-safe, high-quality backports for Vela-GKI 5.10. What was picked, what
was rejected, and why.

## KMI rules for android12-5.10 GKI

`build.config.gki.aarch64` in the 5.10 tree sets:

- `KMI_SYMBOL_LIST=android/abi_gki_aarch64` plus `ADDITIONAL_KMI_SYMBOL_LISTS`
  (`android/abi_gki_aarch64_*`), `ABI_DEFINITION=android/abi_gki_aarch64.xml`
- `TRIM_NONLISTED_KMI=1`, `KMI_SYMBOL_LIST_STRICT_MODE=1`, `KMI_ENFORCED=1`

Only exported symbols in those symbol lists stay in vmlinux's ksymtab, and
their CRCs must not change. Everything else that is `EXPORT_SYMBOL`ed is
trimmed, and all type/layout ABI checked against the XML must match.

Checked against `android/abi_gki_aarch64*` and `android/abi_gki_aarch64.xml`:

- No `ZSTD_*`, `zstd_*`, `lz4_*`, or `xz_dec*` symbols are in
  any list. The old `ZSTD_*` exports can be replaced and the new `zstd_*`
  exports trimmed; in-tree zstd users in gki_defconfig (crypto/zstd=y,
  f2fs=y + compression, pstore=y) are built-in and link regardless.
- `lzo1x_1_compress`, `lzo1x_decompress_safe`, `lzorle1x_1_compress` ARE in
  the lists (used by vendor zram). The LZO patch keeps their prototypes and
  behaviour untouched, so their CRCs are unchanged; the new `*_safe` exports
  are not in the lists and are trimmed.
- zram/zsmalloc are not enabled in gki_defconfig. A generic GKI `Image` does
  not ship zram; devices use the stock vendor `zram.ko` from vendor_dlkm, so
  zram driver changes in the kernel tree would not ship via Vela-GKI.

## Shipped in this series

| Patch | Upstream | Notes |
|---|---|---|
| 0060 | `cf30f6a5f0c6` lib: zstd: Add kernel-specific API (v6.11) | Ports crypto/zstd, btrfs, f2fs, incfs, pstore, squashfs, decompress_unzstd to the `zstd_*` kernel API. Rebased to 5.10.276 f2fs (`dic->sbi`) context. |
| 0062 | `4ff23a6547b8` f2fs: set zstd compress level correctly | The API conversion passed `F2FS_ZSTD_DEFAULT_CLEVEL` instead of the configured level; includes the upstream `set_compress_context()` follow-up that records `compress_level` for ZSTD too (lifeats666ln commit `2123f8daa93a`). |
| 0064 | `65d1f5507ed2` zstd: Import upstream v1.5.7 (v6.15) + fixes | Full split-layout v1.5.7 import (`common/`, `compress/`, `decompress/`, `*_module.c`) plus `decompress_sources.h`, `ZSTD_COMMON` split and follow-up fixes (`0a8ea235837c`, `ae8d67b2117f`, `1974990cca43`, `7416cdc9b9c1`, `637a642f5ca5`, `780f6a9afe8b`, `038505c41f0a`, `77618db34645`). Final files match mainline `linux/master` except `asm/unaligned.h` for 5.10 and three whitespace cleanups. Frame format/xxh64 unchanged. |
| 0070 | `cc47f07234f7` crypto: lzo: Fix compression buffer overrun (CVE-2025-38068) + `15ee9666c195` lib/lzo: check output space before writing the RLE header | Bounded `*_safe` compressors used by crypto lzo/lzo-rle; fs callers keep fast path. CloudFox's `bff722049a` misses the Oct 2026 follow-up fix (RLE 2-byte header written before bounds check); this series includes it. |
| 0075 | `4b62813f5e7d` xz: Add ARM64 BCJ filter (v6.2) | Adds `XZ_DEC_ARM64` (default y). Low practical impact on Android boot (boot image is not xz), but small and KMI-safe. |
| 0080 | `6496bcf69297` arm64: mm: Don't remap pgtables per-cont(pte\|pmd) block | Fixmap each pte/pmd table once instead of once per 16-entry cont block; removes 31 TLBIs/table during linear map creation. |
| 0085 | `8199762f2ab1` arm64: mm: Batch dsb and isb when populating pgtables | Defers DSB/ISB until after the whole pte table is written (uses `set_pte_nosync()` + existing `pte_clear_fixmap()` barrier). |
| 0090 | `5da226dbfce3` mm: skip CMA pages when they are not available | Adds the classic-LRU `isolate_lru_pages()` call site; `skip_cma()` already exists in Vela's MGLRU backport (patch 0028), which uses it in `page_inc_gen()`. Avoids unproductive CMA reclaim and premature OOM on CMA-heavy SoCs. No duplicate helper. |
| 0100 | `4bf2d2744e64` clk: Use hashtable for global clk lookups | Replaces the recursive tree walk in `clk_core_lookup()` with a hashtable; speeds up clk registration/boot on clock-heavy SoCs. `struct clk_core` is private to `drivers/clk/clk.c`; no exported symbol or ABI-visible type changes. |
| 0110 | post-5.10.276 ext4/jbd2 fixes | 16 upstream fixes (readdir 32-bit truncation, inline-data `e_value_offs` bounds, `ext4_xattr_set_entry()` OOB memmove, fast-commit replay validation/errors, migration extent/error handling, buffer_head leak, shrinker accounting, GROUP_ADD UAPI bounds). |
| 0115 | post-5.10.276 f2fs fixes | 4 upstream fixes (page_mkwrite i_size race, compressed-block CP persistence, IPU submit accounting, readonly segment checks). |
| 0120 | post-5.10.276 VFS/FUSE/overlay fixes | 22 upstream fixes across fuse, overlayfs, namei, proc, super/VFS, fscrypt, eventpoll and virtiofs (UAF, bounds, lookup/remount and readdiredge cases). |
| 0125 | post-5.10.276 ext4 migration fixes | Follow-ups to `ad82c63eed77` in 0110 completing partial-migration / extent-tree ownership cleanup. |
| 0130 | BORE 7.0.0 (`firelzrd/bore-scheduler`) | 5.10 CFS backport derived from the `android12-5.10` CFS port in `riza220201/itel-rs4-kernel`; EEVDF-only features are omitted. Per-task state is a kmalloc'd `struct bore_ctx` referenced by one `sched_entity` KABI reserve slot, leaving slots 2-4 free. Compiled in via `features.fragment` but **runtime default off** (`kernel.sched_bore=0`) after device testing showed higher heat; opt in with `echo 1 > /proc/sys/kernel/sched_bore`. |
| 0140 | `bf69bad38cf6` / `a0eb2da92b71` futex_waitv | Backports syscall 449 (`futex_waitv`) and futex_wait_multiple helpers to the 5.10 futex core; no KABI slot. |
| 0142 | arm64 compat futex_waitv | Adds syscall 449 to `arch/arm64/include/asm/unistd32.h` and bumps `__NR_compat_syscalls` to 450 so 32-bit processes reach `futex_waitv`; no KABI impact. |
| 0145 | POSIX_MQUEUE KABI adaptation | Moves `user_struct.mq_bytes` into `ANDROID_KABI_RESERVE(1)` via `ANDROID_KABI_USE`; enables `CONFIG_POSIX_MQUEUE=y`, `CONFIG_POSIX_MQUEUE_SYSCTL=y`, `CONFIG_IPC_NS=y`. Slot 2 stays free. |
| 0150 | single-slot SYSVIPC KABI adaptation | Replaces inline `sysvsem`/`sysvshm` with one `task_struct` slot (`ANDROID_KABI_USE(6, struct sysvipc_state *sysvipc)`), allocated per task; enables `CONFIG_SYSVIPC=y`, `CONFIG_SYSVIPC_SYSCTL=y`, `CONFIG_IPC_NS=y`. Slots 3-5, 7-8 stay reserves. |

All patches apply cleanly to the pinned ACK commit
(`5d61024e7d2e8ef69dfa5406dd20dc91c28b7f95`) in series order; the bootstrap
now fails hard if any patch does not apply or is not verifiably already
applied. No existing KMI-listed symbol or CRC changes. The strict KMI build
gate passed in GitHub Actions run `52529928243` for `v2.0.0` (2026-12-29);
each push is rebuilt with the same gate.

Filesystem fixes 0110-0125 are backported from
`lifeats666ln/kernel_common-5.10` (`android12-5.10`) post-5.10.276 commits,
preserving their upstream commit provenance in each `.msg`. They cover
ext4, f2fs, fuse, overlayfs, VFS/namei/proc, fscrypt and jbd2/eventpoll;
WildKernels' non-upstream filesystem tuning patches and the EROFS ARM64 LZ4
ASM path were intentionally not taken.

## BORE scheduler (0130)

BORE 7.0.0 by Masahito Suzuki (`firelzrd/bore-scheduler`) is backported to
the 5.10 CFS scheduler using the `android12-5.10` CFS adaptation from
`riza220201/itel-rs4-kernel` (5.10 branch) as the starting point. Upstream
EEVDF-only pieces (slice protection, deadline rescaling, sleep credit, futex
placement, base-slice tuning) have no CFS counterpart and are not carried.
The per-task BORE state is a separately allocated `struct bore_ctx` referenced
by a single pointer in `sched_entity`'s KABI reserve slot 1; slots 2-4 remain
reserved. On-device testing (2026-12-29) showed higher heat with BORE, so it
is compiled in but **disabled by default** (`kernel.sched_bore=0`); opt in
with `echo 1`. See `docs/BORE.md`.

### Other device validation results (2026-12-29)

- BBRv3: worked great.
- Droidspaces: worked.
- Android 17 QPR2 BPF compatibility: worked on device.
- MGLRU (older v14 backport): worked well; known limitations remain in
  `docs/MGLRU.md`.
- clk global lookup: boot is noticeably faster.

## 6.1/6.12 propagation

The 5.10 series is the source for the pre-reflex parity pass:

- **6.1** — ported `0100` clk hashtable (`0060`), `0075` XZ ARM64 BCJ
  (`0062`), `0080`+`0085` arm64 pgtables (`0064`), the remaining `0190`
  cpuset v2-mode fix (`0066`), `0064` zstd v1.5.7 (`0068`), and Reflex
  `0200` (`0070`). LZO safe compressor, CMA skip, `futex_waitv`, MGLRU,
  binder dbitmap, FUSE-BPF and the overlayfs/nf_log parts of `0190` were
  already present upstream. BORE `0130` (CFS-only, 6.1 is EEVDF) is not
  ported.
- **6.12** — ported zstd v1.5.7 (`0068`), the cpuset v2-mode fix (`0066`) and
  Reflex `0200` (`0070`, with 6.12 effective_cpu_util/RCU Energy Model
  adaptation). XZ ARM64 BCJ, arm64 pgtables, clk hashtable, LZO safe
  compressor, CMA skip, binder dbitmap, `futex_waitv`, MGLRU, FUSE-BPF and
  overlayfs/nf_log fixes are already upstream. BORE `0130` (EEVDF port) is
  not ported.
- 6.12 uses stock Clang r536225 (Clang 19): Clang 24 exposes legacy
  `gendwarfksyms` comma differences and a canonical gendwarfksyms fix changes
  103 STG CRCs; see the 6.12 README/ROADMAP notes.

## Droidspaces compatibility

Vela-GKI carries the GKI-safe Droidspaces configuration set in
`features.fragment`: `SYSVIPC`, `POSIX_MQUEUE`, `IPC_NS`, `PID_NS`,
`DEVTMPFS`, `NETFILTER_XT_MATCH_ADDRTYPE`, plus optional `USER_NS`,
`MACVLAN`, IPv6 NAT, UFW/Fail2Ban netfilter options and `TMPFS_XATTR` /
`TMPFS_POSIX_ACL`. ABI-safety comes from the SYSVIPC slot-6 pointer and the
POSIX_MQUEUE `user_struct` slot-1 field; the Droidspaces kernel layout patches
are therefore not applied (and their 6-7-8 layout patch would conflict with
Vela's slot-6 pointer). `CFS_BANDWIDTH` and `CGROUP_PIDS` remain disabled
because enabling them changes GKI layouts/CRCs and would require rebuilding
all vendor modules. Use the Droidspaces app's Requirements check after boot
to confirm all probes pass.

## Known limitations

- **NTSync permissions:** to make `/dev/ntsync` usable with stock Android
  ueventd/SELinux policies, the driver's delayed fixup sets it to `0666` and
  relabels it `u:object_r:gpu_device:s0` with `__vfs_setxattr_noperm()`. This
  is a pragmatic generic-kernel tradeoff rather than proper policy ownership;
  vendor images with an NTSync sepolicy/ueventd rule should own the node.
  It does not change KMI or exports.
- **BORE:** compiled in but off by default after on-device heat regression
  (`kernel.sched_bore=0`; opt in with `echo 1`).
- **FUSE-BPF:** compiled out for stock Android behavior; present for future
  opt-in work and untested on device.

## Rejected / not applicable

- **LZ4KD / LZ4KDR codecs** (`21154b1f02`, `f4fceeb79a`, `e904ad926a`):
  Huawei-derived out-of-tree LZ4 variants with no upstream review, unclear
  provenance, and they only plug into zram's comp backend (not built in GKI).
  Reject.
- **zram recompression / multi-zcomp / ZRAM-IR 1.2** (`eae7ca1270` ..
  `7839625b0c`, ~725 lines of zram_drv.c): mixes upstream 6.11 zram
  recompression backports with FROMLIST and an out-of-tree "immediate
  recompression" patch. Large, touches zram only, and zram is not built into
  GKI (vendor module owns it). Not useful for the generic zip.
- **zram/zsmalloc fixes** (`346a56af2d`, `9c92391611`, `f9f7acaec8`,
  `11feacb870`): same reason - zram/zsmalloc are not in gki_defconfig.
- **sched/cass** (10 commits), **le9uo** (3 commits): out-of-tree projects,
  not upstream-reviewed backports; the user-visible policy/behaviour changes do
  not belong in a generic GKI kernel. KernelSU is imported separately from the
  Vela fork (`sysretq0/KernelSU`) by bootstrap on all three series
  (`kernel/setup.sh --copy --no-update`; manager userspace not bundled).
  (Reflex CPUFreq is adopted separately as patch `0200`; see `docs/ROADMAP.md`.)
- **LZ4 core update**: CloudFox's branch has no LZ4 core update; 5.10.276
  already has the upstream LZ4 fixes through 2022 (including
  `LZ4_decompress_safe_partial` OOB fix). Mainline `lib/lz4` has only header
  moves/export additions since. Nothing worth taking here.
- **sign-file/extract-cert PKCS#11** (`d397d155ce`): host build tooling, not
  kernel runtime; not needed for Vela's CI.

## Remaining candidates (evaluated, not enabled)

- `4bfe456daf` ANDROID: mm: do not allow file-backed pages from CMA: touches
  `mm/compaction.c` + `mm/internal.h`; needs review against 5.10 MGLRU and
  overlaps the CMA-skip benefit already shipped. Skip.
- `aef3a5543b` rcu: Reduce synchronize_rcu() latency (report GP kthread CPU QS
  early): core RCU change, higher regression risk than value for a generic
  phone kernel. Skip.
- `2db60e6779` kallsyms: Improve kallsyms_lookup_name() performance: touches
  `scripts/kallsyms.c` + `kernel/kallsyms.c`; low risk but low payoff once
  boot is over. Skip.
- `7833488d12` / `95e2b8f04b` ANDROID: GKI ABI padding for SYSVIPC /
  POSIX_MQUEUE: KABI overlays that keep frozen offsets using task_struct /
  user_struct reserve slots. Conditional: worth adding only if enabling
  CONFIG_SYSVIPC and CONFIG_POSIX_MQUEUE for containers (Droidspaces);
  otherwise no-op.

## Provenance and credits

All patches retain the original upstream author/commit attribution in the
`patches/*.msg` files. CloudFox-Kernel (`android12-5.10-cloudfox`) is the
maintainer's own staging tree and is referenced only as the branch the
backports were prepared/audited on. Self-credit is optional; the upstream
authors listed above are the ones to credit.
