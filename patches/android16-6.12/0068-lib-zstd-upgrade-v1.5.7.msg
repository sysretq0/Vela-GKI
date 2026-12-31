lib: zstd: upgrade to upstream v1.5.7 (split layout) (6.12 backport)

Backport of mainline zstd v1.5.7 import (65d1f5507ed2, v6.15) plus the
follow-up fixes carried by the 5.10 Vela patch 0064:
  0a8ea235837c ae8d67b2117f 1974990cca43 7416cdc9b9c1 637a642f5ca5
  780f6a9afe8b 038505c41f0a 77618db34645 2479b5238986

Replaces 6.12's zstd 1.5.2 split-layout sources with v1.5.7 and updates
the kernel zstd API header/decompress_unzstd. 6.12 uses
<linux/unaligned.h> instead of 5.10's <asm/unaligned.h> in
lib/zstd/common/mem.h. Existing GKI zstd exports keep their CRCs.

The v1.5.7 zstd_compress_module.c additions that require
compress/zstd_compress_internal.h (the two *_with_ext_seq_prod()
wrappers and their helpers) are omitted from the 6.12 port.  That header
defines struct ZSTD_CCtx_s, making the zstd_cctx typedef complete in
DWARF and changing the gendwarfksyms CRCs of five stock GKI exports
(zstd_init_cctx, zstd_create_cctx_advanced, zstd_free_cctx,
zstd_compress_cctx, zstd_compress_using_cdict).  A __GENKSYMS__ guard
does not help because 6.12 KMI uses gendwarfksyms, not genksyms; omitting
the internal header and those unused wrappers keeps zstd_cctx opaque and
preserves all five CRCs.  The other new v1.5.7 wrappers
(zstd_cctx_set_param, sequence-producer API) remain.
