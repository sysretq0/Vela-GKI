arm64: keep __stack_chk_guard exported and initialized with Clang 24

With Clang 24 and CONFIG_STACKPROTECTOR_PER_TASK, the per-task canary path
does not initialize the global __stack_chk_guard, and the symbol was only
compiled/exported when CONFIG_STACKPROTECTOR_PER_TASK was disabled. Vendor
modules built against the stock GKI symbol list still reference
__stack_chk_guard, so keep it compiled/exported whenever
CONFIG_STACKPROTECTOR is enabled and initialize it unconditionally from the
boot canary in boot_init_stack_canary(). This preserves the stock GKI export
and gives modules a valid canary; no struct layout or KMI-listed symbol is
removed or changed.
