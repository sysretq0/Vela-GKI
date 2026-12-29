Backport of post-5.10.276 filesystem fixes from
lifeats666ln/kernel_common-5.10 (android12-5.10), preserving upstream
commit provenance.

Commits included:
  81925dde136b BACKPORT: f2fs: read i_size once in f2fs_vm_page_mkwrite
  6f523ed7b80a BACKPORT: f2fs: compress: fix to guarantee persisting compressed blocks by CP
  c030820f09b8 BACKPORT: f2fs: fix submit accounting for IPU writeback
  a9ea3c705dba f2fs: check every cur_*_segno[] entry on readonly images
