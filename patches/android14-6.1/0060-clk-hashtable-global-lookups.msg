clk: use hashtable for global clk lookups (6.1 backport)

Backport of mainline 4bf2d2744e64 ("clk: Use hashtable for global clk
lookups", v6.17, Chen-Yu Tsai) to android14-6.1, from the 5.10 Vela patch
0100-clk-hashtable-global-lookups.

Replaces the recursive tree walk in clk_core_lookup() with a 512-bucket
hashtable keyed by full_name_hash(name). Speeds up clk registration
(name conflict check is O(n) worst case today) and boot on clock-heavy
SoCs; upstream measured ~110 ms saved on a ~700-clock system.

6.1 port: the 5.10 patch applies cleanly to the pinned 6.1 clk.c with
identical context (clk_core_lookup, __clk_core_init, clk_register error
path, clk_unregister). android16-6.12 already has this upstream.

KMI: struct clk_core is private to drivers/clk/clk.c, so adding
hashtable_node changes no ABI-visible type or layout; only internal/static
code changes. No exported symbol is added, removed, or modified.
