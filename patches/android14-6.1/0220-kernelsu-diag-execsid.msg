Log tsec->exec_sid and its SELinux context in ksu_log_task_security().

At the init-child exec hook, tsec->sid is still init because Android init's
setexeccon() stores the target domain in exec_sid; the current SID changes
only during execve. Logging exec_sid shows whether init's own
`exec u:r:ksu:s0 root -- ...` already set the ksu transition before
escape_to_root_for_init() runs.
