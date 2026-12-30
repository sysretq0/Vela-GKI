Backport of mainline 4bf2d2744e64 ("clk: Use hashtable for global clk
lookups", v6.17, Chen-Yu Tsai) to android12-5.10 (5.10.276), via the
Android cherry-pick 42e0882094cc / CloudFox-Kernel cecd9cf6b2.

Replaces the recursive tree walk in clk_core_lookup() with a 512-bucket
hashtable keyed by full_name_hash(name). Speeds up clk registration
(name conflict check is O(n) worst case today) and boot on clock-heavy
SoCs; upstream measured ~110 ms saved on a ~700-clock system.

KMI: struct clk_core is defined only in drivers/clk/clk.c (headers just
forward-declare it), so adding hashtable_node does not change any
ABI-visible type or layout. Only static/internal code and one static
helper are changed; no exported symbol is added, removed, or modified,
and no CRC changes. Applies cleanly to 5.10.276 with
--whitespace=error-all.

The error path hash_del() is safe when clk_pm_runtime_get() fails before
hash_add(): hash_del() is hlist_del_init(), a no-op on a zeroed node.
