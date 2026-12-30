tools: libbpf: drop build-time feature detection probes

The 5.10 host-tools build with the pinned AOSP Clang 24 toolchain and sysroot
fails the legacy tools/build/feature probes even though the required host
libelf/zlib/bpf dependencies are present. Remove the optional feature-probe
machinery from tools/lib/bpf/Makefile so libbpf and libbpf-includes build with
the kernel host flags. Host tools only; no kernel code or KMI impact.
