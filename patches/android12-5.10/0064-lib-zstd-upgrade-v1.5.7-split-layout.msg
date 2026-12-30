Backport of mainline zstd v1.5.7 split-layout import to android12-5.10
(5.10.276).

Replaces the 5.10 single-file lib/zstd (based on 1.4.x) with the upstream
v1.5.7 split-layout sources (common/, compress/, decompress/) and the
module wrapper layer, matching mainline's "zstd: Import upstream v1.5.7"
(65d1f5507ed2, imported from upstream tag v1.5.7-kernel) plus the
follow-up fixes:
  0a8ea235837c  lib: zstd: Add cast to silence clang -Wbitwise-instead-of-logical
  ae8d67b2117f  lib: zstd: Fix unused variable warning
  1974990cca43  lib: zstd: Don't inline functions in zstd_opt.c
  7416cdc9b9c1  lib: zstd: Don't add -O3 to cflags
  637a642f5ca5  zstd: Fixing mixed module-builtin objects (adds ZSTD_COMMON)
  780f6a9afe8b  lib: zstd: Fix -Wstringop-overflow warning
  038505c41f0a  lib: zstd: Backport fix for in-place decompression
  77618db34645  zstd: Fix array-index-out-of-bounds UBSAN warning
and 2479b5238986 ("lib: zstd: Add decompress_sources.h for
decompress_unzstd") for the preboot decompressor.

Provenance: derived from CloudFox-Kernel's android12-5.10-cloudfox
series (9965301697 + the commits above) and verified byte-identical to
mainline linux/master lib/zstd, include/linux/zstd*.h and
lib/decompress_unzstd.c except for:
- lib/zstd/common/mem.h includes <asm/unaligned.h> (5.10 has no
  <linux/unaligned.h>);
- three whitespace-only cleanups (two trailing spaces and a trailing
  blank line at EOF) in headers/hist.c so the patch applies cleanly with
  --whitespace=error-all.
The upstream source is dual BSD-3-Clause / GPL-2.0; the frame format and
xxh64 checksums are unchanged, so existing zstd streams remain readable.

KMI: no old ZSTD_* or new zstd_* symbol is in the android12-5.10 GKI
symbol lists. GKI builds with TRIM_NONLISTED_KMI=1, so the new zstd_*
exports are trimmed from ksymtab; all in-tree zstd users (crypto/zstd,
f2fs, pstore; squashfs/incfs/btrfs if enabled) are built-in or rebuilt
against the new API. No listed symbol or CRC changes.
