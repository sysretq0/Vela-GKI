android_kabi: pin bus_type/mdio_device type strings for Clang 24 gendwarfksyms

Clang 24's DWARF DIE ordering exposes a gendwarfksyms cache ordering bug:
the shared int (*)(struct device *, const struct device_driver *)
subroutine type can be cached without its formal_parameter comma. Symbols
referencing struct bus_type (directly via struct device, or indirectly via
struct sock/dst_entry/net_device) then get new CRCs and the STG KMI check
fails for gether_*, rproc_*, tcp_*, net_ns_type_operations and others.

Pin the two affected type strings (s#bus_type and s#mdio_device) to the
stock Clang 19 expansions with ANDROID_KABI_TYPE_STRING. The generated
ABI is identical; this only restores the expected CRCs for Clang 24
builds while keeping the Clang r639965 override.
