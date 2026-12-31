misc: enable NTSync on 6.12

6.12 already contains drivers/misc/ntsync.c and include/uapi/linux/ntsync.h,
but Kconfig marks NTSYNC as depending on BROKEN. Import WildKernels
common/ntsync/ntsync_compat_android16-6.12.patch to drop the BROKEN
dependency and default the tristate to m; Vela enables CONFIG_NTSYNC=y in
the features fragment for a built-in /dev/ntsync.
