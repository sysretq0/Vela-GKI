Backport of the ext4 migration cleanup follow-ups from
lifeats666ln/kernel_common-5.10 (android12-5.10), preserving upstream
commit provenance. These pair with ad82c63eed77 already included in 0110
and complete the partial-migration / extent-tree ownership cleanup.

Commits included:
  addb3bfa91fd ext4: drop tmp inode ownership before migration cleanup
  f75ec3e9ce98 ext4: fix failed migrate freeing extent tree blocks
