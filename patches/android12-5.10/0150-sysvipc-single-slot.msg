System V IPC for Vela-GKI with one task_struct KABI reserve slot.

Enabling CONFIG_SYSVIPC directly would add struct sysv_sem and struct
sysv_shm to task_struct and shift the exported layout. Replace those two
inline fields with a single pointer in ANDROID_KABI_RESERVE(6)
(ANDROID_KABI_USE): struct sysvipc_state holds the sem undo-list pointer and
the shm attachment list. State is allocated in dup_task_struct() and freed in
free_task(); init_task uses a static state initialized in fork_init().
Update ipc/sem.c, ipc/shm.c, ipc/kcmp.c and shm_init_task() to use it.

Slots 3-5, 7 and 8 stay untouched reserves. Enables CONFIG_SYSVIPC=y and
CONFIG_SYSVIPC_SYSCTL=y; CONFIG_IPC_NS=y is enabled with POSIX_MQUEUE too.
