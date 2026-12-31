build.config.constants: use AOSP Clang r639965 for 6.12

The 6.12 ACK baseline pins Clang r536225. Use Vela's latest AOSP Clang
release r639965 instead, matching the 5.10 and 6.1 builds. Kleaf reads
CLANG_VERSION from common/build.config.constants via kernel_toolchain_info,
so this file is the single source of truth for the compiler version.

Rust's prebuilt rustc uses LLVM 19 while Clang 24 uses LLVM 24; with LTO
disabled this only disables CONFIG_RUST_INLINE_HELPERS (which depends on
RUSTC_CLANG_LLVM_COMPATIBLE), not Rust support itself.

Clang 24 cannot satisfy RUSTC_CLANG_LLVM_COMPATIBLE (rustc uses LLVM 19),
so drop CONFIG_RUST_INLINE_HELPERS from gki_defconfig to keep Kleaf's
savedefconfig check passing. Rust itself stays enabled.
