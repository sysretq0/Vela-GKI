lib: zstd: upgrade to upstream v1.5.7 (split layout) (6.1 backport)

Backport of mainline zstd v1.5.7 import (65d1f5507ed2, v6.15) plus the
follow-up fixes carried by the 5.10 Vela patch 0064:
  0a8ea235837c ae8d67b2117f 1974990cca43 7416cdc9b9c1 637a642f5ca5
  780f6a9afe8b 038505c41f0a 77618db34645 2479b5238986

Replaces 6.1's zstd 1.4.10 split-layout sources with v1.5.7
(common/, compress/, decompress/, module wrappers, decompress_sources.h)
and updates the kernel zstd API header and decompress_unzstd. Keeps
<asm/unaligned.h> for 6.1. No GKI KMI-listed symbol is modified; zstd
exports are built-in/trimmed as before.
