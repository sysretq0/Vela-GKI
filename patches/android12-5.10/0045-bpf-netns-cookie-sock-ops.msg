Backport of upstream commit 6cf1770d63dd ("bpf: Allow
bpf_get_netns_cookie in BPF_PROG_TYPE_SOCK_OPS", 5.15) to
android12-5.10 (5.10.276).

Android 17 QPR2's 5.15+ sockops program starts with
isnt_root_netns(skops) -> bpf_get_netns_cookie(skops) and Android 17
QPR2's BpfHandler attaches/requires that program unconditionally from
26Q4 on. Without the helper, loading the 5.15 sockops program fails
the verifier and system_server aborts waiting for its pin.

5.10 port: reuse __bpf_get_netns_cookie() and wire the helper into
sock_ops_func_proto().
