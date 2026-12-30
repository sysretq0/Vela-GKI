Backport of the FUSE-BPF implementation from Android Common Kernel
android13-5.10 to android12-5.10 (5.10.276). It is not upstream and is not
part of Google's android12-5.10 GKI; CONFIG_FUSE_BPF stays disabled by
default in btf.fragment and can be enabled by devices that use it.

KMI note: the new BPF_PROG_TYPE_FUSE enum member in
include/uapi/linux/bpf.h is wrapped in #ifndef __GENKSYMS__ so genksyms
does not change the checksums of existing bpf exports (the strict GKI
symbol-list check still passes).

Also corrects the FUSE passthrough fops check to
!(write_iter || (mnt_flags & MNT_READONLY)).

Obtains the FUSE program directly from struct file via
bpf_prog_get_type_file() (no temporary fd), keeping the caller's fput()
reference; the helper is internal (not exported) and FUSE_BPF now depends
on BPF_SYSCALL.

/sys/fs/fuse/features/fuse_bpf and the BPF_PROG_TYPE_FUSE sysfs attributes are
only registered when CONFIG_FUSE_BPF=y, so userspace does not probe
FUSE-BPF support when the feature is compiled out.

GENKSYMS-USE: BPF_PROG_TYPE_FUSE is appended to enum bpf_prog_type inside
#ifndef __GENKSYMS__ so genksyms keeps the existing bpf export CRCs and does
not treat the additive UAPI enum member as a change to existing types.  The
feature is compiled out unless CONFIG_FUSE_BPF=y.
