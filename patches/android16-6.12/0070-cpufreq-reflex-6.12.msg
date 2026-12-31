cpufreq: add reflex governor v0.4.0 from upstream 6.12 source

Ported from firelzrd/reflex v0.4.0, commit f0a6678, file
patches/0001-linux6.12.74-reflex-v0.4.0.patch (upstream targets Linux
6.12.74), not from the Vela 5.10 adaptation. This keeps the full
upstream v0.4.0 implementation that the 5.10 backport had to trim:

- rfx_update_single_perf() and cpufreq_driver_adjust_perf() fast path,
  including rfx_floor_util() and rfx_em_changed() in that path.
- cpufreq_reflex_compat.h for the 6.12 adjust_perf signature.
- Full Energy Model table tracking (em_perf_table under RCU), with
  rebuild on table replacement.
- cppc_perf_to_khz() instead of the local 5.10 interpolation.
- Upstream util computation: cpufreq_get_effective_util() returns
  sugov_effective_cpu_perf() (DVFS headroom applied) and rfx_util()
  applies map_util_perf() to the measured envelope H.
- Upstream tunables implementation with to_gov_attr_set()/const ktype.

Vela GKI integration kept minimal:
- Built-in bool (CONFIG_CPU_FREQ_GOV_REFLEX=y), opt-in per policy; the
  upstream tristate/module path and its EXPORT_SYMBOL_GPL additions
  (arch/x86/aperfmperf.c, arch_topology.c, cpufreq.c, kthread.c,
  sched/cpufreq.c, sched/syscalls.c) are intentionally not taken, so no
  new exported symbols/KMI entries are added. Same policy as 5.10.
- core_initcall init (no module_exit) since built-in.
- Preserved the Android GKI trace_android_vh_map_util_freq() hook in
  rfx_get_next_freq(), matching 6.12 schedutil's get_next_freq().
- Helpers in schedutil/pelt are non-exported but otherwise identical
  to upstream v0.4.0.

Validation: applies cleanly to pinned 6.12.123 (c3107f4a076a); local
syntax compile of build_policy.c (schedutil/pelt) and cpufreq_reflex.c
passes. CI build/KMI and on-device testing pending.
