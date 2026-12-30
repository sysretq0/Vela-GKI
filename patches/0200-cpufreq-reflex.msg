cpufreq: add Reflex v0.4.0 governor (5.10 backport)

Port firelzrd's Reflex CPUFreq governor v0.4.0 (original patch targets
Linux 6.12.74) to the pinned android12-5.10 tree.  Reflex is schedutil
plus a measured fast path for rising load: it measures real CPU demand
from kcpustat between samples, tracks an envelope H with PELT-paced
decay and a running-time prior N, and requests the Energy-Model optimal
speed s*(p * lambda) as a floor.  Steady state remains schedutil.

5.10 adaptation:
- Built-in bool (CONFIG_CPU_FREQ_GOV_REFLEX=y), not a module.  Helper
  functions live in kernel/sched/cpufreq_schedutil.c and pelt.c with
  plain declarations in sched/cpufreq.h: no new EXPORT_SYMBOL entries
  and no KABI reserve slots.  No exported symbol or struct changes; the
  CI KMI CRC gate must stay 7298/7298.
- cpufreq_get_effective_util() maps 6.12's effective_cpu_util() shape
  onto 5.10's schedutil_cpu_util(), cpu_bw_dl(), uclamp_rq_get() and
  rt_rq_is_runnable(); raw util is returned like 5.10 schedutil and the
  1.25x headroom is applied by 5.10 map_util_freq().
- cpufreq_get_capacity_ref_freq() uses 5.10's reference choice
  (cpuinfo.max_freq when frequency-invariant, else policy->cur) so the
  5.10 map_util_freq() headroom is not doubled.
- cpufreq_pelt_decay() wraps pelt.c's decay_load() (works with ACK's
  adaptive PELT half-life, e.g. pelt=8).
- The 6.12 adjust_perf/single_perf path, cpufreq_driver_has_adjust_perf,
  cpufreq_driver_adjust_perf and the compat header are omitted; 5.10
  uses the single_freq/shared fast-switch paths.
- Energy Model uses 5.10's static em_perf_domain->table / nr_perf_states
  (no em_perf_table RCU pointer or table-replacement tracking).
- rfx_get_next_freq() calls GKI's trace_android_vh_map_util_freq hook
  before falling back to map_util_freq(), mirroring 5.10 schedutil.
- rfx_start() publishes update_util hooks in a second pass after all
  per-CPU state is initialized (no startup race on shared policies).
- latency_weight defaults to upstream 1000; CPU_FREQ_DEFAULT_GOV_REFLEX
  is intentionally not enabled.  Devices whose DT asks for "reflex"
  (itel S666LN policy0/policy6) select it; others keep schedutil.

Validation: applies cleanly to the pinned 5.10.276 files; build/KMI gate
and device tests (toggle/tunables, suspend/resume, thermal) still needed.

- 5.10 has no cppc_perf_to_khz(); rfx_cppc_perf_to_khz() implements the same
  lowest/nominal-frequency interpolation locally (converting 5.10's MHz
  caps to kHz) and falls back to policy->cpuinfo.max_freq instead of DMI.
