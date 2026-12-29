Backport of post-5.10.276 filesystem fixes from
lifeats666ln/kernel_common-5.10 (android12-5.10), preserving upstream
commit provenance.

Commits included:
  91acbcd6138e BACKPORT: eventpoll: wake the next waiter when a woken waiter is killed
  199577a99e2d BACKPORT: fscrypt: Initialize ->ci_master_key before publication
  2a8773403cb4 super: keep the read-only state if a reconfiguration doesn't change it
  bd2d18ca0d90 fs: reset the flag mask in vfs_clean_context()
  af5748d24c26 proc: don't walk through a non-directory when resolving a name
  2251ccb04e65 proc: don't let NOMMU map procfs files
  6a17db35fa6d proc/vmcore: don't let vmcore_cleanup() run twice at once
  fae24f3108d4 proc: don't pin a symlink's entry while readlink() copies it out
  6fcf4e35da80 fuse: skip dcache instantiation for readdirplus names with embedded NUL
  9d432097e884 fs: ignore RLIMIT_FSIZE above LLONG_MAX in generic_write_check_limits()
  2cad9618ae28 fuse: limit name size in listxattr
  870a15dbb360 virtiofs: fix potential unmount or device removal hang due to stuck FORGETs
  54805240e919 namei: don't count symlinks twice when a lookup restarts
  4984a0a9fcba ovl: reject file handles with len below the header size
  c53492392efb fuse: drop the mountpoint check from FUSE_NOTIFY_DELETE
  b62e168e9635 namei: don't reveal overmounted entries in refwalk
  9e1664c77d93 ovl: use the pinned upper dir in ovl_fix_origin()
  589344c8eb29 fuse: fix possible UAF in fuse_direntplus_link()
  d5decf70341e fs: add file_write guard
  a66b269feb83 proc: don't end /proc before the pids
  750d09ca7679 BACKPORT: super: don't put the remount context under s_umount
  050f35fedfd8 BACKPORT: proc: copy namespace link after dropping exec_update_lock
