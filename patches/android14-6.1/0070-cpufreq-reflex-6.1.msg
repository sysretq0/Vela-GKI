cpufreq: add reflex governor 0.4.0 (6.1 backport)

Backport of the Vela 5.10 patch 0200-cpufreq-reflex (firelzrd/reflex
v0.4.0 by Masahito Suzuki) to android14-6.1.

Reflex is schedutil plus a per-CPU measured fast path for rising load:
it samples kcpustat idle time, keeps a PELT-paced envelope of observed
demand, and selects a speed floor from the Energy Model or a cube-law
power model. It remains opt-in per policy (scaling_governor "reflex");
the 6.1 default remains schedutil.

6.1 adaptation:
- cpufreq_get_capacity_ref_freq() uses the 6.1 arch_scale_freq_invariant()
  policy max_freq/cur rule.
- cpufreq_get_effective_util() uses effective_cpu_util(cpu, cpu_util_cfs,
  FREQUENCY_UTIL, NULL) plus the 6.1 uclamp/DL min/max clamps, matching
  sugov_get_util().
- cpufreq_cpu_dl_bw_exceeded() and cpufreq_pelt_decay() replace the
  5.10 schedutil/PELT helper gaps; all helpers are built-in and not
  exported, so no new KMI symbols are introduced.

Kconfig: CPU_FREQ_GOV_REFLEX depends on CPU_FREQ && SMP &&
CPU_FREQ_GOV_SCHEDUTIL, selects CPU_FREQ_GOV_ATTR_SET and IRQ_WORK.
Build with CONFIG_CPU_FREQ_GOV_REFLEX=y via features.fragment.
