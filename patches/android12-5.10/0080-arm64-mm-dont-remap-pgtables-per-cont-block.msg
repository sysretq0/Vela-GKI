Backport of mainline 6496bcf69297 ("arm64: mm: Don't remap pgtables
per-cont(pte|pmd) block", v6.10, Ryan Roberts) to android12-5.10
(5.10.276), from CloudFox-Kernel android12-5.10-cloudfox (5659df8eab).

Instead of fixmap-mapping and unmapping each pte/pmd table once per
cont(pte|pmd) block (16 entries), map the table once and populate all
entries before unmapping. Removes 31 TLBIs per pte/pmd table during
linear map creation. Applies cleanly to 5.10.276.

KMI: arch/arm64/mm/mmu.c internal code only; no exported symbols or
ABI-visible types change.
