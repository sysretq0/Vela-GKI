cpufreq: add reflex governor v0.4.0 from upstream 6.12 source (6.1)

Ported from firelzrd/reflex v0.4.0, commit f0a6678, file
patches/0001-linux6.12.74-reflex-v0.4.0.patch (upstream targets Linux
6.12.74), adapted to android14-6.1, not copied from the Vela 5.10
adaptation. This keeps the full upstream v0.4.0 implementation:

- rfx_update_single_perf()/cpufreq_driver_adjust_perf() fast path,
  rfx_floor_util(), rfx_em_changed() and cpufreq_reflex_compat.h.
- Measured envelope and PELT helpers from upstream, including
  map_util_perf() on H and the I/O wait boost paths.
- cppc_perf_to_khz() is available in 6.1, so the upstream CPPC call is
  kept rather than the 5.10 local interpolation.

6.1 scheduler/EM adaptations:
- cpufreq_get_effective_util() uses 6.1's four-argument
  effective_cpu_util(), reconstructs the 6.12 min/max values (irq + DL
  bandwidth/uCLAMP_MIN, uCLAMP_MAX), and returns the equivalent of
  6.12 sugov_effective_cpu_perf() (map_util_perf() with min/max clamp).
- cpufreq_get_capacity_ref_freq() uses 6.1's arch_scale_freq_invariant()
  max_freq/cur choice.
- Energy Model uses 6.1's static em_perf_domain->table/nr_perf_states;
  rfx_em_changed() still compares the table pointer, without the 6.12
  em_perf_table/RCU pointer.
- Preserved Android 6.1 hooks: trace_android_vh_map_util_freq() in
  rfx_get_next_freq() and trace_android_vh_set_sugov_sched_attr() for
  the slow-path kthread.
- Built-in bool (CONFIG_CPU_FREQ_GOV_REFLEX=y), opt-in per policy; no
  export-only changes and no new exported symbols/KMI entries. Same
  policy as 5.10. core_initcall init (no module_exit).

Validation: applies cleanly to pinned 6.1.196 (f7576cf5aecb); CI
build/KMI and on-device testing pending.
