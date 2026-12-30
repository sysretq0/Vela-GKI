kernel/build: point the prebuilt NDK paths at r26

The android14-6.1 manifest checks out NDK r23; bootstrap provisions NDK r26
under prebuilts/ndk-r26. r26 is the latest NDK whose bionic headers match
6.1 UAPI (r27+ renamed asm-generic/signal.h's struct to __kernel_sigaction
and fails CONFIG_UAPI_HEADER_TEST against 6.1's struct sigaction). Update
the two workspace references Kleaf and _setup_env.sh use. NDK_TRIPLE stays
aarch64-linux-android31, which exists in the r26 sysroot.
