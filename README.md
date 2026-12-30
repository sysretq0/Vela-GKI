# Vela-GKI 5.10

A generic GKI 2.0 kernel for Android devices running a 5.10 kernel, built from
[Android Common Kernel](https://android.googlesource.com/kernel/common/)
`android12-5.10-lts` with Clang 24 and the BPF/BTF stack enabled.

The kernel keeps the stock GKI KMI and is packaged with AnyKernel3, so it can
be flashed over the stock boot partition of a compatible device without
touching vendor modules or the vendor_boot image.

## Device status

The latest build (2026-12-29) including the filesystem backports, BORE 7.0.0,
`futex_waitv`, POSIX message queues, single-slot SYSVIPC and the Droidspaces
configuration boots successfully to the home screen on device. Device-tested
results: BBRv3 worked great, Droidspaces worked, Android 17 QPR2 BPF
compatibility worked, MGLRU worked well, and the clk global lookup made boot
noticeably faster. BORE 7.0.0 tested poorly (higher heat) and is now compiled
in but disabled by default. Reflex 0.4.0 was tested on device by the
maintainer. The post-v2.2.0 patch/CI cleanup commits are statically checked
only; their build/device retest is pending. See `docs/TESTING.md` for the
remaining matrix.

## Features

- Linux 5.10.276 Android Common Kernel (`android12-5.10-lts`, KMI generation 9)
- Built with AOSP Clang 24.0.1 (`r639965`); ThinLTO for manual builds, full LTO for tagged releases
- BPF/BTF stack: `CONFIG_DEBUG_INFO_BTF`, BPF events, kprobe/uprobe events
- Android 17 QPR2 (and 16 QPR2) BPF compatibility: 5.15 netns-cookie and
  bind-flag helper backports plus a loader-only 5.15 `uname` override, so
  a stock QPR2 ROM boots on 5.10 (see `docs/ANDROID17-QPR2-BPF.md`)
- BBRv3 + PLB congestion control by default; CAKE, ipset and netfilter helpers
- NTSync (`/dev/ntsync`) built in for Wine/Proton/Box64/FEX
- MGLRU reclaim backport (enabled by default; see `docs/MGLRU.md` for scope and limitations)
- Post-5.10.276 filesystem correctness/security backports (ext4, f2fs, FUSE, overlayfs, VFS/namei/proc, fscrypt)
- BORE 7.0.0 scheduler backport for CFS (burst-oriented responsiveness; compiled in but disabled by default after device testing showed higher heat; `echo 1 > /proc/sys/kernel/sched_bore` enables it; see `docs/BORE.md`)
- `futex_waitv()` syscall (449) for Wine/Proton/Box64 multi-futex waits
- POSIX message queues, System V IPC and IPC namespaces, enabled using one `user_struct` KABI slot and one `task_struct` KABI slot
- Droidspaces-ready kernel configuration: PID/UTS/IPC/NET/user namespaces, devtmpfs, macvlan, IPv6 NAT, UFW/Fail2Ban netfilter options and tmpfs ACL/xattr (`CFS_BANDWIDTH`/`CGROUP_PIDS` left off because they break GKI kABI)
- Configurable default `vm.max_map_count` (1048576 in `features.fragment`) for Wine/Proton/Winlator
- ADIOS 4.0.0-rc1 (Adaptive Deadline I/O Scheduler) built in, opt-in per device (`echo adios > /sys/block/<dev>/queue/scheduler`); default scheduler unchanged
- Reflex CPUFreq governor 0.4.0 (5.10 backport) built in, selectable via `scaling_governor` (`reflex`); default governor remains schedutil (S666LN DT selects reflex)
- Binder descriptor bitmap lookup (upstream `15d9da3f818c`), bitmap kept in `binder_proc_ext` so `binder_proc` KMI layout is unchanged
- Container security backports: overlayfs cross-sb copy check (CVE-2026-68448), cpuset v2-mode race (CVE-2026-98972), nfnetlink_log/nf_log pre_exit teardown (CVE-2026-93288)
- CMA reclaim: skip MIGRATE_CMA pages in classic reclaim when the context
  cannot use them (MGLRU path already covered by the MGLRU backport; patch 0090)
- Zstd 1.5.7 (upstream split-layout import) with the kernel `zstd_*` API;
  f2fs/squashfs/incfs/pstore/btrfs/crypto consumers updated (no KMI symbol
  touched; see `docs/BACKPORT-CANDIDATES.md`)
- LZO safe compressor (CVE-2025-38068) for crypto lzo/lzo-rle
- XZ ARM64 BCJ filter decoder (`CONFIG_XZ_DEC_ARM64`)
- arm64 page-table population batching (single fixmap per table, deferred
  DSB/ISB) for faster early boot
- clk global lookup hashtable (replaces tree walk in `clk_core_lookup()`;
  faster clk registration/boot on clock-heavy SoCs; internal to `clk.c`)
- FUSE-BPF (`CONFIG_FUSE_BPF`) backported to 5.10 but disabled by default
- Strict GKI KMI symbol check passing on every build
- Flashable AnyKernel3 zip (slot-aware, keeps boot ramdisk)

## Requirements

- An unlocked device running a 5.10 GKI kernel
- A custom recovery or Kernel Flasher for zip installation
- Back up your stock `boot` image before flashing

## Installation

1. Download `Vela-GKI-<version>-AnyKernel3.zip`.
2. Flash it with Kernel Flasher, TWRP, or Lineage recovery.
3. Reboot. If the device does not boot, restore your stock `boot` image.

## Building

```bash
./bootstrap-gki.sh

export PATH="$PWD/shim:$PATH"
BUILD_CONFIG_FRAGMENTS=gki-local.config \
BUILD_CONFIG=common/build.config.gki.aarch64 \
LTO=thin SKIP_VENDOR_BOOT=1 SKIP_EXT_MODULES=1 \
build/build.sh -j"$(nproc)"
```

Artifacts are written to `out/android12-5.10/dist/`.

`bootstrap-gki.sh` downloads only the repositories the build needs, fetches
AOSP Clang (`CLANG_VERSION`, default `r639965`), applies `patches/` to
`kernel/common` as commits, and writes `gki-local.config`.

BTF generation needs pahole 1.26 or newer (1.31 recommended). The GitHub
Actions workflow builds it automatically and packages the AnyKernel3 zip; a
local build needs a newer pahole on `PATH` and skipped BTF kinds for 5.10
(`--skip_encoding_btf_enum64 --skip_encoding_btf_decl_tag --skip_encoding_btf_type_tag`).

## Layout

```
bootstrap-gki.sh     source + toolchain bootstrap
btf.fragment         BPF/BTF kernel config fragment
features.fragment    NTSync / MGLRU kernel config fragment
net.fragment         BBRv3 / CAKE / netfilter config fragment
gki-local.config     build.sh overrides (clang pin, config merge)
patches/             kernel patches applied by bootstrap (+ .msg per patch, series)
docs/                feature/testing/KMI notes (see below)
anykernel.sh         AnyKernel3 install script
.github/workflows/   CI build + AnyKernel3 packaging
```

Docs: `docs/ANDROID17-QPR2-BPF.md` (QPR2 BPF gate/backports),
`docs/BACKPORT-CANDIDATES.md` (CloudFox-Kernel survey, compression/mm/clk
patches, KMI analysis), `docs/ROADMAP.md` (backport roadmap + kABI reserve
inventory), `docs/MGLRU.md`, `docs/BORE.md`, `docs/TESTING.md`.

## Credits

- [Android Common Kernel](https://android.googlesource.com/kernel/common/) and
  the upstream Linux authors/commits cited in `patches/*.msg` (zstd: Nick
  Terrell et al.; LZO: Herbert Xu, Sean Snider; XZ: Lasse Collin; arm64 mm:
  Ryan Roberts; CMA: Zhaoyang Huang; clk: Chen-Yu Tsai; BPF: Stanislav
  Fomichev, Xu Liu, etc.)
- [CloudFox-Kernel](https://github.com/CloudFox-INC/CloudFox-Kernel)
  (`android12-5.10-cloudfox`) — our own staging tree for the zstd/LZO/XZ/
  arm64-pgtables/CMA/clk backports; same maintainer (CoreShift), kept here as
  provenance rather than third-party credit
- `android13-5.10` Multi-Gen LRU backport (Yu Zhao's MGLRU)
- [lifeats666ln/kernel_common-5.10](https://github.com/lifeats666ln/kernel_common-5.10)
  for the MGLRU ABI-restoration commits and post-5.10.276 filesystem fixes for `android12-5.10`
- [WildKernels/kernel_patches](https://github.com/WildKernels/kernel_patches)
  for the BBRv3 and NTSync 5.10 backports
- [AnyKernel3](https://github.com/osm0sis/AnyKernel3) and the
  [WildKernels GKI template](https://github.com/WildKernels/AnyKernel3)
- FUSE-BPF 5.10 backport and BTF build fixes from
  [WildKernels](https://github.com/WildKernels/GKI_KernelSU_SUSFS)
- [firelzrd/bore-scheduler](https://github.com/firelzrd/bore-scheduler) — BORE 7.0.0 by Masahito Suzuki;
  android12-5.10 CFS adaptation based on the 5.10 backport in
  [riza220201/itel-rs4-kernel](https://github.com/riza220201/itel-rs4-kernel)
- `futex_waitv()` by André Almeida (Collabora); SysV IPC/POSIX MQ KABI
  adaptations for android12-5.10
- AOSP Clang prebuilts

## License

GPL-2.0
