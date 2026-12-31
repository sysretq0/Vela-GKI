lib: zstd: upgrade to upstream v1.5.7 (split layout) (6.12 backport)

Backport of mainline zstd v1.5.7 import (65d1f5507ed2, v6.15) plus the
follow-up fixes carried by the 5.10 Vela patch 0064:
  0a8ea235837c ae8d67b2117f 1974990cca43 7416cdc9b9c1 637a642f5ca5
  780f6a9afe8b 038505c41f0a 77618db34645 2479b5238986

Replaces 6.12's zstd 1.5.2 split-layout sources with v1.5.7 and updates
the kernel zstd API header/decompress_unzstd. 6.12 uses
<linux/unaligned.h> instead of 5.10's <asm/unaligned.h> in
lib/zstd/common/mem.h. No GKI KMI-listed symbol is modified.

GENKSYMS-USE: v1.5.7 zstd_compress_module.c adds
#include "compress/zstd_compress_internal.h" and new helper functions that
use its struct types.  That header defines struct ZSTD_CCtx_s, making the
zstd_cctx typedef complete to genksyms and changing the CRCs of five
existing GKI-exported symbols (zstd_init_cctx, zstd_create_cctx_advanced,
zstd_free_cctx, zstd_compress_cctx, zstd_compress_using_cdict).  Hide that
include and the new ext_seq_prod helpers from __GENKSYMS__ so zstd_cctx
remains an opaque pointer for existing symbols and their stock CRCs are
kept; the real build still compiles and exports the new helpers.
