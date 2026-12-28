Backport of mainline cf30f6a5f0c6 ("lib: zstd: Add kernel-specific API",
v6.11) to android12-5.10 (5.10.276), via CloudFox-Kernel's
android12-5.10-cloudfox series (2a100f9b44).

Converts the kernel zstd wrapper API to the upstream-aligned zstd_* /
zstd_parameters / zstd_cstream types and ports all in-tree callers
(crypto/zstd, btrfs, f2fs, incfs, pstore, squashfs, lib/decompress_unzstd)
from the old exported ZSTD_* symbols.

5.10 port adjustments:
- fs/f2fs/compress.c hunks rebased onto 5.10.276 context
  (f2fs_kvmalloc(dic->sbi, ...) and dic->sbi->sb->s_id).
- The upstream conversion used F2FS_ZSTD_DEFAULT_CLEVEL instead of the
  inode's configured level in zstd_init_compress_ctx(); fixed separately
  by patch 0062 (mainline 4ff23a6547b8).

No exported symbol in the GKI KMI symbol list is touched: none of the
old ZSTD_* symbols appear in android/abi_gki_aarch64*.
