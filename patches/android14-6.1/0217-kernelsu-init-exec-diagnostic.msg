Temporary KernelSU diagnostic for the Vela fork.

Keep execve/execveat hooks registered after the first zygote instead of
removing them in ksu_stop_ksud_execve_hook, and log every init-child exec of
/data/adb/ksud with ksu_log_task_security(): pid, comm, uid, euid, SID and
SELinux context.

This checks whether Android init's own `exec u:r:ksu:s0 root -- ...` already
sets uid 0 and the ksu context before the hook runs for post-fs-data, services
and boot-completed. If so, the 0215 unregister at first zygote can be restored;
if not, the init-child handling needs to stay through boot-completed.

The supercall/UAPI and KMI are unchanged; the exec hook overhead is
temporarily retained while the diagnostic is collected.
