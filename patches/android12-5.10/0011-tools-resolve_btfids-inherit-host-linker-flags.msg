tools: bpf: resolve_btfids: inherit host cflags and ldflags

Inherit KBUILD_HOSTCFLAGS/KBUILD_HOSTLDFLAGS into resolve_btfids and its
libbpf/libsubcmd sub-builds, and add -std=gnu11, so the host tool uses the
same sysroot/linker/toolchain flags as the rest of the kernel build with
Clang 24 instead of distro defaults. Host tools only; no kernel code or KMI
impact.
