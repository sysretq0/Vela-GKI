# Boot test checklist

Run before shipping a kernel build.

**Current release candidate:** `v2.7.0-rc1` builds all three series
(`android12-5.10`, `android14-6.1`, `android16-6.12`) with the KernelSU kernel
side (pinned `a5340024cb4d027e9f317328357f0b8ea0c11998`; sucompat default on
and toggleable at runtime) and the NetHunter built-ins. The 5.10 device
validation below is from `v2.2.0` and the 2026-12-29 build (filesystem
backports, BORE, `futex_waitv`, `POSIX_MQUEUE`, single-slot SYSVIPC, the
Droidspaces config, max_map_count, ADIOS, binder bitmap, container security
fixes and Reflex 0.4.0). The post-v2.2.0 patch/CI cleanup commits, KernelSU and
NetHunter changes are static/CI-verified only and await a device retest. The
6.1 and 6.12 trees pass CI builds/KMI checks (6.12 with stock Clang 19) but
have no on-device boot test yet.

### Device validation results (reported on device, 2026-12-29)

| Area | Result | Notes |
|---|---|---|
| Boot to home screen | PASS | `v2.2.0` booted cleanly |
| BBRv3 | PASS | Worked great |
| Droidspaces | PASS | Worked (namespaces/IPC/devtmpfs configured) |
| Android 17 QPR2 BPF compatibility | PASS | Worked on device |
| MGLRU (older v14 backport) | PASS | Worked well; known limitations remain |
| clk global lookup | PASS | Boot noticeably faster |
| BORE 7.0.0 | FAIL / off | Higher heat; default changed to off (`sched_bore=0`) |
| ADIOS 4.0.0-rc1 (opt-in) | PASS | Listed and selected on `sdc`; `adios_version` reports `4.0.0-rc1` |
| Reflex CPUFreq governor 0.4.0 | PASS | Tested on device by the maintainer |
| Filesystem soak, futex_waitv, POSIX MQ/SYSVIPC standalone, NTSync | PENDING | Checks below not yet recorded |
| Post-v2.2.0 patch/CI cleanup (`f960572`, `80f5515`) | PENDING | Static apply/preflight only; CI build/device retest not recorded |
| KernelSU kernel side + sucompat runtime toggle | PENDING | CI build only; verify manager/ksud handshake and toggle without reboot |
| NetHunter built-ins (5.10; SDR+NETLINK_DIAG on 6.1/6.12) | PENDING | CI build only; verify drivers/config on device |

The checks below remain the feature-level validation matrix for the pending
areas.


- Boot to home screen; `dmesg | grep -iE 'fuse|bpf|stack'` has no new errors.
- `/sdcard` read/write: create, read back, and delete a file; verify
  `mount | grep fuse` shows the FUSE mount and big files transfer cleanly.
- AppFuse: install/open an app that uses the FUSE-backed app data path
  (e.g. a media app with scoped storage) and confirm reads/writes succeed.
- Vendor modules: `lsmod` lists the stock vendor modules and
  `dmesg | grep -i 'module'` has no load errors, and Wi-Fi/display/touch work.
- `adb shell uname -r` reports `5.10.276-android12-9-000NN-g…-Vela-GKI` on tagged release builds; manual and local builds report the stock-shaped `5.10.276-android12-9-000NN-g…` without the suffix.
- If `CONFIG_FUSE_BPF` is ever enabled, also run the AppFuse checks above
  and confirm no `fuse_bpf` WARNs/errors in dmesg.

- `adb shell cat /proc/sys/net/ipv4/tcp_congestion_control` reports `bbr3`
  and `/proc/sys/net/ipv4/tcp_plb_enabled` exists; TCP traffic works with
  no tcp warnings in dmesg.

- BBRv3 runtime: run a bulk transfer over Wi-Fi/cellular (and if root has
  `tc`, use `tc qdisc add dev <iface> root netem loss 2%` on a test link)
  with `bbr3` and with `cubic` (`sysctl -w net.ipv4.tcp_congestion_control=...`);
  check `dmesg | grep -iE 'WARNING|BUG|tcp'` stays clean.
- Network namespaces: `unshare -n true` works and a new netns inherits
  `/proc/sys/net/ipv4/tcp_plb_*` from init_net.

- NTSync: `adb shell ls -l /dev/ntsync` shows the misc device, `dmesg | grep -i ntsync`
  is clean, and a Wine/Proton/Box64 app that uses NT sync objects runs.

- MGLRU: `cat /sys/kernel/mm/lru_gen/enabled` reports `0x0003` (main switch +
  leaf accessed-bit clearing; non-leaf bit `0x0004` is not enabled);
  run memory pressure with zram/swap active, check cgroup/memcg workloads and
  `dmesg` for mm/vmscan warnings. Test fallback with `echo 0 > /sys/kernel/mm/lru_gen/enabled`.
  See `docs/MGLRU.md` for the known limitations of this backport.

- CMA skip (patch 0090): run memory pressure with a CMA-heavy workload (camera /
  GPU / media allocate) plus zram/swap; check dmesg has no OOM/kswapd stalls and
  `cat /proc/pagetypeinfo` still shows CMA blocks; classic LRU fallback
  (`echo 0 > /sys/kernel/mm/lru_gen/enabled`) also boots and reclaims cleanly.

- Android 17 QPR2 BPF compatibility (see `docs/ANDROID17-QPR2-BPF.md`):
  `dmesg | grep -i bpfloader` has no failures, `logcat -d -s NetBpfLoad:* BpfLoader-rs:*`
  shows `kver:50f0094` and `Loaded total objects` with no verifier errors,
  `/sys/fs/bpf/netd_shared/prog_netd_sockops_prog` and `prog_netd_bind4_inet4_bind`
  exist, netd does not abort, and DNS/network work. `adb shell uname -r` still
  reports `5.10.276-android12-9-...-Vela-GKI`; only the BPF loader processes see 5.15.

- Zstd 1.5.7 / LZO / XZ (see `docs/BACKPORT-CANDIDATES.md`):
  `adb shell cat /proc/crypto | grep -A6 -E "name +: (zstd|lzo|lzo-rle)"` lists
  the algorithms with `driver : zstd-generic` / `lzo-generic`; boot log has no
  zstd/lzo/f2fs errors. Exercise f2fs compression if /data is mounted with
  `compress_algorithm=zstd` (or compress a file via `f2fs_io setflags compression`
  if available) and verify reads/writes succeed. `CONFIG_XZ_DEC_ARM64=y` is a
  decompressor-only path (xz streams with the ARM64 BCJ filter); no runtime knob.
- arm64 pgtables batching: boot to home with no `WARNING`/`BUG` in dmesg; page
  table dumps (`/sys/kernel/debug/kernel_page_tables`, if debugfs mounted) match
  before/after; optional: compare `dmesg` timestamps around `Booting Linux` and
  `Freeing unused kernel memory`.
- clk hashtable (patch 0100): boot to home; `cat /sys/kernel/debug/clk/clk_summary`
  lists all expected clocks with no duplicates/missing entries, `dmesg | grep -i clk`
  has no errors, and modules that register clocks (display, camera, modem) load cleanly.

- Filesystem backports (0110-0125): mount f2fs `/data` with
  `compress_algorithm=zstd` and a non-default `compress_level`; create, read,
  overwrite, delete and power-cycle files; run `dmesg | grep -iE 'ext4|f2fs|jbd2|fuse|ovl'`
  and confirm there are no WARN/BUG/error messages. Exercise an ext4 loop image
  (mount, xattr, unmount, fsck) and confirm stock vendor modules still load.

- BORE (patch 0130, default off): `cat /proc/sys/kernel/sched_bore` reports
  `0` by default (on-device testing showed higher heat, so it is opt-in).
  `ls /proc/sys/kernel/sched_burst_*` lists the tunables; with `echo 1 >
  /proc/sys/kernel/sched_bore`, `/proc/sched_debug` shows `se.burst_time`
  fields (the BORE init printk is not visible through Android `dmesg`).
  Opt-in testing compares `sched_bore=0` vs `1`; revert with `echo 0`.

- futex_waitv (patches 0140/0142): `syscall 449` returns a real futex
  index/error (not `-ENOSYS`) from both 64-bit and 32-bit processes; test a
  `FUTEX_WAITV` waiter with two words, timeout and wake paths, or run
  Wine/Proton with `WINEFSYNC_FUTEX_WAITV=1`; `dmesg` has no futex warnings.
- POSIX MQ / SysV IPC / IPC namespaces (patches 0145, 0150): `mq_open`,
  `mq_send`/`mq_receive`, `/proc/sys/fs/mqueue` exist; `ipcmk -M`/`-S`,
  `ipcs`, `shmat` and `semop` work; `unshare -i` (or `/proc/self/ns/ipc`)
  creates a private IPC namespace; `/proc/sysvipc/{sem,msg,shm}` list entries;
  `dmesg` has no ipc warnings and module/ABI checks stay clean.

- Droidspaces (GKI-safe config set): run `droidspaces check` (Settings ->
  Requirements -> Check Requirements) and confirm PID/mount/UTS/IPC namespaces,
  seccomp, devtmpfs, cgroup v2, network namespace/veth/bridge, IPv6 NAT, macvlan,
  overlayfs, FUSE/TUN, user namespaces and tmpfs ACL/xattr probes pass; verify
  `/proc/self/ns/pid` and `/dev` devtmpfs work. `CFS_BANDWIDTH`/`CGROUP_PIDS`
  are intentionally off, so `--cpus`/`--pids-limit` are expected to be skipped.
- vm.max_map_count (patch 0160): `adb shell cat /proc/sys/vm/max_map_count`
  reports `1048576`; a Wine/Proton/Winlator workload with many mappings starts
  without hitting the stock 65530 limit.
- ADIOS I/O scheduler (patch 0170, opt-in): `cat /sys/block/<dev>/queue/scheduler`
  lists `[mq-deadline]`/`[bfq]` by default and includes `adios`; write `adios`
  to the same file to switch, benchmark mixed I/O (large copy + app launch)
  against the previous scheduler, and confirm `cat .../queue/iosched/adios_version`
  reports `4.0.0-rc1`; switch back or reboot to restore the default.
- Binder descriptor bitmap (patch 0180): app launches, SurfaceFlinger/input and
  binder-heavy workloads run normally; `dmesg | grep -i binder` has no ref/desc
  warnings or new failures, and the stock vendor modules still load (KMI gate).
- Container security fixes (patch 0190): overlayfs copy_file_range across
  layers still works, `unshare -n`/netns teardown with ULOG/NFLOG logging
  active produces no warnings or use-after-free splats, and cpuset v2
  containers behave as before.
- Reflex CPUFreq governor (patch 0200, opt-in; tested on device by the maintainer): `cat /sys/devices/system/cpu/cpufreq/policy*/scaling_available_governors`
  includes `reflex`; `cat /sys/devices/system/cpu/cpufreq/reflex/version`
  reports `0.4.0` and `latency_weight` is `1000`; on S666LN the DT selects
  `reflex` for policy0/policy6. Toggle policies back to `schedutil` and
  compare burst latency, heat and battery, then test suspend/resume cycles
  and a reboot loop for SODs/regressions; `dmesg` must have no warnings/Oops.

- KernelSU (all series): with the upstream KernelSU manager installed, confirm
  the module/WebUI handshake works and the kernel side reports the expected
  `KSU_VERSION` (`30000 +` the fork commit count written by `setup.sh`).
  With sucompat on (default), `/system/bin/su` resolves and `su -c id` works.
  Toggle the `su_compat` feature off in the manager: its newfstatat/faccessat
  hooks are removed immediately and, once the boot consumer has ended (first
  zygote) and `adb_root` is off, `dmesg` logs `direct exec hooks removed`;
  normal app launches/modules keep working without exec-hook checks. Toggle
  it back on and confirm `direct exec hooks installed` and `su` works again
  with no reboot.
- NetHunter: on 5.10 `zcat /proc/config.gz | grep -E 'CONFIG_(USB_SERIAL_CH341|USB_SERIAL_FTDI_SIO|USB_SERIAL_PL2303|USB_AIRSPY|USB_HACKRF|BT_HCIBTUSB|CAN)='`
  shows `=y`; attach/test an adapter or SDR and check `dmesg` has no
  probe/module errors. On 6.1/6.12 confirm `USB_AIRSPY`, `USB_HACKRF` and
  `NETLINK_DIAG` are `=y` while BT/CAN/USB_SERIAL stay stock `=m` modules in
  `system_dlkm` (external Wi-Fi drivers are not included).

Note: `patches/<version>/` are statically checked to apply to the pinned ACK
commit in series order in a scratch tree.
`scripts/preflight.sh` also runs `scripts/check-patch-hygiene.py`, which
rejects added-line trailing whitespace, duplicate new-file creation,
cross-patch Makefile source dependencies, and manual `__GENKSYMS__` guards
without a `GENKSYMS-USE:` rationale in the matching `.msg`. The CI build
(`workflow_dispatch` / `v*` tag) runs `scripts/preflight.sh`, checks every
required `.config` option, validates all stock ABI symbols against
`Module.symvers` with CRC matching (`scripts/check-kmi.py`; 7298 XML symbols
on 5.10, 8933 STG symbols on 6.1), checks the kernel release string, and
packages a pinned AnyKernel3 with a SHA-256 checksum. Device testing is still
required before calling a build good.

CRC mechanism note: 5.10 and 6.1 build CRCs with genksyms (`scripts/gendwarfksyms`
is absent from 6.1 and `CONFIG_GENDWARFKSYMS` does not exist there), so
manual `__GENKSYMS__` guards genuinely hide types from the CRC input; the
`.stg` file on 6.1 is only the stock ABI symbol/CRC baseline. 6.12 uses
gendwarfksyms, which reads DWARF and ignores `__GENKSYMS__` guards (so layout
hiding there must use `ANDROID_KABI_*`/STG mechanisms or leave the type
opaque, as the 6.12 zstd patch does).

Artifacts: CI uploads `out/<version>/dist` as `Vela-GKI-<version>-dist` and a
separate `Vela-GKI-<version>-debug` artifact with the built `.config`, symbol
maps, module metadata and any `.vmlinux.cmd`/`.vmlinux.o.cmd`/`vmlinux.lds`/
`compile_commands.json` files the backend emits (debug-kit layout adapted from
[nullptr-t-oss/Dragonw1nd-Kernels](https://github.com/nullptr-t-oss/Dragonw1nd-Kernels)).
The debug artifact is for ramoops/dmesg symbol work and is not part of the
release assets.

- **NetHunter** — on 5.10 the in-tree NetHunter drivers (USB serial, Airspy/
  HackRF SDR, Bluetooth HCI USB, CAN) are built in via
  `fragments/android12-5.10/nethunter.fragment`. On 6.1/6.12 only built-ins
  that do not change the stock GKI `=m` module split are enabled (SDR +
  `NETLINK_DIAG`); BT/CAN/USB_SERIAL stay in `system_dlkm` and external Wi-Fi
  drivers are not shipped by the boot-only zip. The in-tree driver/config set
  is adapted from [nullptr-t-oss/Dragonw1nd-Kernels](https://github.com/nullptr-t-oss/Dragonw1nd-Kernels)
  by nullptr_t.

- **KernelSU** — kernel side comes from the Vela fork
  (`https://github.com/sysretq0/KernelSU`) instead of patch files in the
  series. Each `versions/*.conf` pins `KERNELSU_REV` (currently
  `a5340024cb4d027e9f317328357f0b8ea0c11998`, three commits on top of upstream
  `0225fe2780312e9a8187eb289356c78da5551d86`); `bootstrap-gki.sh` fetches it
  with a blobless sparse clone (`--filter=blob:none`, paths `kernel` and
  `uapi`, no full clone), then runs the fork's `kernel/setup.sh --copy
  --no-update`, which copies `kernel/` and `uapi/` into `drivers/kernelsu`
  and writes `ksu_version` (`30000 + git rev-list --count HEAD`) so Kbuild
  uses the correct `KSU_VERSION` without unshallowing. sucompat defaults on
  like upstream and is toggleable (`su_compat` feature); disabling it clears
  the `su_compat` consumer, removing its direct newfstatat/faccessat hooks
  immediately and, when no other consumer is active, the exec hooks;
  enabling it reinstalls them without a reboot. All exec/newfstatat/faccessat
  hooks are direct syscall-table hooks calling saved originals; the
  setresuid hook is a direct hook that stays installed. Exec hooks are
  installed only while a consumer is active (boot until first zygote,
  `adb_root`, `su_compat`), so with all consumers off the exec hooks and, with
  sucompat off, its stat hooks are removed. The supercall/UAPI, sys_reboot fd
  handshake, manager/ksud module/WebUI ABI and stock KMI are unchanged;
  manager/ksud userspace is not bundled (use the upstream manager).

Build caching: 5.10 legacy builds use ccache (capped at 1.0G, restored/saved
under a branch-neutral key, pruned to the newest entry). 6.1/6.12 Kleaf builds
do not use ccache; CI passes `--disk_cache=$RUNNER_TEMP/bazel-disk-cache` (via
`KLEAF_DISK_CACHE`) and restores/saves that Bazel disk cache per version,
pruning to the newest entry. The job summary reports Bazel disk-cache
size/file count for Kleaf instead of empty ccache stats. Toolchains are
cached separately (`aosp-clang-*`, `gki-*-tools`); ccache is not a toolchain
cache. Artifacts/releases are build outputs, not compile caches, so they
cannot replace either mechanism.

## 6.1 (`android14-6.1`) boot checklist

Status: the 6.1 bootstrap, Kleaf workspace, config assertions, full compile,
BTF and STG KMI check pass CI. The pre-reflex 5.10 parity backports
(clk hashtable `0060`, XZ ARM64 BCJ `0062`, arm64 pgtables `0064`, cpuset fix
`0066`, zstd 1.5.7 `0068`), Reflex `0070`, the NetHunter built-ins and the
pinned Vela KernelSU kernel side are in the tree; **no 6.1 device boot has
been recorded yet**. LZO safe compressor, CMA skip, `futex_waitv`, MGLRU,
binder dbitmap and FUSE-BPF are upstream in 6.1. BORE is not ported.

- `adb shell uname -r` reports `6.1.196-android14-11-000NN-g…` (KMI
  generation 11, padded shallow-clone count) on manual/local builds, and
  `6.1.196-android14-11-000NN-g…-Vela-GKI` on tagged release builds; confirm
  it is not `*-maybe-dirty`.
- Vendor modules: `lsmod` lists the stock vendor modules on a 6.1 device with
  no `disagrees about version of symbol` errors; Wi-Fi/display/touch work.
  Do not add/remove GKI `=m` modules unless `system_dlkm` is updated.
- `dmesg | grep -iE 'avc|bpf|btf|stack'` has no new errors; `/sys/kernel/btf/vmlinux`
  exists and is readable.
- BBR/CAKE: `/proc/sys/net/ipv4/tcp_congestion_control` reports `bbr`;
  `tc qdisc add dev <iface> root cake` loads; ipset/iptables/nft helper
  options used by UFW/Fail2Ban work (`ipset create t hash:net`).
- Droidspaces: `droidspaces check` passes PID/mount/UTS/IPC/user/net
  namespaces, devtmpfs, macvlan, overlayfs, tmpfs ACL/xattr, IPv6 NAT;
  `unshare -i`, `ipcmk -M`, `ipcs`, `unshare -n`, `unshare -p` work. POSIX MQ
  is stock (`CONFIG_POSIX_MQUEUE=y`). SYSVIPC KABI: confirm module loading
  stays clean (task_struct slot 6 used by `0010-sysvipc-single-slot.patch`;
  slots 7-8 remain free).
- BBRv3: `/proc/sys/net/ipv4/tcp_congestion_control` reports `bbr3` and
  `/proc/sys/net/ipv4/tcp_plb_enabled` exists; bulk transfer with `bbr3` and
  `cubic` stays clean in dmesg (same runtime checks as the 5.10 BBRv3 list).
- NTSync: `/dev/ntsync` exists, `dmesg | grep -i ntsync` is clean, and a
  Wine/Proton/Box64 workload using NT sync objects runs.
- ADIOS (opt-in): `/sys/block/<dev>/queue/scheduler` lists `adios` alongside
  the default; switching to `adios` reports `adios_version` `4.0.0-rc1` and
  benchmarks cleanly; boot default remains unchanged.
- `cat /proc/sys/vm/max_map_count` reports `1048576` (patch `0020`).
- KernelSU/NetHunter: same KernelSU check as the 5.10 item (fork pin,
  manager/ksud handshake, sucompat default on, runtime toggle without reboot,
  module/WebUI); confirm SDR (`USB_AIRSPY`/`USB_HACKRF`) and `NETLINK_DIAG`
  are built in while BT/CAN/USB_SERIAL stay stock `system_dlkm` modules.
- AnyKernel3 zip: flashing onto a 6.1 device is accepted
  (`android14-11 OK`), flashing a 5.10 boot is refused unless `allow-any-6.1`
  is present; recovery/flasher kernel is ignored (target boot inspected).
- Boot/reboot loop and suspend/resume on the test device with stock
  `system_dlkm` modules; capture `dmesg`, `logcat`, and ramoops on failure.
- Boot-header v4 + `init_boot` device note: the zip patches `boot` only; keep
  the stock `init_boot` and `vendor_boot` partitions unchanged.

## 6.12 (`android16-6.12`) boot checklist

Status: the 6.12 bootstrap, bzlmod Kleaf build, config assertions, BTF and STG
KMI check pass CI with stock Clang r536225 (Clang 19), Rust 1.82.0.p2
(`CONFIG_RUST=y`, `CONFIG_RUST_INLINE_HELPERS=y`,
`CONFIG_ANDROID_BINDER_IPC_RUST=m`) and NDK r27. The pre-reflex parity
backports (cpuset fix `0066`, zstd 1.5.7 `0068`; XZ ARM64 BCJ, pgtables, clk
hashtable, LZO safe, CMA skip and binder dbitmap are already upstream),
Reflex `0070`, the NetHunter built-ins and the pinned Vela KernelSU kernel
side are in the tree; **no 6.12 device boot has been recorded yet**. LTO is
forced to `none` because 6.12's Kconfig disables Rust when BTF and LTO are
both enabled. Clang 24 is intentionally not used: its DWARF sharing exposes
legacy `gendwarfksyms` comma differences and fixing the script changes 103
STG CRCs; stock Clang 19 matches the STG ABI.

- `adb shell uname -r` reports `6.12.123-android16-7-000NN-g…-4k` on
  manual/local builds and `…-Vela-GKI-4k` on tagged builds (the stock 6.12 GKI
  config sets `CONFIG_LOCALVERSION="-4k"`); confirm no `-maybe-dirty`.
- Stock vendor modules load without `disagrees about version of symbol`
  errors; test `binder.impl=rust` and `lsmod | grep rust_binder` on a 6.12
  device.
- `/sys/kernel/btf/vmlinux` exists; `dmesg` has no new Rust/BTF/BPF errors.
- BBR/WireGuard/MGLRU and stock 6.12 networking helpers work; Droidspaces
  config and pre-reflex 5.10 parity backports are included. Check zstd version
  (`/proc/crypto` zstd / f2fs compression), page-table boot sanity, cpuset v2
  container behavior and `clk_summary` as in the 5.10 checklist.
- KernelSU/NetHunter: same KernelSU check as the 5.10 item (fork pin,
  manager/ksud handshake, sucompat default on, runtime toggle without reboot,
  module/WebUI); confirm SDR (`USB_AIRSPY`/`USB_HACKRF`) and `NETLINK_DIAG`
  are built in while BT/CAN/USB_SERIAL stay stock `system_dlkm` modules.
