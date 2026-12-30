mm: make the default vm.max_map_count configurable

Add CONFIG_MAX_MAP_COUNT_DEFAULT (int, default 65530, the stock
DEFAULT_MAX_MAP_COUNT = USHRT_MAX - 5) and use it for
DEFAULT_MAX_MAP_COUNT in include/linux/mm.h.

No exported symbol or struct layout changes: sysctl_max_map_count keeps
its type and offset, only its initial value can be raised at build time.
A fragment sets it to 1048576 for Wine/Proton/Winlator workloads that
create more than the stock 65530 VMAs. Raising the default above 65535
also means ELF coredumps rely on extended section numbering; some
userspace tools can be surprised by that (noted in the Kconfig help).

6.1 port of the android12-5.10 mm patch; context rebased for 6.1.196.
