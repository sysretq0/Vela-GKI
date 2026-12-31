net: tcp: backport BBRv3 + PLB to android16-6.12

Imported from WildKernels/kernel_patches
common/bbrv3/0001-net-tcp-backport-BBRv3-to-android16-6.12.patch
(fatalcoder524, commit 65e1aa340a73). Rebased one tcp_input.c hunk for
6.12.123's second tcp_process_tlp_ack() call site and kept the Android
KABI-compatible tcp_sock placement.
