# Boot test checklist

Run before shipping a kernel build.

- Boot to home screen; `dmesg | grep -iE 'fuse|bpf|stack'` has no new errors.
- `/sdcard` read/write: create, read back, and delete a file; verify
  `mount | grep fuse` shows the FUSE mount and big files transfer cleanly.
- AppFuse: install/open an app that uses the FUSE-backed app data path
  (e.g. a media app with scoped storage) and confirm reads/writes succeed.
- Vendor modules: `lsmod` lists the stock vendor modules and
  `dmesg | grep -i 'module'` has no load errors, and Wi-Fi/display/touch work.
- `adb shell uname -r` reports `5.10.276-android12-9-g…-Vela-GKI`.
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

- Android 17 QPR2 BPF compatibility (see `docs/ANDROID17-QPR2-BPF.md`):
  `dmesg | grep -i bpfloader` has no failures, `logcat -d -s NetBpfLoad:* BpfLoader-rs:*`
  shows `kver:50f0094` and `Loaded total objects` with no verifier errors,
  `/sys/fs/bpf/netd_shared/prog_netd_sockops_prog` and `prog_netd_bind4_inet4_bind`
  exist, netd does not abort, and DNS/network work. `adb shell uname -r` still
  reports `5.10.276-android12-9-...-Vela-GKI`; only the BPF loader processes see 5.15.
