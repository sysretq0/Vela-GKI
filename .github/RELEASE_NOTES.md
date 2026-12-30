# Vela-GKI @TAG@

A custom Android GKI 5.10 kernel built with Clang 24, keeping the stock
Android 12-5.10 generation-9 KMI so existing vendor modules continue to
load. Flashing replaces only the boot kernel; vendor and system
partitions stay untouched.

**Kernel:** `@KREL@`
**KMI:** android12-9 (stock GKI symbol list preserved)

## Highlights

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

`v2.2.0` booted successfully on device. Device-tested results: BBRv3 worked
great, Droidspaces worked, Android 17 QPR2 BPF compatibility worked, MGLRU
worked well, and the clk lookup made boot noticeably faster; BORE showed higher
heat and is off by default. ADIOS 4.0.0-rc1 was tested on device (`sdc` switched
to `adios`, `adios_version` reports `4.0.0-rc1`) and remains opt-in with the
stock scheduler as default. Reflex 0.4.0 was tested on device by the
maintainer. The max_map_count default, binder descriptor bitmap and container
security fixes are included; the post-v2.2.0 patch/CI cleanup commits are
static/preflight-checked only and remain to be retested in CI/device. Remaining
feature-specific checks are in `docs/TESTING.md`. nftables is intentionally
not enabled because
`CONFIG_NF_TABLES` changes `struct net` layout and causes 760 KMI CRC
mismatches.

## Install

1. Download `Vela-GKI-@TAG@-AnyKernel3.zip`.
2. Flash it with Kernel Flasher (AnyKernel3 mode) or another
   AnyKernel3-compatible flasher. Keep a backup of your stock boot image.
   The installer verifies the target boot image is a 5.10 `android12-9`
   KMI kernel; if you intentionally need a 5.10-only override, add an empty
   `allow-any-5.10` file to the zip root.
3. Reboot and verify with `adb shell uname -r` - it should report `@KREL@`.

## Quick checks

- `uname -r` reports `@KREL@`.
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

## Assets

- `Vela-GKI-@TAG@-AnyKernel3.zip` - flashable kernel package

Raw kernel artifacts (`Image`, `System.map`, ABI/KMI files, kernel
headers) are kept in the workflow run's build artifacts and are not
published as release assets.

Issues and feedback: https://github.com/@REPO@/issues
