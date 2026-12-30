Backport of BBRv3 plus Protective Load Balancing (PLB) for
android12-5.10 (5.10.276), taken from WildKernels/kernel_patches
(common/bbrv3/0001-net-tcp-backport-BBRv3-to-android12-5.10-lts.patch).

The four new TCP_PLB exports in the original patch are dropped: all
callers are built-in (TCP_CONG_BBR3 is built in, tcp_plb.o is obj-y), so
no new ksymtab entries are needed and the GKI KMI symbol list stays
unchanged.

5.10 port adjustments: bbr3_init() falls back to Reno if the per-socket
allocation fails (TCP_CONG_BBR3 is bool because tcp_reno is not exported);
bbr3_get_info()/INET_DIAG stats are dropped because get_info() is called
without the socket lock; PLB per-net defaults are inherited from init_net
inside plb_net_init() instead of tcp_sk_init().

GENKSYMS-USE: hides BBRv3-only fields from genksyms so the existing
tcp_congestion_ops/export CRCs stay unchanged: tcp_skb_cb keeps its 16-byte
tx timestamp area via unions (u64 timestamps become u32 + bitfields),
rate_sample grows by appended trailing fields, and tcp_bbr_info gains
trailing UAPI fields.  BBRv3/PLB are built-in; vendor modules using these
types directly need a layout audit before relying on this patch.
