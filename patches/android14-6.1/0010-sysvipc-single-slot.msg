include/linux/sched.h: keep task_struct KABI when CONFIG_SYSVIPC=y with one slot

Enabling CONFIG_SYSVIPC adds struct sysv_sem and struct sysv_shm to
task_struct at their normal locations and shifts the layout of every field
after them, which changes the CRC of exported symbols that take
task_struct by value or embed it.

Replace those two inline fields with a single pointer in
ANDROID_KABI_RESERVE(6) (ANDROID_KABI_USE): struct sysvipc_state holds the
sem undo-list pointer and the shm attachment list. State is allocated in
dup_task_struct() and freed in free_task(); init_task uses a static state
initialized in fork_init(). Update ipc/sem.c, ipc/shm.c, kernel/kcmp.c and
shm_init_task() to use it.

Slots 4, 5, 7 and 8 stay untouched reserves. Enables CONFIG_SYSVIPC=y,
CONFIG_SYSVIPC_SYSCTL=y and (with POSIX_MQUEUE) CONFIG_IPC_NS=y, matching
the android12-5.10 single-slot design instead of consuming three slots.

6.1 port of the android12-5.10 0150-sysvipc-single-slot.patch against
6.1.196; context differences are only the 6.1 fork.c layout and the
absence of the 5.10 BORE allocation on the dup_task_struct failure path.
