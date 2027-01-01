# Vela-GKI @TAG@

KernelSU is now included in the kernel side for 5.10, 6.1 and 6.12. It works
with the normal upstream KernelSU manager and ksud, so modules and WebUI
behave the same. The kernel side comes from the Vela KernelSU fork and is
pulled from a pinned commit during the build.

su compatibility (sucompat) can be switched on and off at runtime from the
KernelSU manager. It is on by default, so things that expect /system/bin/su
keep working. When you turn it off and adb_root isn't using the hook either,
the kernel removes its program-launch hooks after boot. That means it stops
checking app launches altogether, so there is no extra work there anymore.
Turning sucompat back on brings the hooks back right away, no reboot needed.

This release also includes the NetHunter work that went into 2.6.0. USB
serial adapters (CH341, FTDI, PL2303), Airspy and HackRF SDR, Bluetooth over
USB and CAN bus are built in on 5.10. On 6.1 and 6.12 the stock GKI module
split is kept, so only SDR and NETLINK_DIAG are built in, while Bluetooth,
CAN and USB serial stay as stock modules. External Wi-Fi drivers are still
not included. Thanks to nullptr_t over at Dragonw1nd-Kernels for the work
this was adapted from.
