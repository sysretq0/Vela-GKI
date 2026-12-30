kernel/build: point the prebuilt NDK paths at r30

The android14-6.1 manifest checks out NDK r23, while bootstrap-gki.sh
provisions the latest stable NDK (r30) under prebuilts/ndk-r30. Update the
two workspace references Kleaf and _setup_env.sh use for the NDK sysroot.
NDK_TRIPLE stays aarch64-linux-android31, which exists in the r30 sysroot.
