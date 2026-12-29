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
