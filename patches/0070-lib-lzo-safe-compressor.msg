Backport of the mainline LZO compression-overrun fix and its follow-up
to android12-5.10 (5.10.276):
  cc47f07234f7  crypto: lzo - Fix compression buffer overrun (CVE-2025-38068)
  15ee9666c195  lib/lzo: check output space before writing the RLE header

Adds bounded lzo1x_1_compress_safe / lzorle1x_1_compress_safe built from
the same compressor body (compiled a second time with LZO_SAFE bounds
checks) and routes crypto/lzo and crypto/lzo-rle to them. Filesystem
callers keep using the unchecked fast path, as their destinations are
sized with lzo1x_worst_compress().

CloudFox-Kernel's bff722049a stops at cc47f07234f7; this version adds the
October 2026 upstream follow-up 15ee9666c195 (two-byte RLE version header
must be bounds-checked before writing), which CloudFox's branch predates.

5.10 port: LZO_SAFE(name) macros and asm/unaligned.h context match the
5.10 lzo1x_compress.c (CloudFox port) and the follow-up is applied to
the shared lzogeneric1x_1_compress() header write.

KMI: exported lzo1x_1_compress / lzorle1x_1_compress prototypes and
behaviour are unchanged (they are in the GKI symbol lists with unchanged
CRCs). The new *_safe exports are not in any GKI symbol list and are
trimmed by GKI's TRIM_NONLISTED_KMI=1; crypto/lzo is not enabled in
gki_defconfig, and in-tree callers would be built-in anyway.

The new lib/lzo/lzo1x_compress_safe.c translation unit is created by this
patch (kept together with the lib/lzo/Makefile change that builds it).
