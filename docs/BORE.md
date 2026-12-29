# BORE scheduler on Vela-GKI 5.10

Vela-GKI carries a backport of **BORE 7.0.0** (Burst-Oriented Response
Enhancer) by Masahito Suzuki (`firelzrd/bore-scheduler`) for the 5.10 CFS
scheduler.

## Scope

This is a CFS backport, based on the android12-5.10 CFS adaptation in
`riza220201/itel-rs4-kernel` (5.10 branch). The burst-penalty engine and
fork-time burst inheritance are carried; upstream's EEVDF-only features
(slice protection, deadline rescaling, sleep credit, futex waiting placement,
base-slice tuning) have no 5.10 CFS counterpart and are not included.

## KABI layout

Per-task BORE state lives in a separately allocated `struct bore_ctx`
referenced by one pointer in `sched_entity`'s `ANDROID_KABI_RESERVE(1)`
slot (`ANDROID_KABI_USE` keeps the genksyms CRC unchanged). Slots 2-4 remain
free reserves. Contexts are allocated in `dup_task_struct()`, reset in
`__sched_fork()`, and freed in `free_task()`.

## Runtime controls

- `CONFIG_SCHED_BORE=y` (enabled via `features.fragment`)
- `kernel.sched_bore` — 1 default, 0 disables at runtime
- `kernel.sched_burst_inherit_type` (0/1/2)
- `kernel.sched_burst_smoothness` (0-3)
- `kernel.sched_burst_penalty_offset` (0-63)
- `kernel.sched_burst_penalty_scale` (0-4095)
- `kernel.sched_burst_cache_lifetime` (ns)

BORE is an out-of-tree scheduler policy and changes task weights; validate
UI latency, CPU-bound throughput, battery, and scheduler warnings on device
before treating it as stable.

## Device status

The latest build (2026-12-29) including BORE 7.0.0 boots successfully on
device; behavior/performance A/B validation below remains to be completed.

## How to test on device

Use `adb` (commands writing sysctls need root):

```sh
adb shell 'dmesg | grep -i BORE'                  # BORE 7.0.0 banner
adb shell 'cat /proc/sys/kernel/sched_bore'       # 1 = active
adb shell 'ls /proc/sys/kernel/sched_burst_*'
adb shell 'cat /proc/sched_debug | grep -m3 "se\.burst"'
```

Confirm the per-task burst fields appear (a debugfs/`sched_debug` build is
needed for the last command). Then test runtime control and A/B behavior:

```sh
adb shell 'su -c "echo 0 > /proc/sys/kernel/sched_bore"'   # baseline CFS
adb shell 'cat /proc/sys/kernel/sched_bore'                # 0
adb shell 'su -c "echo 1 > /proc/sys/kernel/sched_bore"'   # BORE on
```

For the responsiveness comparison, keep the same device/thermal state and
run a background CPU load (`yes > /dev/null` per CPU, or `stress-ng --cpu`),
then launch an app (`am start -W`), scroll a long list and sample
`dumpsys gfxinfo`/SurfaceFlinger --latency. Repeat with `sched_bore=0` and
`1`, and also check CPU throughput and battery drain. After any run:

```sh
adb shell 'dmesg | grep -iE "warn|bug|soft lockup|hung task|sched"'
```

Optionally exercise the tunables `sched_burst_inherit_type` (0-2),
`sched_burst_smoothness` (0-3), `sched_burst_penalty_offset` (0-63),
`sched_burst_penalty_scale` (0-4095), and `sched_burst_cache_lifetime` (ns);
keep notes so changes can be reverted with `echo 1 > .../sched_bore` or
reboot (unless persisted).
