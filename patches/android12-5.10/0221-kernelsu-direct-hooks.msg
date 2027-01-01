Vela KernelSU direct-hook rework.

- Replace the sys_enter tracepoint/dispatcher routing for execve, execveat and
  setresuid with direct syscall-table hooks that call a saved original pointer.
- execve/execveat stay installed only while a consumer is active: boot (until
  the first zygote exec) and adb_root while the feature is enabled. A consumer
  bitmask drives install/uninstall so the table is restored after boot when
  adb_root is off.
- Remove escape_to_root_for_init() from the init-child ksud path: 0220 logs
  showed init's own exec u:r:ksu:s0 root -- already sets exec_sid=ksu and
  uid=0 for post-fs-data, services and boot-completed.
- adb_root uses the same direct exec hooks: enabled when the feature is on,
  removed when off; wrapper dispatches only init children when post-boot.
- setresuid wrapper calls saved orig_setresuid, then ksu_handle_setresuid() only
  for ksu_task_marked(current); ksu_mark_running_process() is called explicitly.
- preinit runner receives the saved original exec handler instead of looking up
  ksu_syscall_table[nr] (avoids recursion with direct hooks).
