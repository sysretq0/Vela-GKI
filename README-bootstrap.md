# Vela GKI 5.10 — fast bootstrap (no repo sync, own clang)

`bootstrap-gki.sh` replaces `repo sync` for an ACK GKI tree with the 8 depth-1
repos `build/build.sh` actually reads, and reuses `scripts/setup-google-clang.sh`
(`CLANG_VERSION=r639965`, `PRUNE_FOR_KERNEL=1`) instead of downloading the
manifest's `prebuilts-master/clang` (~1.4 GB).

## Why this is enough
The android12-5.10 kernel manifest pulls: `common`, `build`, `configs`,
`common-modules/virtual-device`, `hikey-modules`, `prebuilts-master/clang`,
`prebuilts/gcc .../4.8`, `prebuilts/build-tools`, `prebuilts/kernel-build-tools`,
`tools/mkbootimg`. The build only needs `common`, `build`, `configs` (small),
the build-tools/gas/gcc-sysroot prebuilts, `mkbootimg`, and a clang. Skip
`virtual-device` + `hikey-modules` + manifest's clang.

## What is overridden
`gki-local.config` is sourced after `build.config.common`, so it replaces
`CLANG_PREBUILT_BIN` (manifest pins clang-r416183b / Clang 12 on 5.10) with
clang-r639965 (Clang 24) and adds host `dd` for BTF generation.

## Caveats with Clang 24 on 5.10
- 5.10 Kbuild predates Clang 24; expect possible flag/warning fixes. Keep
  `LTO=thin` for CI memory; full LTO is a release-machine build.
- **Verified KMI break with clang 24 (fixed):** clang 24 accepts
  `-mstack-protector-guard=sysreg`, so Kconfig turns on
  `CONFIG_STACKPROTECTOR_PER_TASK=y` (clang-r416183b rejects the flag, so stock
  GKI has it off). `arch/arm64/kernel/process.c` then compiles out
  `__stack_chk_guard`, and the strict GKI symbol-list check fails with
  `Symbols missing from ksymtab: __stack_chk_guard`. Fix carried in
  `patches/0001-arm64-process-export-stack_chk_guard-with-clang24.patch`
  (define/export the symbol whenever `CONFIG_STACKPROTECTOR`, even with
  per-task guard). Keep it until the clang pin changes or a Kconfig override
  exists.
- The pruned clang has no host x86_64 runtime; bootstrap restores
  `lib/clang/<ver>/lib/x86_64-unknown-linux-gnu` (compiler-rt builtins) and
  copies gcc's `crtbeginS.o`/`crtendS.o` there, otherwise host tools
  (`fixdep`) fail to link with `--rtlib=compiler-rt`.
- BTF: 5.10 prebuilt pahole is 1.19 and drops types under new DWARF; build
  pahole >=1.26 (WildKernels uses 1.31) before enabling `CONFIG_DEBUG_INFO_BTF`.
- Run an ABI gate (`Module.symvers` CRCs vs stock) and keep `KMI_SYMBOL_LIST`
  defaults; clang should not change CRCs but verify.
- FUSE-BPF backport is separate (`fuse-bpf-5.10` 22-file patch) — not applied
  by this bootstrap.

## Build
```bash
./bootstrap-gki.sh
export PATH="$PWD/shim:$PATH"
BUILD_CONFIG_FRAGMENTS=gki-local.config \
BUILD_CONFIG=common/build.config.gki.aarch64 \
LTO=thin SKIP_VENDOR_BOOT=1 SKIP_EXT_MODULES=1 \
build/build.sh -j"$(nproc)"
```
Output: `out/android12-5.10/dist/`.

CI: `.github/workflows/gki.yml` caches the pruned clang dir + ccache.
