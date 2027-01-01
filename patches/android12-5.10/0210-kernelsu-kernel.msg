Import the KernelSU kernel side from upstream tiann/KernelSU commit
0225fe2780312e9a8187eb289356c78da5551d86 (2026-12-31, GPL-2.0).

Upstream `kernel/` is placed under `drivers/kernelsu/`; the top-level `uapi/`
directory is materialized at `drivers/kernelsu/include/uapi/` (upstream keeps
it as a symlink to ../../uapi) and `drivers/Kconfig`/`drivers/Makefile` wire in
the driver. Upstream's latest kernel code uses an `__arm64_sys_reboot` kprobe
to install an anon-inode fd and the new supercall protocol for manager
communication. It adds no exported symbols and does not change KMI-visible
structures.

`CONFIG_KSU=y` builds the driver in. The manager app and ksud userspace are not
imported in this initial Vela-GKI change; the kernel side is built and checked
by the existing CI KMI gates.
