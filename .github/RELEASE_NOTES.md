# Vela-GKI @TAG@

A custom Android GKI kernel tree supporting three ACK baselines:

- **Android 12-5.10** — stock Android 12-5.10 generation-9 KMI, built with
  Clang 24 and the legacy `build/build.sh` backend.
- **Android 14-6.1 (new, prerelease)** — stock Android 14-6.1 generation-11
  KMI, built with Kleaf, Clang r639965 and the NDK r26 sysroot.
- **Android 16-6.12 (new, prerelease)** — stock Android 16-6.12
  generation-7 KMI, built with Kleaf bzlmod, stock Clang r536225 (Clang 19),
  Rust 1.82.0.p2 and the NDK r27 sysroot.

Flashing replaces only the boot kernel; vendor and system partitions stay
untouched.

**Kernels:**
- 5.10: `@KREL_5_10@`
- 6.1: `@KREL_6_1@`
- 6.12: `@KREL_6_12@`

**KMI:** android12-9 (5.10), android14-11 (6.1), or android16-7 (6.12);
stock GKI symbol list preserved

## Release status

This release is a **prerelease** for the 6.1 and 6.12 work. CI builds all
three kernel series and runs each series' KMI gate; 6.1 and 6.12 pass full
kernel compilation, config assertions, BTF verification and their STG KMI
checks (`android/abi_gki_aarch64.stg` for 6.1 and `gki/aarch64/abi.stg` for
6.12). 6.12 uses the stock Clang r536225 (Clang 19) toolchain that produced
the official STG ABI. Neither 6.1 nor 6.12 has been booted or tested on a
matching device yet; treat both as experimental until on-device validation is
recorded. The latest pre-reflex parity backport batch is in the tree and is
being validated by CI; check the corresponding workflow run for the current
result.

The 5.10 tree remains the device-tested baseline. `v2.2.0` booted successfully
on device: BBRv3, Droidspaces, Android 17 QPR2 BPF compatibility and MGLRU
worked well, and the clk lookup made boot noticeably faster. ADIOS 4.0.0-rc1
was tested on device (`sdc` switched to `adios`, `adios_version` reports
`4.0.0-rc1`) and remains opt-in with the stock scheduler as default. Reflex
0.4.0 was tested on device by the maintainer; BORE showed higher heat and is
off by default. The post-v2.2.0 patch/CI cleanup commits pass full CI builds;
their device retest is still pending. Remaining feature checks are in
`docs/TESTING.md`. nftables is intentionally not enabled on 5.10 because
`CONFIG_NF_TABLES` changes `struct net` layout and causes 760 KMI CRC
mismatches.

## 5.10 highlights

- **BORE 7.0.x scheduler (optional, off by default)** - burst-oriented CFS
  backport (including the 7.0.1 RCU-safe children-walk fix) compiled in but
  disabled by default after on-device testing showed higher heat. Enable for
  experiments with `echo 1 > /proc/sys/kernel/sched_bore`; see `docs/BORE.md`.
- **Filesystem correctness/security fixes** - post-5.10.276 backports for
  ext4, f2fs, FUSE, overlayfs, VFS/namei/proc, fscrypt and jbd2, including
  bounds and UAF fixes and f2fs compression/CP fixes.
- **`futex_waitv()` syscall (449)** - multi-futex waits for Wine, Proton and
  Box64; complements NTSync.
- **POSIX message queues, System V IPC and IPC namespaces** - ABI-safe
  KABI-slot adaptations using one `user_struct` slot and one `task_struct`
  slot, with no exported symbol or layout changes.
- **Droidspaces-ready configuration** - PID/UTS/IPC/NET/user namespaces,
  devtmpfs, macvlan, IPv6 NAT, UFW/Fail2Ban netfilter options and tmpfs
  ACL/xattr. `CFS_BANDWIDTH`/`CGROUP_PIDS` stay off because they break the
  GKI kABI and require rebuilding all vendor modules.
- **ADIOS 4.0.0-rc1 I/O scheduler (opt-in)** - built in but not the default;
  select per device with `echo adios > /sys/block/<dev>/queue/scheduler`.
- **`vm.max_map_count` default raised to 1048576** - via the new
  `CONFIG_MAX_MAP_COUNT_DEFAULT` option for Wine/Proton/Winlator workloads.
- **Binder descriptor bitmap** - upstream `15d9da3f818c` backport (KMI-safe
  placement in `binder_proc_ext`) for faster binder descriptor lookup.
- **Container security fixes** - overlayfs cross-superblock copy check
  (CVE-2026-68448), cpuset v2-mode race (CVE-2026-98972), and nfnetlink_log /
  nf_log `pre_exit` teardown race (CVE-2026-93288).
- **Android 17 QPR2 BPF compatibility** - backported 5.15 BPF helper
  support (`bpf_get_netns_cookie` for CGROUP_SOCKOPT/SOCK_OPS and
  `BPF_RET_BIND_NO_CAP_NET_BIND_SERVICE`) plus a loader-only 5.15 `uname`
  override, so stock Android 17 QPR2 ROMs boot on 5.10. The real kernel
  version stays 5.10 for vendor modules and userspace.
- **MGLRU memory reclaim** - enabled by default; classic reclaim also skips
  MIGRATE_CMA pages when the allocation context cannot use them.
- **BBRv3 by default** - improved TCP throughput and lower latency on
  Wi-Fi/cellular links, with PLB. Switch back with
  `sysctl -w net.ipv4.tcp_congestion_control=cubic`.
- **NTSync built in** - `/dev/ntsync` provides fast Windows NT
  synchronization primitives for Wine, Proton, Box64 and FEX.
- **Reflex CPUFreq governor 0.4.0 (opt-in)** - schedutil-compatible governor
  with a measured rising-load fast path; tested on device by the maintainer.
  Default governor remains schedutil.
- **Networking extras** - CAKE qdisc, ipset and netfilter xt_set/connmark,
  IPv6 NAT/masquerade, and TTL/hop-limit matching helpers.
- **Compression** - Zstd 1.5.7 upstream split-layout import with the kernel
  `zstd_*` API and the LZO safe compressor (CVE-2025-38068).
- **Faster boot** - arm64 page-table population batching, clk global lookup
  hashtable, and XZ ARM64 BCJ filter support.
- **eBPF/BTF stack** - BTF and tracing support enabled; unprivileged BPF
  stays disabled by default. FUSE-BPF is compiled out for stock Android
  behavior.
- **Stock KMI and vendor-module compatibility** - no KMI-listed symbol or
  ABI layout changes; stock GKI module loading and AVB/dm-verity remain
  unchanged. CI enforces a strict KMI symbol + CRC gate (all 7298
  `android/abi_gki_aarch64.xml` symbols must match `Module.symvers`).
- **Build hardening** - preflight/patch-series checks, pinned AnyKernel3 and
  pahole downloads, package/SHA-256 validation, and ccache retention limited
  to the 2 newest entries per branch.

## 6.1 highlights (new, prerelease)

- **Linux 6.1.196 ACK** (`android14-6.1-lts`, KMI generation 11) built with
  Kleaf and AOSP Clang r639965. The NDK sysroot is pinned to **r26**: r27+
  bionic headers conflict with 6.1's exported `struct sigaction` in the UAPI
  header test.
- **BBRv3 + PLB by default**, NTSync (`/dev/ntsync`), and ADIOS 4.0.0-rc1
  (built in, opt-in; stock scheduler remains default).
- **MGLRU, POSIX message queues, BTF, WireGuard and policy routing** are
  stock in 6.1 and enabled/retained as part of the baseline.
- **Droidspaces support** - SYSVIPC, IPC/PID/UTS/user namespaces, devtmpfs,
  macvlan and tmpfs ACL/xattr. `CONFIG_SYSVIPC` is kept KABI-safe by packing
  its state into one reserved `task_struct` slot (slot 6), leaving the
  exported symbol and layout unchanged.
- **`vm.max_map_count` default 1048576** via `CONFIG_MAX_MAP_COUNT_DEFAULT`.
- **Same release shape and installer** — padded shallow-clone count in
  `uname -r` (`6.1.196-android14-11-000NN-g<hash>`, `-Vela-GKI` on tagged
  releases) and a slot-aware AnyKernel3 zip (`anykernel/android14-6.1.sh`).
- **Pre-reflex 5.10 parity backports** - clk global-lookup hashtable, XZ
  ARM64 BCJ decoder, arm64 page-table population batching with deferred
  DSB/ISB, cpuset v2-mode race fix, and zstd 1.5.7 split-layout upgrade. LZO
  safe compressor, CMA-skip reclaim, `futex_waitv`, MGLRU, binder descriptor
  bitmap and FUSE-BPF are already upstream in 6.1; FUSE-BPF stays off by
  default. Overlayfs and nf_log container security fixes are also already
  present, so only the cpuset part of 0190 was ported.
- **Not yet ported to 6.1** - BORE 7.0.0 (5.10 patch is CFS-only; 6.1 uses
  EEVDF).
- **Reflex CPUFreq governor 0.4.0** — built in and opt-in per policy
  (`scaling_governor reflex`); ported from the upstream Linux 6.12.74
  source with 6.1 scheduler/EM adaptations. Default remains schedutil.

## 6.12 highlights (new, prerelease)

- **Linux 6.12.123 ACK** (`android16-6.12-lts`, KMI generation 7), built with
  the `main-kernel-2025` Kleaf bzlmod workspace and stock Clang r536225
  (Clang 19, matching the official STG ABI compiler).
- **Rust is part of the build** — `CONFIG_RUST=y`,
  `CONFIG_RUST_INLINE_HELPERS=y`, `CONFIG_ANDROID_BINDER_IPC_RUST=m`; Rust
  1.82.0.p2 and `prebuilts/clang-tools` bindgen 0.72.1 (main-kernel-2026) are
  provisioned, and `rust_binder.ko` is in the GKI module list. Builds use
  `LTO=none` because 6.12's Kconfig disables Rust when BTF and LTO are both
  enabled.
- **NDK r27 sysroot** — r30/r29/r28 were tried first but no longer ship the
  android31 sysroot crt objects required by Kleaf's `ndk.BUILD` for the
  `aarch64-linux-android31` triple.
- **Feature parity backports** — BBRv3 + PLB by default (WildKernels 6.12
  backport), NTSync (`/dev/ntsync`), ADIOS 4.0.0-rc1 (opt-in), single-slot
  SYSVIPC KABI, `vm.max_map_count` default 1048576, Droidspaces config
  (namespaces/devtmpfs/macvlan/tmpfs ACL+xattr/netfilter/ipset), CAKE and
  WireGuard. FUSE-BPF stays off by default.
- **Pre-reflex parity additions** — zstd 1.5.7 split-layout upgrade and cpuset
  v2-mode cache fix. XZ ARM64 BCJ, arm64 page-table batching, clk global
  lookup hashtable, LZO safe compressor, CMA-skip reclaim, binder descriptor
  bitmap, `futex_waitv`, MGLRU and overlayfs/nf_log container fixes are
  already upstream in 6.12. Clang 24 was rejected for 6.12 because fixing
  `gendwarfksyms` changes 103 STG CRCs; stock Clang 19 matches the ABI.
- **Reflex CPUFreq governor 0.4.0** — built in and opt-in per policy
  (`scaling_governor reflex`); ported from upstream Linux 6.12.74 source with
  its adjust_perf path and RCU Energy Model table tracking. Default remains
  schedutil.
- **Same release shape and installer** — padded shallow-clone count in
  `uname -r` (`6.12.123-android16-7-000NN-g<hash>`, with stock GKI's `-4k`
  localversion; `-Vela-GKI-4k` on tagged releases) and a slot-aware
  AnyKernel3 zip (`anykernel/android16-6.12.sh`).

## Install

1. Download the package for your kernel series:
   `Vela-GKI-@TAG@-5.10-AnyKernel3.zip`,
   `Vela-GKI-@TAG@-6.1-AnyKernel3.zip`, or
   `Vela-GKI-@TAG@-6.12-AnyKernel3.zip`.
2. Flash it with Kernel Flasher (AnyKernel3 mode) or another
   AnyKernel3-compatible flasher. Keep a backup of your stock boot image.
   The installer verifies the target boot image matches the package's kernel
   series and KMI (`android12-9` for 5.10, `android14-11` for 6.1,
   `android16-7` for 6.12); if you intentionally need an override, add an
   empty `allow-any-5.10`, `allow-any-6.1` or `allow-any-6.12` file to the
   zip root.
3. Reboot and verify with `adb shell uname -r` - it should report
   `@KREL_5_10@` on 5.10, `@KREL_6_1@` on 6.1, or `@KREL_6_12@` on 6.12.

## Quick checks

### 5.10

- `uname -r` reports `@KREL_5_10@`.
- `/sdcard` read/write works, and display, touch, Wi-Fi and vendor modules
  behave normally.
- `cat /proc/sys/kernel/sched_bore` reports `0` (default off); opt in with
  `echo 1` if experimenting. With a `sched_debug` build,
  `/proc/sched_debug` shows `se.burst_time` fields.
- `cat /proc/sys/net/ipv4/tcp_congestion_control` reports `bbr3`.
- `cat /proc/sys/vm/max_map_count` reports `1048576`; `cat /sys/block/<dev>/queue/scheduler`
  includes `adios` (default remains the stock scheduler).
- `ls -l /dev/ntsync` shows the NTSync device.
- `ls /proc/self/ns/ipc` and `ls /proc/sysvipc` work; `ipcs` and POSIX
  message queues are available.
- If using Droidspaces, open Settings -> Requirements -> Check Requirements;
  all mandatory probes and the optional namespaces/network/tmpfs probes
  should pass (`--cpus`/`--pids-limit` remain unavailable by design).

### 6.1

- `uname -r` reports `@KREL_6_1@` (6.1 device).
- Stock vendor modules load without `disagrees about version of symbol`
  errors; display, touch and Wi-Fi work normally.
- `cat /proc/sys/net/ipv4/tcp_congestion_control` reports `bbr3`;
  `/sys/kernel/btf/vmlinux` exists and is readable.
- `cat /proc/sys/vm/max_map_count` reports `1048576`;
  `ls -l /dev/ntsync` shows the NTSync device; `ls /proc/self/ns/ipc` and
  `ls /proc/sysvipc` work.
- `cat /sys/block/<dev>/queue/scheduler` includes `adios` (default remains
  the stock scheduler).
- Droidspaces requirement probes pass (namespaces, devtmpfs, macvlan, tmpfs
  ACL/xattr, IPv6 NAT); report any 6.1-specific issues before relying on this
  build as stable.

### 6.12

- `uname -r` reports `@KREL_6_12@` (6.12 device; KMI suffix `-android16-7`).
- `lsmod` shows `rust_binder` when `binder.impl=rust` is used, and stock
  vendor modules load without symbol-version errors.
- `cat /proc/sys/net/ipv4/tcp_congestion_control` reports `bbr3`; BBR/PLB
  sysctls exist.
- `/sys/kernel/btf/vmlinux` exists; `dmesg` shows no new Rust/BTF/BPF errors.
- `cat /proc/sys/vm/max_map_count`, `/dev/ntsync`, `/proc/self/ns/ipc`, and
  Droidspaces checks should match the 6.1 expectations; report any 6.12 boot
  or module issues before treating this build as stable.

## Assets

- `Vela-GKI-@TAG@-5.10-AnyKernel3.zip` - 5.10 flashable kernel package
  (android12-9 KMI)
- `Vela-GKI-@TAG@-6.1-AnyKernel3.zip` - 6.1 flashable kernel package
  (android14-11 KMI, prerelease)
- `Vela-GKI-@TAG@-6.12-AnyKernel3.zip` - 6.12 flashable kernel package
  (android16-7 KMI, Rust, prerelease)

Raw kernel artifacts (`Image`, `System.map`, ABI/KMI files, kernel
headers) are kept in the workflow run's build artifacts and are not
published as release assets.

Issues and feedback: https://github.com/@REPO@/issues
