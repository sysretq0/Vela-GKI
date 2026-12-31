# Android 17 QPR2 BPF compatibility on Vela-GKI 5.10

How Vela-GKI boots Android 17 QPR2 (`android17-qpr2-release`, 26Q4,
SDK 37.2) on a 5.10 kernel with the stock GKI KMI, and what the ROM
building community does for the same problem.

Status on 6.1/6.12: no result of this 5.10 work is needed there. Both kernels
are already >= 5.15 and provide `bpf_get_netns_cookie()` for CGROUP_SOCKOPT and
SOCK_OPS plus `BPF_RET_BIND_NO_CAP_NET_BIND_SERVICE` natively, and their uname
already satisfies `NetBpfLoad`. Patches `0040`-`0055` are 5.10-only.

Status: patches `0040`–`0055` are in `patches/` and statically verified
to apply to 5.10.276 in series order. Android 17 QPR2 BPF compatibility was
tested and worked on device (2026-12-29). Verified KMI facts: no exported
symbol is added, removed or modified (the exported
`__cgroup_bpf_run_filter_sock_addr()` prototype is unchanged; a new
non-exported `..._flags()` helper carries the bind flag), and only the
root loader processes see the 5.15 release string.

## What blocks a 5.10 kernel

- **Minimum kernel version gate.** `NetBpfLoad` in
  `packages/modules/Connectivity` checks the kernel version from
  `uname()` before loading any program. Android 17 QPR2 is 26Q4, so the
  `26Q3` gate fires:

  ```
  NetBpfLoad: Android 26Q3 requires kernel 5.15.
  init: reboot,bpfloader-failed
  ```

  25Q4 requires 5.10, 26Q3 requires 5.15, 27Q2 requires 6.1. Android
  17 QPR1+ also drops `android12-5.10` / `android13-5.10` from the
  supported ACK list (the initial 17.0 release still listed both).
- **Per-version BPF programs.** Once the loader reports 5.15, the
  5.15-gated programs in `netd.o` are loaded: `inet4_bind` / `inet6_bind`,
  `getsockopt` / `setsockopt` variants and the `sockops` program
  (`prog_netd_sockops_prog`, 5.15 <= kver < 6.1). They call
  `bpf_get_netns_cookie()` on CGROUP_SOCKOPT and SOCK_OPS contexts
  (5.15) and `inet4/6_bind` return `BPF_ALLOW | 2`
  (`BPF_RET_BIND_NO_CAP_NET_BIND_SERVICE`) so netd can bind :53 and
  unprivileged ports (443/319/320/555).
- **QPR2 BpfHandler** attaches and requires the sockops pin from 26Q4 on
  regardless of kernel version, so the sockops program must exist.
- **Not a problem on 5.10:** BTF, BPF ring buffers (5.8), sk_storage,
  sk_lookup, `bpf_ktime_get_boot_ns` (5.8), dmabuf iterators and
  `@funcs` objects (only used on 6.6.118+, skipped at 5.15). The 6.1+
  programs (lock contention, wakeupsources, Wattson, `kernelstats/`)
  are skipped by `bpfloader` when 5.15 is reported (the telemetry and
  Wattson pipelines are also flag-gated and documented as GKI 6.1+).

## What the community does

| Approach | Where | Notes |
|---|---|---|
| `ro.bpf.kver_override=5.15.x` in `product.prop` | LineageOS / PixelOS forks of `system/bpf` + `Connectivity` | LineageOS wiki explicitly asks for this instead of spoofing `uname`. Needs ROM forks; the kernel's `uname` stays honest. |
| `ro.bpf.allow_legacy_kernel=1` | Evolution X / dreamlte port patches | Bypasses the minimum-kernel check and skips 5.15+ programs; also needs forks plus making 5.15-only pins optional. |
| Kernel `uname` override for BPF loader processes | Ki-kernel (4.19: `current_uid().val <= 1000` in `kernel/sys.c`), xbill9 Pixel 3a (4.9 reports 5.4), ROM `uname` spoofs | Works with an unmodified ROM/GSI; must not change the kernel's real utsname (module vermagic). |
| "Modern eBPF" kernel backports | acroreiser 4.14/4.19 trees, xbill9 4.9, Ki-kernel ("Modern eBPF backport for Android 16/17") | Brings ringbuf, sk_storage, netns cookie, kfuncs, etc. to pre-5.10 kernels. 5.10 already has most of it; only the specific 5.15 helpers above are missing. |
| Make test/critical programs optional | xbill9 `system/bpf` fork | `bpfRingbufProg` is marked `critical: true` in QPR2; skipped on user builds, loads fine on 5.10 (ringbuf is 5.8). |

## What Vela-GKI carries

Kernel-only (works with a stock Android 17 QPR2 ROM/GSI, no ROM forks):

- `patches/0040-bpf-netns-cookie-cgroup-sockopt.patch` — upstream
  `f1248dee954c`: `bpf_get_netns_cookie` for
  `BPF_PROG_TYPE_CGROUP_SOCKOPT`.
- `patches/0045-bpf-netns-cookie-sock-ops.patch` — upstream
  `6cf1770d63dd`: `bpf_get_netns_cookie` for
  `BPF_PROG_TYPE_SOCK_OPS`.
- `patches/0050-bpf-bind-no-cap-net-bind-service.patch` — upstream
  `772412176fb9`: bind return flag `BPF_RET_BIND_NO_CAP_NET_BIND_SERVICE`
  (5.10 port keeps the exported `__cgroup_bpf_run_filter_sock_addr()`
  prototype intact; a new non-exported `..._flags()` carries the flag,
  so GKI symbol CRCs are unchanged).
- `patches/0055-vela-bpf-loader-uname.patch` — `newuname()` reports
  `5.15.148-vela` (the platform requires >= 5.15.136) only to root
  `netbpfload`, `bpfloader` and `uprobestatsbpfload` processes. Everything
  else, including vendor modules and `uname -r` from a shell, still sees
  the real release build string (`5.10.276-android12-9-000NN-g...-Vela-GKI` on tagged releases).

CGROUP_SOCK_ADDR already had `bpf_get_netns_cookie` in 5.10, so the
bind4/bind6 5.15 verifier path works; only the return-value handling
was missing. `set_dscp_ether` (5.15-gated in QPR2) uses only pre-5.10
helpers and loads unchanged.

## Verification on device

```sh
# Real kernel version still shown to everything except the loaders:
adb shell uname -r

# Loader view (5.15) and successful load, no verifier failures:
adb logcat -d -s NetBpfLoad:* BpfLoader-rs:* | grep -E "kver|Loaded|FAIL"
# expect: kver:50f0094 (5.15.148), "Loaded total objects ...", no CRITICAL

# Pins from the 5.15 netd variants:
adb shell ls -l /sys/fs/bpf/netd_shared/prog_netd_sockops_prog \
    /sys/fs/bpf/netd_shared/prog_netd_bind4_inet4_bind \
    /sys/fs/bpf/netd_shared/prog_netd_getsockopt_prog 2>/dev/null

# DNS/netd sanity (bind :53 relies on the bind flag):
adb shell getprop init.svc.netd
adb shell dumpsys connectivity | head
```

Shell `uname -r` intentionally still reports 5.10 — that is the real
kernel; only the BPF loader processes are told 5.15.

## Limitations

- Tested on device (2026-12-29): Android 17 QPR2 boot/compatibility worked.
- Android 17 QPR2's eBPF kernel telemetry (`/sys/fs/bpf/kernelstats/`)
  and Wattson require GKI 6.1+ and are skipped at 5.15 by design.
- `android12-5.10` is EOL from Android 17 QPR1 per AOSP; CTS/VTS may
  report unsupported kernel, and future releases (27Q2+) will require
  6.1 helpers not present in 5.10.
- If a ROM already sets `ro.bpf.kver_override` or patches NetBpfLoad,
  this override is harmless (it only changes what the loaders see).
- `bpfloader` also runs the vendor BPF loader in the same process, so
  vendor `.bpf` programs whose `max_kver` is <= 5.15 would be skipped;
  vendor programs built for the stock 5.10 vendor image normally use
  `min_kver <= 5.10` and `max_kver = INF`, but verify the vendor BPF
  pins on device.
