block: add ADIOS (Adaptive Deadline I/O Scheduler) 4.0.0-rc1 to 6.1

Import the android14-6.1 ADIOS patch from WildKernels/kernel_patches
(common/adios/adios_ioscheduler_6.1.patch), Copyright (C) 2025-2026
Masahito Suzuki (firelzrd/adios), version 4.0.0-rc1. Vela 5.10 carries the
matching 0170-adios-iosched patch.

Self-contained in block/adios.c plus the Kconfig/Makefile/elevator
wiring; built in but not the default MQ scheduler
(CONFIG_MQ_IOSCHED_ADIOS=y, CONFIG_MQ_IOSCHED_DEFAULT_ADIOS not set), so
devices opt in via /sys/block/<dev>/queue/scheduler. No exported layout
change.
