Vela KernelSU fork adjustments on top of 0210, keeping the upstream
supercall/UAPI and manager/ksud boot path unchanged.

- Keep the sucompat feature id in the UAPI/feature table for compatibility but
  default it off and reject enabling (-EOPNOTSUPP); stop registering its
  __NR_newfstatat and __NR_faccessat hooks and remove the sucompat branch from
  execve/execveat handling.
- Keep boot-time execve/execveat hooks only for init/zygote + ksud/init.rc
  injection; unregister both at the first zygote exec
  (ksu_stop_ksud_execve_hook) and do not register them in late-load mode.
- Keep the setresuid hook, sys_enter dispatcher, sys_reboot kprobe,
  anon-inode fd/supercall protocol and all uapi/supercall structs unchanged.
  Manager/ksud module/WebUI ABI and stock KMI are unchanged.

Consequences: /system/bin/su redirection (sucompat), adb_root exec env
injection and root-exec sulog capture lose their exec-hook source after boot.
