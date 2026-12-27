Backport of upstream commit f1248dee954c ("bpf: Allow
bpf_get_netns_cookie in BPF_PROG_TYPE_CGROUP_SOCKOPT", 5.15) to
android12-5.10 (5.10.276).

Android 17 QPR2's netd BPF programs gate getsockopt/setsockopt handling
on bpf_get_netns_cookie() for CGROUP_SOCKOPT programs; without the
helper the 5.15 variants fail verification and the loader aborts.

5.10 port: read atomic64_t net->net_cookie like the existing
sock/sock_addr helpers do, and place the helper under the same
CONFIG_NET guard as the existing sockopt helpers.
