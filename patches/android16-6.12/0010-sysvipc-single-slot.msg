include/linux/sched.h: keep task_struct KABI when CONFIG_SYSVIPC=y with one slot

Port Vela's 6.1 single-slot SYSVIPC design to 6.12. Instead of embedding
struct sysv_sem and sysv_shm directly in task_struct (which changes the
layout when CONFIG_SYSVIPC=y), allocate a small struct sysvipc_state
containing undo_list and shm_clist and store its pointer in the unused
task_struct KABI reserve slot 6 (slot 4,5,7,8 remain free).

Allocate/free the state in dup_task_struct()/free_task(), give init_task
a static state in fork_init(), and update ipc/sem.c, ipc/shm.c and
kernel/kcmp.c to use the pointer. The exported KMI layout and symbols stay
unchanged.
