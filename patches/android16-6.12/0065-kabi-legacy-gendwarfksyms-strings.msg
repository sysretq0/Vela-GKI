kabi: preserve stock Clang 19 gendwarfksyms strings for ABI-sensitive TUs

The stock Android 6.12 STG ABI was generated with Clang 19 gendwarfksyms,
which omitted the formal_parameter comma in a handful of shared
subroutine types consistently for certain translation units. Clang 24
emits different DWARF sharing, so those symbols otherwise get different
CRCs even though the C ABI is unchanged:

- drivers/usb/gadget/function/u_ether.c (gether_* symbols):
  address_space_operations, file_operations, usb_gadget_driver,
  usb_gadget_ops
- drivers/remoteproc/remoteproc_core.c (rproc_* symbols):
  rproc_mem_entry plus its alloc/release typedefs; use named typedefs in
  struct rproc_mem_entry and rproc_mem_entry_init() so the kABI type
  string rules target the shared subroutine type reliably.

Rules are local to these translation units (ANDROID_KABI_TYPE_STRING in
the source file emits into that object's kabi_rules section), so other
objects keep canonical type strings. CRCs for all 17 u_ether, 21
remoteproc_core, 9 tcp and net_ns_type_operations ABI symbols now match
the stock Module.symvers/stg expectations locally.
