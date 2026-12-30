# Backport roadmap

Target: `android12-5.10-lts`, 5.10.276, KMI generation 9. Everything here
assumes prebuilt vendor modules must keep loading against the stock GKI KMI.

## Adopted additions (zero-kABI / low-risk)

1. **`vm.max_map_count` default bump to 1048576** — for Wine/Proton/Winlator.
   Landed as patch `0160-max-map-count-default.patch` (adds
   `CONFIG_MAX_MAP_COUNT_DEFAULT`, default 65530, used by
   `DEFAULT_MAX_MAP_COUNT` in `include/linux/mm.h`) with
   `CONFIG_MAX_MAP_COUNT_DEFAULT=1048576` in `features.fragment`.
   *Real use:* Wine/Proton games and Winlator hit the 65530 VMA limit;
   gaming distros ship 1M.
2. **ADIOS 4.0.0-rc1 I/O scheduler** — `patches/0170-adios-iosched.patch`
   (rebased from the firelzrd/adios 5.10 port) + `CONFIG_MQ_IOSCHED_ADIOS=y`.
   Built in but not the default scheduler (`MQ_IOSCHED_DEFAULT_ADIOS` off);
   opt-in per device via `/sys/block/<dev>/queue/scheduler`. Self-contained
   in `block/adios.c`, no exported layout changes. Test against
   `mq-deadline`/`bfq` before making it default.
3. **Binder descriptor bitmap** — `patches/0180-binder-dbitmap.patch`
   (upstream `15d9da3f818c`, 5.10 adaptation via Steambot12/Templar and
   OneFeiFan). O(n) refs_by_desc scan replaced by a dbitmap stored in
   `binder_proc_ext`, keeping `binder_proc` KMI layout unchanged. No config
   change. Needs build/KMI gate and IPC benchmark on device.
4. **Container security fixes** — `patches/0190-container-security-fixes.patch`
   (OneFeiFan 5.10 series): overlayfs cross-sb copy permission check
   (CVE-2026-68448), cpuset v2-mode race (CVE-2026-98972), nfnetlink_log /
   nf_log_* pre_exit teardown race (CVE-2026-93288). The dcache
   CVE-2026-98984 and rtmutex CVE-2026-43499 fixes are already in 5.10.276.
   No KABI impact.
5. **Reflex CPUFreq governor 0.4.0** — `patches/0200-cpufreq-reflex.patch`
   (5.10 port of firelzrd/reflex v0.4.0). Built in via
   `CONFIG_CPU_FREQ_GOV_REFLEX=y`, not the default governor; the S666LN device
   tree writes `reflex` to policy0/policy6. Pure additions, no KABI slots or
   new exports; uses GKI's `android_vh_map_util_freq` hook. Needs CI KMI gate
   (7298/7298), then device toggle/suspend/resume/thermal validation.

### Deferred / conditional

- `epoll_pwait2` (syscall 441) — no known userspace consumer in the Android
  or Wine/Proton stack; do not port unless something actually returns
  `ENOSYS`.
- `futex_wake` / `futex_requeue` (syscalls 454/455) — add only if
  Wine/Proton/glibc workloads hit `ENOSYS` alongside `futex_waitv`.
- `process_mrelease` (syscall 448) — may be probed by newer AOSP `lmkd`;
  retain only if a benchmark shows a measurable win over Android
  LMKD/memcg reclaim.
- `cgroup.kill`, `mount_setattr`, `statmount`/`listmount`, `MADV_COLLAPSE` —
  deferred unless a container runtime failure requires them; all have
  fallbacks in systemd/Droidspaces on 5.10.

### Excluded

- **nftables (`CONFIG_NF_TABLES`)** — enabling it adds `struct netns_nftables nft`
  to `struct net` (`include/net/net_namespace.h`, guarded by
  `CONFIG_NF_TABLES || CONFIG_NF_TABLES_MODULE`), which changes the CRC of 760
  exported symbols. Proven by comparing the 11e380d CI artifact
  (`vmlinux.symvers`) against `android/abi_gki_aarch64.xml`: 760 CRC mismatches
  vs 7298/7298 in the v2.1.0 artifact, and stock vendor modules fail to load
  (`resmon_sys: disagrees about version of symbol ...`). Cannot be enabled
  without a KMI/layout hack; keep using the existing xtables/UFW config.
- **`CGROUP_PIDS`** — `CONFIG_CGROUP_PIDS` adds `SUBSYS(pids)` in
  `include/linux/cgroup_subsys.h`, changing `CGROUP_SUBSYS_COUNT` and therefore
  the fixed `subsys[]` / `e_cset_node[]` arrays in `struct cgroup` and
  `struct css_set`. Those structs have no kABI reserves, so no padding trick
  covers it. `--pids-limit` stays unavailable.
- **`CFS_BANDWIDTH`** — adds fields to `cfs_rq` (~56 B; only a 16 B vendor data
  array) and `task_group`/`cfs_bandwidth` (~100 B; only 4 × 64-bit kABI
  reserves). Technically possible with out-of-line state pointed to from the
  reserve slots, but it needs a high-churn rewrite of bandwidth field accesses
  across `kernel/sched/fair.c`; not worth the regression risk for `--cpus`.

## Android kABI reserve inventory (5.10.276, KMI gen 9)

Upstream 5.10 is EOL, so the remaining `ANDROID_KABI_RESERVE` slots are treated
as an explicit allocation budget for out-of-tree backports.

| Struct | Total | Allocated | Free | Notes |
|---|---|---|---|---|
| `task_struct` | 8 slots | **1, 2** (stock: `pf_io_worker`, `user_dumpable`), **6** (`0150` SYSVIPC pointer) | **3, 4, 5, 7, 8** | Prime budget for per-task pointers; use `ANDROID_KABI_USE()`. |
| `sched_entity` | 4 slots | **1** (BORE, `0130`) | **2, 3, 4** | Scheduler backports only. |
| `sched_rt_entity` | 4 slots | none | **1, 2, 3, 4** | RT scheduling backports. |
| `mm_struct` | 1 slot | **1** (MGLRU, `0028`) | **none** | Exhausted; attach new mm state to an existing pointer or `task_struct`. |
| `user_struct` | 2 slots | **1** (`0145` POSIX_MQUEUE) | **2** | One 64-bit slot left. |
| `inode` | 2 slots | none | **1, 2** | Filesystem/VFS backports. |
| `file` | 2 slots | none | **1, 2** | fd/VFS backports. |
| `super_block` | 4 slots | none | **1, 2, 3, 4** | Mount/fs backports. |
| `address_space` | 4 slots | none | **1, 2, 3, 4** | Page-cache/MM backports. |
| `vm_area_struct` | 4 slots | none | **1, 2, 3, 4** | VMA/mmap backports. |
| `task_group` | 4 slots | none | **1–4** | Only 32 B; not enough inline for `cfs_bandwidth`. |
| `rq` | 4 slots | none | **1–4** | Scheduler backports. |
| `root_domain` | 4 slots | none | **1–4** | Scheduler backports. |
| `cfs_rq` | 16 B vendor data | none | **16 B** | Not enough inline for `CFS_BANDWIDTH` fields. |
| `cgroup` / `css_set` | fixed subsys arrays | — | **none** | `CGROUP_SUBSYS_COUNT` is ABI-locked; no new controllers. |

Slot counts above come from the pinned ACK headers
(`include/linux/sched.h`, `include/linux/sched/user.h`,
`kernel/sched/sched.h`, `include/linux/fs.h`, `include/linux/mm_types.h`).

## Rules for claiming free kABI slots

- **Prefer the macros; manual guards are exceptional and must be justified.**
  `ANDROID_KABI_USE(n, type field)` and `_ANDROID_KABI_REPLACE()` already
  collapse to the original reserved `u64` under `__GENKSYMS__`
  (`include/linux/android_kabi.h`); do not open-code a replacement field.
  A manual `#ifndef __GENKSYMS__` / `#ifdef __GENKSYMS__` guard is allowed
  only when it keeps the ABI contract of existing exported symbols/types
  intact (for example hiding an additive enum member, or keeping pre-change
  offsets for genksyms while the real layout is unchanged or stays internal).
  Every such patch must carry a `GENKSYMS-USE:` rationale in its `.msg`
  (checked by `scripts/check-patch-hygiene.py`), and must not be used to make
  a real layout/type break pass the CRC gate. For ABI-visible state changes
  use an out-of-line pointer/reserve slot (as `0028`, `0130`, `0145`, `0150`
  do) or run an explicit struct-offset/pahole audit.
- **One patch, one slot entry.** Every commit that claims a slot must update
  the *Allocated* / *Free* columns in this file in the same commit, and must
  keep the layout size identical so `pahole`/offset checks stay clean.
- **Keep `#else` reserve intact.** When a feature is config-gated, keep
  `ANDROID_KABI_RESERVE(n)` in the `#else` branch (see `0028`, `0145`, `0150`).
