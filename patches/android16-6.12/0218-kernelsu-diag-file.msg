Append every ksu_log_task_security() diagnostic line to
/data/local/tmp/vela_ksu_diag.log (O_WRONLY|O_CREAT|O_APPEND, mode 0644) using
ksu_cred and kernel_write, while still emitting pr_info to dmesg.

This makes the init-child /data/adb/ksud diagnostic readable with adb/shell or
a file manager without root, since sucompat is disabled in this build.
