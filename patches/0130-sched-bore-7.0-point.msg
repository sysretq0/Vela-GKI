Backport BORE (Burst-Oriented Response Enhancer) 7.0.0 to the
android12-5.10 CFS scheduler.

Source: firelzrd/bore-scheduler BORE 7.0.0; CFS adaptation based on the
android12-5.10 backport in riza220201/itel-rs4-kernel (5.10 branch,
patches/bore-5.10-kmi.patch). Upstream EEVDF-only parts (slice protection,
deadline rescaling, sleep credit, futex placement, base-slice tuning) have
no 5.10 CFS counterpart and are not carried.

BORE 7.0.1 delta checked: of the three 7.0.1 fixes, the two sleep-credit
fixes (convert wake-up credit to virtual time, clear inherited credit on
fork) target the EEVDF sleep-credit code that this CFS backport does not
carry, so they are not applicable. The third fix, walking the task
children list with the RCU list iterator in count_children_upto2(), is
applied here (the fork-side list_add_tail_rcu/for_each_child_task RCU
conversion was already present). 7.0.2-7.0.6 add the extended-priority
weight table and thread-group subtree cache changes, which are not part
of this CFS backport.

Vela changes: the per-task BORE state is allocated separately as
struct bore_ctx and referenced by a single pointer in sched_entity's
ANDROID_KABI_RESERVE slot 1; slots 2-4 remain untouched reserves. The flow
is alloc/free in fork.c, reset in __sched_fork(), and null-safe accessors,
so the vendor ABI stays intact. Runtime toggle: kernel.sched_bore=0.

Allocation failure in dup_task_struct() leaves the context NULL and simply
disables BORE for that task instead of failing fork; all accessors and
teardown paths are NULL-safe.

Default is off (sched_bore=0, static key false) after on-device testing
showed overheating/regression; opt in at runtime with
`echo 1 > /proc/sys/kernel/sched_bore`.
