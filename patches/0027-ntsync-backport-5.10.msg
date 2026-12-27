Backport of the NT synchronization primitive driver for Android common
kernel 5.10 (5.10.276), taken from WildKernels/kernel_patches
(common/ntsync: ntsync_compat_android12-5.10.patch and ntsync_base.patch).

The compat hunk only adds lockdep assertion helpers used by the driver
and updates include/linux/lockdep.h; CONFIG_LOCKDEP is off in GKI.
The driver adds no exported symbols, so the GKI KMI symbol list is
unchanged. Enabled built-in via features.fragment (CONFIG_NTSYNC=y).

Adjustments over the WildKernels 6.14 snapshot:
- include the two upstream follow-up fixes (reject owner == 0 in
  setup_wait(), convert non-realtime wait timeouts with
  timens_ktime_to_host()).
- NTSYNC is bool (built-in); the Android permission fixup uses the
  non-exported __vfs_setxattr_noperm() so a module build cannot link.
- the /dev/ntsync permission fixup now runs under inode_lock(), retries
  up to 10 times if the node does not exist yet, and logs a warning
  instead of silently doing nothing.
