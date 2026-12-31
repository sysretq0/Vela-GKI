mm: multi-gen LRU backport for android12-5.10

Backports the Multi-Gen LRU reclaim implementation to Android 12 5.10,
following the Google ACK android13-5.10 MGLRU series (Yu Zhao's v14
backport, Android MGLRU tweaks, and later fixes through 2026) and the
android12-5.10 ABI-restoration commits from lifeats666ln/kernel_common-5.10.

The struct-layout fixups keep prebuilt vendor modules working:
- append new MGLRU members at the end of existing structs;
- keep the per-lruvec state at the tail of mem_cgroup_per_node and
  pglist_data, leaving struct lruvec and struct mem_cgroup layouts intact;
- allocate per-mm state separately and store the pointer in the
  mm_struct ANDROID_KABI_RESERVE(1) slot;
- hide new members/includes from genksyms so existing symbol CRCs stay
  unchanged.

Device-tree/config changes from the source branch are dropped in favour
of features.fragment (CONFIG_LRU_GEN=y, CONFIG_LRU_GEN_ENABLED=y).

Follow-up fixes included:
- android13-5.10: inc_min_seq() race, per-zone reclaim, skip ineligible CMA pages.
- mainline: no stack pointers for PUD/PMD walks, avoid nr_scanned underflow
  in evict_pages().
Newer mainline MGLRU fixes that depend on post-v14 folio/LRU-refs/memcg
reparenting refactors are not included; see docs/MGLRU.md.

GENKSYMS-USE: hides appended MGLRU members/includes from genksyms so
existing exported symbol CRCs stay unchanged; state is appended to internal
containers or held out-of-line (mm->lru_gen via ANDROID_KABI_USE slot 1).
Audit: docs/MGLRU.md records the 2026-12-31 BTF-vs-stock ABI XML
struct-offset audit (CI run 52984820640, commit e95e172). All existing
member offsets and task_struct/mm_struct sizes are unchanged; growth is
only appended state in internal mem_cgroup_per_node/pglist_data/reclaim_state.
Re-run that audit before extending the guard to ABI-visible types.
