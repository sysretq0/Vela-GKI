cgroup/cpuset: cache CGRP_ROOT_CPUSET_V2_MODE in cpuset_v2_mode

Backport the remaining container-relevant fix from 5.10 patch 0190
(CVE-2026-98972, upstream e06b678e3b4e): cache the root cpuset v2 mode
flag in a static bool so is_in_v2_mode() no longer races with cgroup root
flag changes.

The other 0190 fixes (overlayfs cross-sb copy_file_range read-access
check and nf_log_syslog/nfnetlink_log pernet pre_exit) are already present
in this tree; only the cpuset change is missing. No exported symbol or
ABI-visible layout changes.
