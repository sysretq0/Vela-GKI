Backport of BBRv3 plus Protective Load Balancing (PLB) for
android12-5.10 (5.10.276), taken from WildKernels/kernel_patches
(common/bbrv3/0001-net-tcp-backport-BBRv3-to-android12-5.10-lts.patch).

The four new TCP_PLB exports in the original patch are dropped: all
callers are built-in (TCP_CONG_BBR3 is built in, tcp_plb.o is obj-y), so
no new ksymtab entries are needed and the GKI KMI symbol list stays
unchanged.
