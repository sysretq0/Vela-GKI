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
   new exports; uses GKI's `android_vh_map_util_freq` hook. Tested on device by
   the maintainer; CI KMI gate must stay 7298/7298.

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

Paths in the 5.10 sections above are now under `patches/android12-5.10/` and
`fragments/android12-5.10/`; the version is selected with
`GKI_VERSION=android12-5.10` (default).

## 6.1 (`android14-6.1-lts`, 6.1.196, KMI generation 11)

The 6.1 baseline was validated against the pinned ACK commit
(`f7576cf5aecb`): config fragments and `check-config.sh` pass all 39
assertions, and the CI build passes compilation, config assertions, BTF and the
STG KMI gate. The pre-reflex 5.10 parity backports, Reflex, the NetHunter
built-ins and the pinned KernelSU kernel side are now in the tree; no 6.1
device boot has been recorded yet.

### Included baseline

1. **Toolchain** — AOSP Clang `r639965`, NDK `r26` sysroot (API/triple stays
   `aarch64-linux-android31`), achieved by patching
   `common/build.config.constants` (`0001`) and the local `build/kernel`
   workspace references (`workspace/kernel-build/0001-ndk-r26.patch`);
   `bootstrap-gki.sh` generates `prebuilts/clang/host/linux-x86/kleaf/versions.bzl`
   and a Bazel 6-compatible clang `BUILD.bazel`.
2. **SYSVIPC KABI fix** — `0010-sysvipc-single-slot.patch`: `CONFIG_SYSVIPC`
   would otherwise add `struct sysv_sem sysvsem` and `struct sysv_shm sysvshm`
   in the middle of `task_struct`. Replace them with one heap-allocated
   `struct sysvipc_state` pointed to by task_struct reserve slot 6
   (`ANDROID_KABI_USE`), with a static state for `init_task` and kfree in
   `free_task()`. This is the 6.1 port of the android12-5.10
   `0150-sysvipc-single-slot.patch`, so slots 4, 5, 7 and 8 remain free.
   `CONFIG_IPC_NS=y` depends on it.
3. **Configurable `vm.max_map_count`** — `0020-max-map-count-default.patch`,
   6.1 context port of the 5.10 patch; fragment sets 1048576.
4. **Fragments** — `fragments/android14-6.1/{droidspaces,net,nethunter,features}.fragment`:
   Droidspaces config (`SYSVIPC`, `IPC_NS`, `PID_NS`, `USER_NS`, `DEVTMPFS`,
   `MACVLAN`, `TMPFS_XATTR`, `TMPFS_POSIX_ACL`, netfilter/ipset helpers),
   BBRv3 + CAKE + WireGuard, BTF/BPF tracing, `BPF_UNPRIV_DEFAULT_OFF`,
   `NTSYNC`, `MQ_IOSCHED_ADIOS`, and explicit 5.10-parity config for stock
   defaults (`LRU_GEN`/`LRU_GEN_ENABLED`, `POSIX_MQUEUE`/`_SYSCTL`, `FUSE_FS`,
   `BPF_SYSCALL`; `FUSE_BPF` off). `OVERLAY_FS`/`BINFMT_MISC` are stock 6.1
   defaults enabled in the fragment.
5. **Imported 6.1 feature backports** — from WildKernels/kernel_patches with
   provenance in the `.msg` files:
   - `0030-bbrv3-backport-6.1.patch` (BBRv3 + PLB, fatalcoder524; manual
     `__GENKSYMS__` guards keep tcp_sock/tcp_skb_cb/rate_sample/enum layouts
     stock for genksyms, documented with a `GENKSYMS-USE:` rationale; 6.1 has
     no gendwarfksyms, so the guards are effective; no KABI reserve slot)
   - `0040-ntsync-backport-6.1.patch` (ntsync base by Elizabeth Figura +
     android14-6.1 Kconfig/Makefile wiring, built in via `CONFIG_NTSYNC=y`)
   - `0050-adios-iosched-6.1.patch` (ADIOS 4.0.0-rc1 by Masahito Suzuki,
     opt-in per device; `MQ_IOSCHED_DEFAULT_ADIOS` stays off)
   - `0060-clk-hashtable-global-lookups.patch` (clk global lookup hashtable;
     applies cleanly to 6.1)
   - `0062-lib-xz-bcj-arm64.patch` (XZ ARM64 BCJ decoder; rebased over 6.1
     `xz_private.h`)
   - `0064-arm64-mm-pgtables.patch` (arm64 page-table fixmap batching +
     deferred DSB/ISB; combined 5.10 0080/0085 port)
   - `0066-cpuset-v2-mode-cache.patch` (cpuset v2-mode cache; the remaining
     `0190` fix, other 0190 parts are already present)
   - `0068-lib-zstd-upgrade-v1.5.7.patch` (zstd 1.5.7 split-layout upgrade)
   - `0070-cpufreq-reflex-6.1.patch` (Reflex CPUFreq governor 0.4.0, opt-in;
     ported from upstream Linux 6.12.74 source with 6.1 scheduler/EM
     adaptations)
6. **KernelSU / NetHunter** — the kernel side is imported from the Vela fork
   (`sysretq0/KernelSU`, pinned via `KERNELSU_REV` in
   `versions/android14-6.1.conf`) by `bootstrap-gki.sh`; manager/ksud
   userspace is not bundled. NetHunter built-ins are SDR
   (`USB_AIRSPY`/`USB_HACKRF`) and `NETLINK_DIAG` only; BT/CAN/USB_SERIAL
   stay stock `=m` `system_dlkm` modules and external Wi-Fi drivers are not
   included.

The Kleaf `kernel_aarch64_config` validates all 39 config assertions; current
series CI passes and device validation is pending.

### Verified kABI inventory (6.1.196)

Only the structs touched by the baseline were audited:

| Struct | Total | Allocated | Free |
|---|---|---|---|
| `task_struct` | 8 slots | **1** (`saved_state`), **2** (`dmabuf_info`), **3** (`user_dumpable`), **6** (`0010` SYSVIPC pointer) | **4, 5, 7, 8** |
| `user_struct` | 2 slots | none in stock 6.1 | **1, 2** |

`mm_struct`, `file`, `inode`, `super_block`, `address_space`,
`vm_area_struct`, `sched_entity`, `sched_rt_entity`, `rq`, `root_domain`,
`task_group` still need an explicit header audit before any 6.1 backport that
uses their reserve slots (stock 6.1 headers show `mm_struct` has 4 reserves
and `file`/`inode` 2 each, but the stock allocation state must be checked on
the pinned revision). Same rules as 5.10 apply: one patch/one slot update,
prefer `ANDROID_KABI_USE()`/`_ANDROID_KABI_REPLACE()`, document
`GENKSYMS-USE:` in the `.msg`, and pass `check-kmi.py` against
`android/abi_gki_aarch64.stg`.

### Remaining 6.1 ports

- BORE 7.0.0 (needs an EEVDF adaptation; the 5.10 patch is CFS-specific).
- Container security fixes 0190: overlayfs and nf_log parts are already in
  the 6.1 tree; the cpuset v2-mode fix is ported as `0066`.

Already present in stock 6.1 (no port needed): futex_waitv, MGLRU, POSIX MQ,
binder dbitmap, FUSE-BPF code (left off), Android 17 QPR2 BPF helpers/bind
flags (6.1 is >=5.15), LZO safe compressor, CMA-skip reclaim, and the
`vm.max_map_count`/SYSVIPC ports.

### 6.1 constraints

- Android 14+ devices put GKI modules in `system_dlkm`; the AnyKernel3 zip
  ships `boot` only. Do not change the set of `=m` GKI modules in the 6.1
  fragment unless `system_dlkm` is also shipped, and keep `CONFIG_MODULE_SIG`
  stock (`gki_defconfig` enables it).
- `build.config`/Kleaf require `--config=stamp` plus `--repo_manifest` to emit
  `-android14-11`; `scripts/build-gki.sh` supplies both.
- 6.1 release strings use Kleaf's documented `common/workspace_status.json`
  `SCMVERSION` override: `scripts/build-gki.sh` writes the 5.10-style shallow
  clone workaround `-<padded git rev-list count>-g<hash>[-dirty]`, plus
  `-Vela-GKI` when `VELA_GKI_RELEASE=1` (tagged CI builds); `stamp.bzl` still
  prepends `-android14-11`. Manual/local builds omit only the branding.
- Host `rsync` is a Kleaf hermetic-tools host dependency (GitHub runners and
  the CI apt step provide it; local setups need it installed).

## 6.12 (`android16-6.12-lts`, 6.12.123, KMI generation 7)

The 6.12 baseline is built with the `main-kernel-2025` Kleaf bzlmod workspace,
NDK r27 sysroot, Rust 1.82.0.p2 and stock Clang `r536225` (Clang 19.0.1).
Clang 19 is the compiler that produced the official 6.12 STG ABI; Clang 24
changes `gendwarfksyms` DWARF sharing and fixing the script changes 103 STG
CRCs, so 6.12 intentionally stays on stock Clang 19. `LTO=none` is required
because 6.12's `RUST` Kconfig depends on `!LTO` when `DEBUG_INFO_BTF=y`.

### Included baseline and parity backports

1. **Toolchain / Rust** — Kleaf bzlmod, Rust 1.82.0.p2, bindgen 0.72.1
   (`main-kernel-2026`), `CONFIG_RUST=y`, `CONFIG_RUST_INLINE_HELPERS=y`,
   `CONFIG_ANDROID_BINDER_IPC_RUST=m`; `rust_binder.ko` builds, and
   `CONFIG_IPC_NS=y` exports `init_ipc_ns`/`put_ipc_ns` for it (`0060`).
2. **Vela parity patches** — single-slot SYSVIPC KABI (`0010`),
   `CONFIG_MAX_MAP_COUNT_DEFAULT=1048576` (`0020`), BBRv3 + PLB (`0030`,
   with `union tcp_cc_info` size pinned by `0035`), NTSync (`0040`), ADIOS
   (`0050`), Droidspaces/config fragments. The KernelSU kernel side is
   imported from the Vela fork (`sysretq0/KernelSU`, pin in
   `versions/android16-6.12.conf`) and NetHunter adds SDR + `NETLINK_DIAG`
   built-ins only; BT/CAN/USB_SERIAL stay stock `=m` modules.
3. **Pre-reflex backports and Reflex** — `0066-cpuset-v2-mode-cache.patch`,
   `0068-lib-zstd-upgrade-v1.5.7.patch` and `0070-cpufreq-reflex-6.12.patch`
   (Reflex governor 0.4.0, opt-in; ported from upstream Linux 6.12.74 source,
   retaining adjust_perf and RCU Energy Model table tracking). XZ ARM64 BCJ,
   arm64 pgtables, clk hashtable, LZO safe compressor, CMA-skip reclaim,
   binder dbitmap, `futex_waitv`, MGLRU and the overlayfs/nf_log container
   fixes are already upstream in 6.12.
4. **CI status** — compile, config assertions, BTF and STG KMI pass with
   stock Clang 19; any on-device validation is pending.

Remaining 6.12 gaps: BORE 7.0.0 (needs an EEVDF port). Reflex CPUFreq is
included as `0070-cpufreq-reflex-6.12.patch`.
