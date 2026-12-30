toolchain: use AOSP Clang r639965 for 6.1

Build android14-6.1 with the same current AOSP Clang release as the 5.10
tree (r639965 from the main-kernel prebuilt branch) instead of the older
r487747c pinned in build.config.constants. bootstrap-gki.sh registers that
version in prebuilts/clang/host/linux-x86/kleaf/versions.bzl so Kleaf can
resolve it. The NDK sysroot is bumped separately to r30 and NDK_TRIPLE is
left at the tree's android31 so the UAPI header test keeps the stock ABI.

No kernel source change and no KMI impact.
