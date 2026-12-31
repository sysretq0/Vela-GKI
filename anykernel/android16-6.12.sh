### AnyKernel3 Ramdisk Mod Script
## based on osm0sis / WildKernels gki-2.0 template

properties() { '
kernel.string=Vela-GKI 6.12 + BPF/BTF/Rust (clang r639965)
do.devicecheck=0
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
do.check_boot_version=0
device.name1=
device.name2=
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
keycheck.timeout=10
'; }

block=boot
is_slot_device=auto
ramdisk_compression=auto
patch_vbmeta_flag=auto
no_magisk_check=1

. tools/ak3-core.sh

# boot install (split first so we can inspect the TARGET boot image, not the
# recovery/flasher kernel)
split_boot

# Verify the target boot kernel is android16-6.12 KMI generation 7.
# Running recovery/flasher kernel can be unrelated (A/B, custom recovery).
target_ver=""
target_kmi=""
tmp_kernel="$AKHOME/.vela-target-kernel"
for kf in "$SPLITIMG/kernel" "$SPLITIMG/kernel.gz" "$SPLITIMG/kernel.gz-dtb"; do
    [ -f "$kf" ] || continue
    rm -f "$tmp_kernel"
    if command -v magiskboot >/dev/null 2>&1; then
        magiskboot decompress "$kf" "$tmp_kernel" >/dev/null 2>&1 || true
    fi
    if [ ! -s "$tmp_kernel" ]; then
        case "$(od -An -tx1 -N2 "$kf" 2>/dev/null | tr -d ' \n')" in
            1f8b) gzip -dc "$kf" > "$tmp_kernel" 2>/dev/null || true ;;
        esac
    fi
    scan="$tmp_kernel"
    [ -s "$scan" ] || scan="$kf"
    ver=$(grep -aoE '6\.12\.[0-9][0-9A-Za-z._+-]*' "$scan" 2>/dev/null | head -n1)
    if [ -n "$ver" ]; then
        target_ver="$ver"
        target_kmi=$(grep -aoE '6\.12\.[0-9][0-9A-Za-z._+-]*-android16-7' "$scan" 2>/dev/null | head -n1)
        break
    fi
done
rm -f "$tmp_kernel"

if [ -n "$target_ver" ]; then
    case "$target_ver" in
        6.12*) ;;
        *) abort "  -> Target boot kernel $target_ver is not 6.12, abort." ;;
    esac
fi

if [ -n "$target_kmi" ]; then
    ui_print " " "  -> Target boot kernel: $target_kmi (android16-7 OK)"
elif [ -f "$AKHOME/allow-any-6.12" ]; then
    ui_print " " "  -> allow-any-6.12 override present; 6.12 target check only"
    if [ -n "$target_ver" ]; then
        ui_print " " "  -> Target boot kernel: $target_ver"
    else
        ui_print " " "  -> Target boot kernel version not readable"
    fi
else
    if [ -n "$target_ver" ]; then
        abort "  -> Target boot kernel $target_ver is not android16-7 KMI; abort. Create allow-any-6.12 in the zip to force a 6.12-only flash."
    else
        abort "  -> Could not verify target boot kernel is android16-7 KMI; abort. Create allow-any-6.12 in the zip to force."
    fi
fi

if [ -f "$SPLITIMG/ramdisk.cpio" ]; then
    unpack_ramdisk
    write_boot
else
    flash_boot
fi

ui_print " " "Vela-GKI 6.12 + BPF/BTF/Rust kernel installed."
