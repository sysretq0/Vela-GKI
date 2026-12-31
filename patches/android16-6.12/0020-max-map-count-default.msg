mm: make the default vm.max_map_count configurable

Add CONFIG_MAX_MAP_COUNT_DEFAULT (range 65530..1073741824, default
65530) and use it for DEFAULT_MAX_MAP_COUNT so Wine/Proton/Winlator can
raise the default without a sysctl init script. Ported unchanged from the
6.1 Vela patch.
