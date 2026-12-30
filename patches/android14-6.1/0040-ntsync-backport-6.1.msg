misc: backport NT synchronization primitive driver (ntsync) to 6.1

Import the 6.1 ntsync backport from WildKernels/kernel_patches:
common/ntsync/ntsync_base.patch (drivers/misc/ntsync.c and
include/uapi/linux/ntsync.h, Copyright Elizabeth Figura / Codeweavers,
upstream Linux ntsync driver) plus
common/ntsync/ntsync_compat_android14-6.1.patch (Kconfig/Makefile wiring
for android14-6.1, from WildKernels). Their ntsync action applies this same
pair for android14-6.1; Vela 5.10 carries the matching 0027-ntsync
backport.

The driver is self-contained (misc device, no exported symbol or struct
layout change) and is enabled built-in with CONFIG_NTSYNC=y in the Vela
fragment.
