kabi: pin stock Clang 19 gendwarfksyms type strings per translation unit

The stock Android 6.12 STG ABI was generated with Clang 19 gendwarfksyms,
which omits formal_parameter commas in several shared subroutine types and
produces object-dependent cached expansions. Clang 24's DWARF sharing
differs, so without pinning, 28 ABI symbols get different CRCs:
- net_ns_type_operations in net/core/net-sysfs.c (bus_type/mdio_device)
- gether_* in drivers/usb/gadget/function/u_ether.c
  (address_space_operations, file_operations, usb_gadget_driver,
  usb_gadget_ops)
- rproc_* in drivers/remoteproc/remoteproc_core.c
  (rproc_mem_entry and its named alloc/release typedefs)

Fixing gendwarfksyms globally to emit canonical commas changes 103 STG
CRCs (class_*, gserial_*, mmc_*, etc.) because the reference ABI itself
encodes the legacy comma omissions; so use ANDROID_KABI_TYPE_STRING rules
scoped to each source object instead. Add rproc_mem_entry_alloc_t and
rproc_mem_entry_release_t typedefs so the legacy subroutine type string
also covers rproc_mem_entry_init's prototype.

Also companion 0035 pins union tcp_cc_info to 20 after BBRv3 grows
tcp_bbr_info via ANDROID_KABI_IGNORE. With these, all ABI CRCs in the
affected objects (u_ether 17, remoteproc_core 21, tcp 9, net-sysfs 1)
match the stock Module.symvers under Clang r639965.
