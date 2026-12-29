binder: use bitmap for faster descriptor lookup

Backport upstream commit 15d9da3f818c ("binder: use bitmap for faster
descriptor lookup") by Carlos Llamas, taking the 5.10 GKI adaptation
from Steambot12/Templar (via OneFeiFan's 5.10 series 0044).

Allocating a new binder_ref used to walk refs_by_desc linearly on every
insert to find the smallest free descriptor. Replace that with the
dynamically sized dbitmap helper (drivers/android/dbitmap.h) and
find_next_zero_bit(), keeping descriptor numbering identical (0 stays
reserved for the context manager). Bitmap allocation failure leaves
nbits=0 and falls back to the original linear scan.

KMI: upstream adds dmap directly to struct binder_proc, which is part
of the frozen 5.10 GKI ABI (and traced by android_vh_binder_* vendor
hooks). Here dmap lives in the existing binder_proc_ext wrapper used
for cred/delivered_freeze, so binder_proc layout and all exported CRCs
are unchanged.

Upstream Templar notes report a full build, KMI gate (0 missing
symbols, 0 CRC diffs, 670 vendor modules) and boot on 5.10.276-class
trees. Vela check: applies cleanly to the pinned 5.10.276 driver files;
build/KMI/device perf still to be confirmed by CI and device test.
