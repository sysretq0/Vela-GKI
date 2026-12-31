lib: xz: add ARM64 branch-call filter (BCJ_ARM64) (6.1 backport)

Backport of mainline 4b62813f5e7d ("xz: Add ARM64 BCJ filter", v6.2,
Lasse Collin) to android14-6.1, from the 5.10 Vela patch
0075-lib-xz-bcj-arm64. android16-6.12 already has this upstream.

Adds the XZ ARM64 branch-call (BL/ADRP) filter decoder for the in-kernel
xz decompressor via CONFIG_XZ_DEC_ARM64 (default y). The 5.10 patch was
rebased over the newer 6.1 xz_private.h BCJ condition block; only
lib/xz changes.

KMI: no exported symbols; CONFIG_XZ_DEC=y is already enabled. The new
Kconfig option defaults y when XZ_DEC is enabled.
