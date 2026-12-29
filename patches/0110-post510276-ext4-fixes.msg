Backport of post-5.10.276 filesystem fixes from
lifeats666ln/kernel_common-5.10 (android12-5.10), preserving upstream
commit provenance.

Commits included:
  bd81f8b902ba ext4: fix readdir position truncation on 32-bit kernels
  958113393584 ext4: cap migration extent length at EXT_INIT_MAX_LEN
  5a7b81372272 ext4: don't clobber the migration error in ext4_ext_migrate()
  c59891c9fde9 ext4: fix the logical block counter overflow in indirect migration
  0d7ac64a8a29 ext4: add bounds check for e_value_offs in ext4_read_inline_data
  ad82c63eed77 ext4: don't free the tmp_inode tree after a partial migration swap
  ef0063c76e89 ext4: fix OOB memmove in ext4_xattr_set_entry
  e729c12c94f2 ext4: fix shrinker scan budget accounting in ext4_es_scan()
  b796edcb8c9d jbd2: don't start a fast commit while the journal is marked empty
  6cda6c0dd56d ext4: fix buffer_head leak in ext4_ind_map_blocks() error path
  575e3724f625 ext4: don't read past the UAPI struct in GROUP_ADD
  31bc53bf7ce9 ext4: validate inode block references during fast commit replay
  121ae73d1c98 ext4: do not report inline conversion allocation failures as fs errors
  e016df90a5ac ext4: propagate errors from fast commit create replay
  597aaf073cb5 ext4: free fast commit replay state on failed mounts
  c22190e4e56c ext4: report unwritten extent conversion failures as writeback errors
