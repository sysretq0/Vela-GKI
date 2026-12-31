net: tcp: backport BBRv3 + PLB to android14-6.1

Import the android14-6.1 BBRv3 backport from WildKernels/kernel_patches
(common/bbrv3/0001-net-tcp-backport-BBRv3-to-android14-6.1.patch, commit
252cb6d65180, author fatalcoder524). Original BBRv3 and PLB work by the
Google BBR team (Neal Cardwell et al.); Vela 5.10 carries the matching
0025-tcp-bbrv3-backport-5.10 patch.

The patch adds net/ipv4/tcp_bbr3.c and tcp_plb.c, CONFIG_TCP_CONG_BBR3,
CONFIG_DEFAULT_BBR3, and the tcp_plb_* sysctls. proc_dou8vec_minmax() is
already present and exported in 6.1, so the companion WildKernels sysctl
patches are not needed.

GENKSYMS-USE: the manual __GENKSYMS__ guards keep the exported layouts/CRCs
identical to stock 6.1 while BBRv3 uses extra runtime state: task_struct
untouched; tcp_sock bitfields reuse existing padding bits; tcp_skb_cb tx
timestamps stay 2x u64 via unions with the new 32-bit fields; new
tcp_ca_event/rate_sample fields are hidden from genksyms. 6.1 has no
gendwarfksyms (scripts/gendwarfksyms and CONFIG_GENDWARFKSYMS are absent),
so its Module.symvers CRCs are produced by genksyms, which honors these
guards. The `.stg` file is only the stock ABI symbol list/CRC baseline
compared by check-kmi.py (CI run 52984820640: KMI OK 8933/8933). 6.12 is
different: gendwarfksyms reads DWARF and ignores __GENKSYMS__ guards (see
the 6.12 0068 zstd msg).
