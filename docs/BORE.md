# BORE scheduler on Vela-GKI 5.10

Vela-GKI carries a backport of **BORE 7.0.0** (Burst-Oriented Response
Enhancer) by Masahito Suzuki (`firelzrd/bore-scheduler`) for the 5.10 CFS
scheduler.

Status on 6.1/6.12: **not ported**. Both newer trees use EEVDF, while this
patch is a CFS adaptation; a separate EEVDF BORE port (firelzrd has 6.12/6.1
branches) is required before enabling `CONFIG_SCHED_BORE` there.

BORE 7.0.1 delta: only the RCU-safe `count_children_upto2()` walk applies
to this CFS backport and is included. The other two 7.0.1 fixes touch the
EEVDF sleep-credit code, which the CFS backport does not carry. 7.0.2-7.0.6
(extended-priority weights, thread-group subtree cache) are not ported.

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
- `kernel.sched_bore` — 0 default (off); write 1 to enable at runtime
- `kernel.sched_burst_inherit_type` (0/1/2)
- `kernel.sched_burst_smoothness` (0-3)
- `kernel.sched_burst_penalty_offset` (0-63)
- `kernel.sched_burst_penalty_scale` (0-4095)
- `kernel.sched_burst_cache_lifetime` (ns)

BORE is an out-of-tree scheduler policy and changes task weights; validate
UI latency, CPU-bound throughput, battery, and scheduler warnings on device
before treating it as stable.

## Device status

BORE 7.0.0 was tested on device (2026-12-29): it caused higher heat and
did not provide a good responsiveness/power tradeoff, so it is now **disabled
by default** (`sched_bore=0`). The code remains compiled in for users who want
to experiment; enable it explicitly with
`echo 1 > /proc/sys/kernel/sched_bore`. Check the live sysctl and
`/proc/sched_debug` rather than `dmesg` (the BORE init printk is not visible
through Android `dmesg`).

## How to test on device

From a root shell on the device (Magisk/KernelSU terminal, Termux with `su`,
or any terminal app running as uid 0) — no `adb` needed:

```sh
id                                                # uid=0(root)
cat /proc/sys/kernel/sched_bore                   # 0 = default (off)
ls /proc/sys/kernel/sched_burst_*
cat /proc/sched_debug 2>/dev/null | grep -m3 'se\.burst'
```

If using `adb`, the same commands work with `adb shell` and `su -c` around
writes; on-device root shells can write the sysctl directly.

Confirm the per-task burst fields appear (a debugfs/`sched_debug` build is
needed for the last command). Then test runtime control and A/B behavior:

```sh
cat /proc/sys/kernel/sched_bore        # 0 (default baseline CFS)
echo 1 > /proc/sys/kernel/sched_bore   # opt in to BORE
cat /proc/sys/kernel/sched_bore        # 1
echo 0 > /proc/sys/kernel/sched_bore   # opt back out
```

If writable via sysctl: `sysctl kernel.sched_bore=0` / `sysctl kernel.sched_bore=1`.
If the shell gets EACCES, the root manager may need the command run in its
own root context (`su -c ...`); do not disable SELinux just for this test.

For the responsiveness comparison, keep the same device/thermal state and
run a background CPU load on-device:

```sh
pids=""
i=0
while [ "$i" -lt "$(nproc)" ]; do
    yes > /dev/null &
    pids="$pids $!"
    i=$((i+1))
done
# launch/scroll apps now: am start -W, dumpsys gfxinfo ...
kill $pids
```

Launch an app with `am start -W`, scroll a long list and sample
`dumpsys gfxinfo`/`dumpsys SurfaceFlinger --latency`; repeat with
`sched_bore=0` and `1`, and check CPU throughput, battery (`dumpsys battery`)
and thermal (`cat /sys/class/thermal/thermal_zone*/temp`). After any run:

```sh
dmesg | grep -iE "warn|bug|soft lockup|hung task|sched"
```

Optionally exercise the tunables `sched_burst_inherit_type` (0-2),
`sched_burst_smoothness` (0-3), `sched_burst_penalty_offset` (0-63),
`sched_burst_penalty_scale` (0-4095), and `sched_burst_cache_lifetime` (ns);
keep notes so changes can be reverted with `echo 0 > .../sched_bore` or
reboot (unless persisted).
