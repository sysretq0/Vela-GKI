Backport of mainline 4ff23a6547b8 ("f2fs: set zstd compress level
correctly", Sheng Yong) to android12-5.10 (5.10.276).

The kernel-specific zstd API conversion (patch 0060) passed
F2FS_ZSTD_DEFAULT_CLEVEL instead of the per-inode level variable to
zstd_get_params(), silently ignoring the configured compression level.
This restores the configured level.
