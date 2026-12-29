POSIX message queues for Vela-GKI with a single KABI reserve slot.

struct user_struct previously carried mq_bytes under
#ifdef CONFIG_POSIX_MQUEUE, so enabling the option directly would insert a
field and change the exported user_struct layout. Move mq_bytes into the
existing ANDROID_KABI_RESERVE(1) slot with ANDROID_KABI_USE() (slot 2 stays
free). ipc/mqueue.c keeps using u->mq_bytes unchanged.

No new exported symbols; enable CONFIG_POSIX_MQUEUE=y (and IPC_NS for
namespaces).
