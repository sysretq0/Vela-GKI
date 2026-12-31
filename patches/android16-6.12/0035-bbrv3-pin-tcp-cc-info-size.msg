net: tcp: pin union tcp_cc_info size for BBRv3 KABI

BBRv3 adds KABI-ignored fields to struct tcp_bbr_info via
ANDROID_KABI_IGNORE, growing its DWARF byte_size. Although
tcp_bbr_info itself is pinned to 20 bytes, union tcp_cc_info (which
embeds it) still reports its compiler byte_size (52) in gendwarfksyms,
changing CRCs for ABI symbols whose type expansion reaches
struct tcp_congestion_ops/tcp_cc_info (tcp_done, tcp_poll,
tcp_read_*, tcp_recv_skb, tcp_sendmsg_locked, tcp_sock_set_*).

Add ANDROID_KABI_BYTE_SIZE(tcp_cc_info, 20) to restore the stock 6.12
ABI size.
