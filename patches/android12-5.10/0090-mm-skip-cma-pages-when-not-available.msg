Backport of mainline 5da226dbfce3 ("mm: skip CMA pages when they are
not available", Zhaoyang Huang) to android12-5.10 (5.10.276).

Avoids unproductive reclaim of MIGRATE_CMA pageblocks when the current
allocation context (non-kswapd, gfp migratetype != MIGRATE_MOVABLE)
cannot use them; reduces premature OOM on CMA-heavy devices.

5.10/Vela adaptation: the MGLRU backport (patch 0028) already carries
the skip_cma() helper and uses it in MGLRU's page_inc_gen() path (from
the android13-5.10 MGLRU code). This patch adds only the missing
classic-LRU call site in isolate_lru_pages(), matching the Android
5.10 backport c7aad267a895. No duplicate helper definition.

KMI: mm/vmscan.c internal only; no exported symbols or ABI-visible
types change.
