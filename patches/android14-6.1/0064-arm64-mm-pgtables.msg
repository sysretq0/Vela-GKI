arm64: mm: batch pgtables population and DSB/ISB barriers (6.1 backport)

Backport of mainline 6496bcf69297 ("arm64: mm: Don't remap pgtables
per-cont(pte|pmd) block", v6.10) and 8199762f2ab1 ("arm64: mm: Batch
dsb and isb when populating pgtables", v6.10) to android14-6.1, from
the 5.10 Vela patches 0080 and 0085. android16-6.12 already has these
upstream.

Fixmap-map each pte/pmd table once instead of once per 16-entry cont
block, removing 31 TLBIs per table during linear map creation; add
set_pte_nosync() and defer the DSB/ISB barrier to the end of
alloc_init_cont_pte(), where pte_clear_fixmap() supplies the required
barriers. Rebased over the 6.1 mmu.c (no use_1G_block helper in this
version); no exported symbols or ABI-visible types are touched.
