Android 17 QPR2 (26Q4) NetBpfLoad enforces a 5.15 minimum kernel
("Android 26Q3 requires kernel 5.15.", return code 7, bpfloader-failed
reboot) and bpfloader reads uname to pick per-kernel-version BPF
programs. 5.10 kernels are no longer supported by the platform from
17 QPR1 on even though the required BPF helpers are backported by the
preceding patches (0040-0050).

Report "5.15.148-vela" (>= the 5.15.136 floor NetBpfLoad's REQUIRE()
checks) from newuname() only to the root BPF loader processes
(netbpfload, bpfloader, uprobestatsbpfload). The check is gated on
euid 0 so unprivileged processes cannot opt in by renaming their comm.
The kernel's real utsname is untouched, so module vermagic, vendor
HALs and user processes still see 5.10.276.  With 5.15 reported,
bpfloader skips the 6.1/6.12-only programs (lock contention,
wakeupsources, wattson, kernelstats) and loads the 5.15 netd variants
handled by patches 0040-0050.

This mirrors the kernel-side approach used by community kernels
(Ki-kernel, xbill9 msm-4.9) instead of requiring ROM-side
ro.bpf.kver_override / ro.bpf.allow_legacy_kernel forks.
