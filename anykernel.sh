### AnyKernel3 Ramdisk Mod Script
## based on osm0sis / WildKernels gki-2.0 template

properties() { '
kernel.string=Vela GKI 5.10.276 + BPF/BTF (clang 24)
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

# GKI check: only 5.10 kernels allowed
kernel_version=$(cat /proc/version | awk -F '-' '{print $1}' | awk '{print $3}')
case $kernel_version in
    5.10*) gki_supported=true ;;
    *) gki_supported=false ;;
esac
ui_print " " "  -> GKI 5.10 kernel: $gki_supported"
$gki_supported || abort "  -> Non-GKI/5.10 device, abort."

# boot install
split_boot

if [ -f "$SPLITIMG/ramdisk.cpio" ]; then
    unpack_ramdisk
    write_boot
else
    flash_boot
fi

ui_print " " "Vela GKI 5.10.276 + BPF/BTF kernel installed."
