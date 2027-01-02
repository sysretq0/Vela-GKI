# Vela-GKI (5.10 legacy + 6.1 Kleaf + 6.12 bzlmod)

A generic GKI 2.0 kernel for Android devices, built from the
[Android Common Kernel](https://android.googlesource.com/kernel/common/) and
packaged with AnyKernel3. It keeps the stock GKI KMI and is flashed over the
stock boot partition without touching vendor modules or the vendor_boot image.

Three ACK bases are supported from one repo and one shallow-clone bootstrap:

| `GKI_VERSION` | ACK branch | Base | Backend | Clang | NDK | KMI | ABI file | Output |
|---|---|---|---|---|---|---|---|---|
| `android12-5.10` (default) | `android12-5.10-lts` | 5.10.276 | `build/build.sh` | r639965 (24.0.1) | — | gen 9 | `abi_gki_aarch64.xml` | `out/android12-5.10/dist` |
| `android14-6.1` | `android14-6.1-lts` | 6.1.196 | Kleaf (`tools/bazel`) | r639965 (24.0.1) | r26 sysroot | gen 11 | `abi_gki_aarch64.stg` | `out/android14-6.1/dist` |
| `android16-6.12` | `android16-6.12-lts` | 6.12.123 | Kleaf bzlmod (`MODULE.bazel`) | r536225 (19.0.1) | r27 sysroot | gen 7 | `gki/aarch64/abi.stg` | `out/android16-6.12/dist` |

`android14-6.1` is the Android 14 baseline: its bootstrap, Kleaf workspace,
fragment merge, config assertions, full compile and STG KMI check pass CI. Its
pre-reflex 5.10 parity backports (clk hashtable, XZ ARM64 BCJ, arm64 pgtables
batching, cpuset v2-mode fix and zstd 1.5.7) are in the patch series; no 6.1
device boot has been recorded yet.

`android16-6.12` is the Rust-enabled baseline: Kleaf bzlmod workspace,
stock Clang r536225 (Clang 19.0.1, the compiler that produced the Android 6.12
STG ABI), NDK r27 sysroot, Rust 1.82.0.p2/bindgen and `rust_binder.ko`.
It requires `LTO=none` because 6.12's Kconfig disables Rust when BTF and LTO
are both enabled; rustc's LLVM 19 matches Clang 19, so
`CONFIG_RUST_INLINE_HELPERS` stays enabled. CI build, BTF and STG KMI passed
with this stock Clang 19 toolchain. Clang 24 was evaluated and rejected for
6.12: fixing `gendwarfksyms` to canonical comma output changes 103 STG CRCs
because the stock ABI encodes Clang 19's legacy comma omissions. The pre-reflex
backports (zstd 1.5.7 and cpuset v2-mode fix; XZ/pgtables/clk/LZO/CMA/dbitmap
are already upstream) are in the series; CI build/KMI checks pass and no 6.12
device boot has been recorded yet.

## Device status (5.10)

The last device-tested 5.10 build (2026-12-29) including the filesystem
backports, BORE 7.0.0, `futex_waitv`, POSIX message queues, single-slot
SYSVIPC and the Droidspaces configuration booted successfully to the home
screen on device. Device-tested results: BBRv3 worked great, Droidspaces
worked, Android 17 QPR2 BPF compatibility worked, MGLRU worked well, and the
clk global lookup made boot noticeably faster. BORE 7.0.0 tested poorly
(higher heat) and is now compiled in but disabled by default. Reflex 0.4.0 was
tested on device by the maintainer. The current `v2.7.0-rc1` candidate adds the
KernelSU kernel side (sucompat runtime toggle, default on) and NetHunter
built-ins; those additions and the post-v2.2.0 patch/CI cleanup commits are
CI/static checked only and await a device retest. The 6.1 and 6.12 kernels
have CI builds but have not been booted on device. See `docs/TESTING.md` for
the remaining matrix.

## Features

### 5.10 (`android12-5.10`)

- Linux 5.10.276 ACK (`android12-5.10-lts`, KMI generation 9), ThinLTO for
  manual builds / full LTO for tagged releases
- BPF/BTF stack: `CONFIG_DEBUG_INFO_BTF`, BPF events, kprobe/uprobe events
- Android 17 QPR2 (and 16 QPR2) BPF compatibility: 5.15 netns-cookie and
  bind-flag helper backports plus a loader-only 5.15 `uname` override
- BBRv3 + PLB congestion control by default; CAKE, ipset and netfilter helpers
- NTSync (`/dev/ntsync`) built in for Wine/Proton/Box64/FEX
- MGLRU reclaim backport; post-5.10.276 filesystem correctness/security fixes
- BORE 7.0.0 scheduler (compiled in, off by default after heat testing)
- `futex_waitv()`, POSIX message queues, System V IPC and IPC namespaces
- Droidspaces-ready configuration (`CFS_BANDWIDTH`/`CGROUP_PIDS` left off
  because they break GKI kABI), configurable `vm.max_map_count`
- ADIOS I/O scheduler (opt-in), Reflex CPUFreq governor (opt-in)
- KernelSU kernel side from the Vela fork (`sysretq0/KernelSU`, commit pinned
  per version in `versions/*.conf`), installed by its `kernel/setup.sh` during
  bootstrap with `KSU_VERSION` from the git commit count; works with the
  upstream KernelSU manager/ksud (userspace not bundled); sucompat defaults on
  and is toggleable at runtime; direct syscall-table hooks call saved
  originals, and exec hooks stay installed only while a consumer is active
  (boot until first zygote, adb_root, su_compat); turning sucompat off removes
  its stat hooks and, when no other consumer needs them, the exec hooks;
  turning it back on reinstalls them without a reboot
- Binder descriptor bitmap lookup, container security backports
- Zstd 1.5.7, LZO safe compressor, XZ ARM64 BCJ decoder, arm64 page-table
  batching, clk global lookup, FUSE-BPF (disabled by default)
- NetHunter in-tree built-in support: USB serial (CH341/FTDI/PL2303),
  Airspy/HackRF SDR, Bluetooth HCI USB, CAN bus; external Wi-Fi drivers not
  included
- Flashable AnyKernel3 zip (slot-aware, keeps boot ramdisk)

### 6.1 baseline (`android14-6.1`)

- Linux 6.1.196 ACK (`android14-6.1-lts`, KMI generation 11), built with Kleaf
  and AOSP Clang r639965 + NDK r26 sysroot (pruned prebuilt checkouts)
- Stock BPF/BTF, MGLRU (`LRU_GEN`), POSIX MQ, WireGuard, overlayfs, BTF root,
  full netfilter/ipset/CAKE helper set
- BBRv3 + PLB congestion control by default (`CONFIG_DEFAULT_BBR3=y`), plus
  NTSync (`/dev/ntsync`) and ADIOS 4.0.0-rc1 (opt-in) 6.1 backports
- Pre-reflex 5.10 parity backports: clk global-lookup hashtable, XZ ARM64 BCJ
  decoder (`CONFIG_XZ_DEC_ARM64`), arm64 page-table population batching with
  deferred DSB/ISB, cpuset v2-mode race fix and zstd 1.5.7 split-layout
  upgrade. LZO safe compressor (CVE-2025-38068), CMA-skip reclaim, binder
  descriptor bitmap, `futex_waitv`, MGLRU and FUSE-BPF are already upstream in
  6.1; FUSE-BPF stays off by default
- Reflex CPUFreq governor 0.4.0 (opt-in per policy, built in; ported from
  the upstream Linux 6.12.74 source with 6.1 scheduler/EM adaptations)
- KernelSU kernel side from the Vela fork (`sysretq0/KernelSU`, commit pinned
  per version in `versions/*.conf`), installed by its `kernel/setup.sh` during
  bootstrap with `KSU_VERSION` from the git commit count; works with the
  upstream KernelSU manager/ksud (userspace not bundled); sucompat defaults on
  and is toggleable at runtime; direct syscall-table hooks call saved
  originals, and exec hooks stay installed only while a consumer is active
  (boot until first zygote, adb_root, su_compat); turning sucompat off removes
  its stat hooks and, when no other consumer needs them, the exec hooks;
  turning it back on reinstalls them without a reboot
- Droidspaces support: SYSVIPC/IPC_NS/PID_NS/USER_NS/DEVTMPFS/macvlan/tmpfs
  ACL+xattr; `CONFIG_SYSVIPC` stays KABI-safe via one task_struct reserve slot
  (slot 6, `patches/android14-6.1/0010-sysvipc-single-slot.patch`; slots 7-8
  stay free)
- Configurable `vm.max_map_count` (1M default), stock KMI checked against the
  STG definition (`android/abi_gki_aarch64.stg`)
- NetHunter built-ins that do not disturb the stock GKI module split
  (Airspy/HackRF SDR, NETLINK_DIAG); BT/CAN/USB_SERIAL stay stock
  `system_dlkm` modules and external Wi-Fi drivers are not included
- Shallow-clone release shape matches 5.10 (`6.1.196-android14-11-000NN-g<hash>`
  produced from the padded commit count instead of `git describe`); tagged
  release builds append `-Vela-GKI`, manual/local builds omit it
- Same AnyKernel3 flow (`anykernel/android14-6.1.sh`), slot-aware boot install

Still not ported to 6.1: BORE 7.0.0 (the 5.10 patch is CFS-only and 6.1 uses
EEVDF). The container overlayfs and nf_log parts of 0190 are already present
in 6.1; only its cpuset v2-mode fix was missing and is now included. See
`docs/ROADMAP.md`.

### 6.12 baseline (`android16-6.12`)

- Linux 6.12.123 ACK (`android16-6.12-lts`, KMI generation 7), built with the
  `main-kernel-2025` Kleaf bzlmod workspace and stock Clang r536225 (Clang 19,
  matching the compiler used for the official STG ABI)
- Rust 1.82.0.p2 and `prebuilts/clang-tools` bindgen 0.72.1 (main-kernel-2026)
  provisioned; `CONFIG_RUST=y`, `CONFIG_RUST_INLINE_HELPERS=y` and
  `CONFIG_ANDROID_BINDER_IPC_RUST=m` build `rust_binder.ko`
- NDK r27 sysroot (r30/r29/r28 lack the android31 sysroot crt objects needed
  by Kleaf's `ndk.BUILD`)
- LTO is forced to `none` for 6.12 because `RUST` depends on `!LTO` when
  `DEBUG_INFO_BTF` is enabled
- Ported Vela 6.1 parity: BBRv3 + PLB default (WildKernels 6.12 backport),
  NTSync (`/dev/ntsync`), ADIOS 4.0.0-rc1 opt-in, single-slot SYSVIPC KABI,
  `CONFIG_MAX_MAP_COUNT_DEFAULT=1048576` (1M default), Droidspaces and
  netfilter/ipset/CAKE/WireGuard config fragments; FUSE-BPF stays off
- NetHunter built-ins that do not disturb the stock GKI module split
  (Airspy/HackRF SDR, NETLINK_DIAG); BT/CAN/USB_SERIAL stay stock
  `system_dlkm` modules and external Wi-Fi drivers are not included
- Pre-reflex 5.10 parity backports: zstd 1.5.7 split-layout upgrade and the
  cpuset v2-mode cache fix. XZ ARM64 BCJ, arm64 page-table batching, clk
  global-lookup hashtable, LZO safe compressor, CMA-skip reclaim, binder
  descriptor bitmap, `futex_waitv`, MGLRU and FUSE-BPF are already upstream
  in 6.12; the overlayfs and nf_log parts of 0190 are also already present
- Reflex CPUFreq governor 0.4.0 (opt-in per policy, built in; ported from
  upstream Linux 6.12.74 source, retaining the adjust_perf path and RCU
  Energy Model table tracking)
- KernelSU kernel side from the Vela fork (`sysretq0/KernelSU`, commit pinned
  per version in `versions/*.conf`), installed by its `kernel/setup.sh` during
  bootstrap with `KSU_VERSION` from the git commit count; works with the
  upstream KernelSU manager/ksud (userspace not bundled); sucompat defaults on
  and is toggleable at runtime; direct syscall-table hooks call saved
  originals, and exec hooks stay installed only while a consumer is active
  (boot until first zygote, adb_root, su_compat); turning sucompat off removes
  its stat hooks and, when no other consumer needs them, the exec hooks;
  turning it back on reinstalls them without a reboot
- AnyKernel3 script: `anykernel/android16-6.12.sh`; ABI check against
  `gki/aarch64/abi.stg`

## Requirements

- An unlocked device running a compatible GKI kernel (5.10, 6.1 or 6.12 for
  the matching package)
- A custom recovery or Kernel Flasher for zip installation
- For 6.1 builds: host `rsync` on `PATH` (Kleaf hermetic tools use it)
- Back up your stock `boot` image before flashing

## Installation

1. Download `Vela-GKI-<version>-AnyKernel3.zip` for your kernel series.
2. Flash it with Kernel Flasher, TWRP, or Lineage recovery. The zip refuses to
   flash onto a mismatched target kernel series/KMI unless you add
   `allow-any-5.10` / `allow-any-6.1` / `allow-any-6.12` to the zip.
3. Reboot. If the device does not boot, restore your stock `boot` image.

## Building

One bootstrap for all three backends (depth-1 git clones, no `repo sync`):

```bash
# 5.10 (default): shallow clones + pruned Clang, build/build.sh backend
./bootstrap-gki.sh
GKI_VERSION=android12-5.10 ./scripts/build-gki.sh

# 6.1: shallow clones of the Kleaf workspace subset + pruned Clang + NDK r26
GKI_VERSION=android14-6.1 ./bootstrap-gki.sh
GKI_VERSION=android14-6.1 LTO=thin ./scripts/build-gki.sh
GKI_VERSION=android14-6.1 ./scripts/verify-build.sh

# 6.12: bzlmod Kleaf + Rust toolchain + NDK r27 (LTO=none is enforced)
GKI_VERSION=android16-6.12 ./bootstrap-gki.sh
GKI_VERSION=android16-6.12 ./scripts/build-gki.sh
GKI_VERSION=android16-6.12 ./scripts/verify-build.sh
```

Build artifacts are staged in `out/<GKI_VERSION>/{common,dist}` (Image, vmlinux,
System.map, Module.symvers, kernel.release, `.config`). `scripts/verify-build.sh`
runs config assertions, the KMI check (XML on 5.10, STG on 6.1 and 6.12), the
kernel release check and BTF verification.

VINTF kernel-config masking is maintained automatically. `bootstrap-gki.sh`
runs `scripts/vintf-mask.py`, which fetches the current upstream AOSP
`kernel/configs` requirements (including the newest Android release branches),
intersects them with the version's fragments, and writes
`common/kernel/vela-vintf-mask.list`. The Vela kernel patch uses that list to
build a second, sanitized `/proc/config.gz` blob for VINTF callers
(`system_server` and `checkvintf`), while every other reader still sees the
real `.config`. CI runs the same query in the static job, so new upstream
requirements surface without a full kernel build.

Useful options:

- `GKI_WORK_DIR=/path/to/scratch` keeps cloned sources out of the git checkout;
  default is the repo root.
- `LTO=none|thin|full` selects the LTO mode (`full` is used for tagged release
  builds; 5.10's raw `build/build.sh` flow still works via `gki-local.config`).
- `SOURCE_DATE_EPOCH` is honoured by Kleaf via `common/workspace_status.json`.
- 6.1 release strings use the same shallow-clone workaround as 5.10: a
  zero-padded `git rev-list --count HEAD` prefix (`6.1.196-android14-11-000NN-g<hash>`)
  injected through `SCMVERSION` in `workspace_status.json`.
- `VELA_GKI_RELEASE=1` appends `-Vela-GKI` to `uname -r` on tagged release
  builds (6.1 via the same `SCMVERSION` override; 5.10 via `setlocalversion`);
  manual/local builds omit the suffix.
- `COMMON_BRANCH` / `COMMON_REV` override the descriptor defaults.

The 6.1 bootstrap clones the minimal set of manifest projects (common,
build/kernel with manifest linkfiles, build/bazel_common_rules, external
bazel-skylib/stardoc/absl-py, kernel/configs, and the needed prebuilt toolchains)
instead of a full `repo sync`, and restores the small clang runtime pieces
(host x86_64 + target aarch64 NDK builtins) that the slim Clang prune removes.
Kleaf uses `--config=stamp` with a minimal `vela-manifest.xml` so the kernel
release keeps the stock `-android14-11` KMI suffix.

`bootstrap-gki.sh` fetches AOSP Clang using each descriptor's `CLANG_VERSION`
(`r639965` for 5.10/6.1, stock `r536225` for 6.12), applies each version's
`patches/<version>/series` to `common` as commits, and writes
`gki-local.config` (5.10) or `common/vela_defconfig.fragment` (6.1/6.12).

BTF generation on 5.10 needs pahole 1.26 or newer (1.31 recommended); the
GitHub Actions workflow builds it automatically and packages the AnyKernel3
zip. On 6.1 Kleaf uses its pinned hermetic pahole (v1.23), which is the
version paired with the 6.1 build branch.

## Layout

```
bootstrap-gki.sh           shallow-clone source + toolchain bootstrap
versions/*.conf            per-version descriptor (branch, pin, clang, KMI, ABI)
fragments/<version>/       Kconfig fragments merged after gki_defconfig
patches/<version>/         patch series (+ .msg per patch) applied to common
patches/<version>/workspace/  local patches for build/workspace repos (6.1 NDK)
scripts/gki-common.sh      version loading + workspace paths
scripts/build-gki.sh       legacy build.sh / Kleaf build dispatcher + staging
scripts/verify-build.sh    config + KMI + release + BTF verification
scripts/check-config.sh    config assertions (per-version list)
scripts/config-assertions/ per-version expected .config lines
scripts/check-kmi.py       XML (5.10) / STG (6.1) KMI CRC checker
scripts/check-patches.sh   patch series hygiene
scripts/check-patch-hygiene.py
scripts/vintf-mask.py      upstream VINTF config mask generator
scripts/preflight.sh       cheap pre-build checks
scripts/setup-google-clang.sh  pruned AOSP Clang fetch
scripts/clang-kleaf.BUILD.bazel  Bazel 6-compatible clang package BUILD
anykernel/<version>.sh     AnyKernel3 install script per kernel series
.github/workflows/         CI: 5.10 legacy + 6.1/6.12 Kleaf builds
docs/                      feature/testing/KMI notes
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
  for the BBRv3, NTSync and ADIOS 5.10/6.1 backports and the 6.1 Kleaf build
  template reference; 6.1 BBRv3 port by fatalcoder524, ntsync base driver by
  Elizabeth Figura (Codeweavers), ADIOS by Masahito Suzuki
- [Droidspaces-OSS](https://github.com/ravindu644/Droidspaces-OSS) for the
  6.1 SYSVIPC task_struct KABI approach (nullptr-t-oss, GKI below-6.12 fix)
- [nullptr-t-oss/Dragonw1nd-Kernels](https://github.com/nullptr-t-oss/Dragonw1nd-Kernels)
  by nullptr_t — the debug-kit artifact layout and the in-tree NetHunter
  driver/config set were adapted from this project
- [AnyKernel3](https://github.com/osm0sis/AnyKernel3) and the
  [WildKernels GKI template](https://github.com/WildKernels/GKI_KernelSU_SUSFS)
- FUSE-BPF 5.10 backport and BTF build fixes from
  [WildKernels](https://github.com/WildKernels/GKI_KernelSU_SUSFS)
- [tiann/KernelSU](https://github.com/tiann/KernelSU) — KernelSU kernel
  driver upstream base `0225fe2780312e9a8187eb289356c78da5551d86`
  (GPL-2.0, by weishu and contributors); the Vela fork (`sysretq0/KernelSU`,
  pinned at `a5340024cb4d027e9f317328357f0b8ea0c11998` in `versions/*.conf`)
  adds direct syscall hooks, the sucompat runtime toggle and the bootstrap
  `setup.sh --copy` integration; `drivers/kernelsu` is upstream's `kernel/`
  with `uapi/` materialized under `include/uapi`
- [firelzrd/bore-scheduler](https://github.com/firelzrd/bore-scheduler) — BORE 7.0.0 by Masahito Suzuki;
  android12-5.10 CFS adaptation based on the 5.10 backport in
  [riza220201/itel-rs4-kernel](https://github.com/riza220201/itel-rs4-kernel)
- `futex_waitv()` by André Almeida (Collabora); SysV IPC/POSIX MQ KABI
  adaptations for android12-5.10
- AOSP Clang / NDK prebuilts

## License

GPL-2.0
