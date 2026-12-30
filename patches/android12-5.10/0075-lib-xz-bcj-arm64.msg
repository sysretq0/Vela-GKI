Backport of mainline 4b62813f5e7d ("xz: Add ARM64 BCJ filter",
v6.2, Lasse Collin) to android12-5.10 (5.10.276).

Adds the XZ ARM64 branch-call (BL/ADRP) filter decoder for the in-kernel
xz decompressor, wired through CONFIG_XZ_DEC_ARM64 (default y). Only
affects xz streams that select the ARM64 BCJ filter; valid streams
decode identically. From CloudFox-Kernel android12-5.10-cloudfox
(a49c10fc7d); applies cleanly to 5.10.276.

KMI: no exported symbols; CONFIG_XZ_DEC=y is already enabled in
gki_defconfig. The new Kconfig option has no dependencies.
