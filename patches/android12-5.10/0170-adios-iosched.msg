block: add ADIOS (Adaptive Deadline I/O Scheduler) 4.0.0-rc1

Port the ADIOS blk-mq I/O scheduler by Masahito Suzuki (firelzrd) to
android12-5.10 5.10.276.

Source: firelzrd/adios (ADIOS 4.0.0-rc1, version-conditional single
block/adios.c) via Bouteillepleine/kernel_patches
experimental/adios_ioscheduler_5.10.patch, rebased onto the pinned ACK
base: the block/Makefile hunk now sits after the backported
mq-deadline split, and the block/elevator.c default-scheduler hook keeps
the Android BLK_MQ_F_NO_SCHED_BY_DEFAULT check inside the non-ADIOS
branch.

The scheduler learns each device's completion latency, gives every
request a predicted-cost deadline, bounds in-flight work by a latency
window, and accounts reads/writes per flow and cgroup. The Kconfig symbol
MQ_IOSCHED_ADIOS defaults to n; features.fragment sets it to y so it is
built in, but it is NOT the default scheduler:
CONFIG_MQ_IOSCHED_DEFAULT_ADIOS stays off, so devices keep the
firmware/stock choice until root writes "adios" to
/sys/block/<dev>/queue/scheduler; a reboot reverts.

Touches only block/Kconfig.iosched, block/Makefile, block/elevator.c and
the new block/adios.c: no exported header or struct layout change, so
the KMI CRCs are untouched.
