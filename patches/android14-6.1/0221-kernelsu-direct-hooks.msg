Vela KernelSU direct-hook rework.

- Remove escape_to_root_for_init() from the init-child ksud path: 0220 logs
  showed init's own exec u:r:ksu:s0 root -- already sets exec_sid=ksu and
  uid=0 for post-fs-data, services and boot-completed.
- Replace the sys_enter tracepoint/dispatcher routing for execve, execveat and
  setresuid with direct syscall-table hooks that call a saved original pointer.
- Keep boot exec hooks only for init/zygote/pid1 boot work; drop them after the
  first zygote unless adb_root is enabled.
- Keep adb_root via the same direct exec hooks: installed only when the feature
  is enabled, removed when disabled; wrapper dispatches only init children when
  post-boot.
- setresuid wrapper calls saved orig_setresuid, then ksu_handle_setresuid() only
  for ksu_task_marked(current); ksu_mark_running_process() is called explicitly.
- preinit runner receives the saved original exec handler instead of looking up
  ksu_syscall_table[nr] (avoids recursion with direct hooks).
- Diagnostic logging from 0217/0218/0220 is still present for this build.
