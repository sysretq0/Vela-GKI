gendwarfksyms: fix cached list item state for reentrant type expansion

process_type() can encounter a DIE that is currently being expanded
(cache state DIE_INCOMPLETE), notably the shared subroutine type used by
both struct bus_type.match and struct mdio_device.bus_match in Clang 24
DWARF. The reentrant pass creates a second cache for the same DIE.
Cached formal_parameter/member DIEs are replayed without entering
__process_list_type(), so process_list_comma() is skipped and
state->first_list_item stays true; the next parameter/member then also
drops its comma, corrupting the cached type string and symbol CRC
(net_ns_type_operations and other device/bus_type users).

When replaying a cached list-item DIE (formal_parameter, member,
variant, variant_part, enumerator), clear first_list_item so the next
sibling still emits its separator.

This fixes the Clang 24 CRC mismatches on net_ns_type_operations while
keeping the gendwarfksyms type expansion algorithm deterministic.
