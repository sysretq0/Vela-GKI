Backport of upstream commit 772412176fb9 ("bpf: Allow rewriting to
ports under ip_unprivileged_port_start", 5.15) to android12-5.10
(5.10.276).

Android 17 QPR2's 5.15 bind4/bind6 BPF programs return
BPF_ALLOW | (1 << 1) (BPF_RET_BIND_NO_CAP_NET_BIND_SERVICE) so netd can
bind :53, shell can bind :555 and unprivileged ports (443, 319, 320)
can be bound without CAP_NET_BIND_SERVICE. 5.10's sock_addr hook treats
any return other than 1 as -EPERM and has no bind flag handling, so
those binds would be denied (breaking DNS) once the 5.15 variants load.

5.10 port notes:
- __cgroup_bpf_run_filter_sock_addr() is an exported GKI symbol; its
  prototype is kept unchanged to preserve the KMI CRC and a new
  non-exported __cgroup_bpf_run_filter_sock_addr_flags() carries the
  extra return-value flags.
- 5.10 runs the BPF hook before taking the socket lock (no
  BPF_CGROUP_RUN_PROG_INET*_BIND_LOCK macros), so the flags are read by
  the existing non-locking path in inet_bind()/inet6_bind().
- verifier return-range check for BPF_CGROUP_INET{4,6}_BIND widened to
  0..3, matching upstream.

Macro/API compatibility: the existing two-argument
BPF_CGROUP_RUN_PROG_INET{4,6}_BIND macros and
BPF_CGROUP_RUN_SA_PROG{,_LOCK} keep their stock signatures and call the
exported __cgroup_bpf_run_filter_sock_addr() (so out-of-tree modules built
against GKI headers do not gain an undefined reference to the new
non-exported flags helper).  The new BPF_CGROUP_RUN_PROG_INET{4,6}_BIND_FLAGS
and BPF_CGROUP_RUN_SA_PROG_FLAGS macros carry bind flags and are used only
by the built-in inet_bind()/inet6_bind() paths.
