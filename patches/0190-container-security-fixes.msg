fs, net: backport container-relevant security fixes

Backport the container-relevant security fixes from OneFeiFan's 5.10
series (patches/04-security/0013-container-security-fixes.patch):

- overlayfs: verify read access with the source mounter creds on
  cross-sb copy_file_range (CVE-2026-68448, upstream a1e0eb8f55cf)
- cpuset: cache CGRP_ROOT_CPUSET_V2_MODE in cpuset_v2_mode so
  is_in_v2_mode() no longer races with cgroup root flag changes
  (CVE-2026-98972, upstream e06b678e3b4e)
- nfnetlink_log / nf_log_*: move nf_log_unset() and proc removal to
  pernet pre_exit so a net namespace teardown cannot race with logging
  (CVE-2026-93288, upstream 33d1469b0124; 5.10 splits the upstream
  nf_log_syslog pre_exit change across nf_log_ipv4/ipv6/arp/bridge/
  netdev)

The dcache CVE-2026-98984 hunk (upstream 75f4197f1e11) is already
present in the pinned 5.10.276 base and is dropped from this patch;
CVE-2026-43499 (rtmutex) is also already in 5.10.276.

KABI: none -- no exported symbol or struct layout change. Applies
cleanly to the pinned base. Upstream tested on 5.10.272; its note says
the nf_log pre_exit part was added later and not device-verified, so
exercise netns/container teardown and netfilter logging on device.
