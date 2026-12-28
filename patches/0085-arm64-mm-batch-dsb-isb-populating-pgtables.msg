Backport of mainline 8199762f2ab1 ("arm64: mm: Batch dsb and isb when
populating pgtables", v6.10, Ryan Roberts) to android12-5.10 (5.10.276),
from CloudFox-Kernel android12-5.10-cloudfox (851a97c5f1f).

Builds on patch 0080: adds set_pte_nosync() and uses it while writing a
whole pte table, deferring the DSB/ISB barrier to the existing
pte_clear_fixmap() at the end of alloc_init_cont_pte(). Applies cleanly
to 5.10.276.

KMI: static inline header helper addition and arch/arm64/mm/mmu.c
internal change only; no exported symbols or ABI-visible types change.
