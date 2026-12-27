Backport of the NT synchronization primitive driver for Android common
kernel 5.10 (5.10.276), taken from WildKernels/kernel_patches
(common/ntsync: ntsync_compat_android12-5.10.patch and ntsync_base.patch).

The compat hunk only adds lockdep assertion helpers used by the driver
and updates include/linux/lockdep.h; CONFIG_LOCKDEP is off in GKI.
The driver adds no exported symbols, so the GKI KMI symbol list is
unchanged. Enabled built-in via features.fragment (CONFIG_NTSYNC=y).
