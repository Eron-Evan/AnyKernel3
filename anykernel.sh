### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
# global properties
properties() { '
kernel.string=EronXCore OSS Kernel
do.devicecheck=0
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=
device.name2=
device.name3=
device.name4=
device.name5=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties


### AnyKernel install
## boot shell variables
# detect the active slot ourselves (anykernel.sh runs in its own ash, so
# ui_print is not available here; this device keeps androidboot.* in /proc/bootconfig)
ak_say() { echo "ui_print $1
      ui_print" >> /proc/self/fd/$OUTFD; }
slot=$(getprop ro.boot.slot_suffix 2>/dev/null)
[ "$slot" ] || slot=$(grep -o 'androidboot.slot_suffix=[^ ]*' /proc/cmdline | cut -d= -f2)
[ "$slot" ] || slot=$(grep -o 'androidboot.slot_suffix = "[^"]*"' /proc/bootconfig 2>/dev/null | cut -d'"' -f2)
if [ ! "$slot" ]; then
  s=$(getprop ro.boot.slot 2>/dev/null)
  [ "$s" ] || s=$(grep -o 'androidboot.slot=[^ ]*' /proc/cmdline | cut -d= -f2)
  [ "$s" ] && slot=_$s
fi
if [ ! "$slot" ]; then
  case $(bootctl get-current-slot 2>/dev/null) in
    0) slot=_a;;
    1) slot=_b;;
  esac
fi
if [ ! "$slot" ]; then
  ak_say "Could not detect the active slot. Aborting..."
  exit 1
fi
block=/dev/block/by-name/boot$slot
is_slot_device=0
ramdisk_compression=auto
patch_vbmeta_flag=auto
no_magisk_check=1

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh

kernel_version=$(cat /proc/version | awk -F '-' '{print $1}' | awk '{print $3}')

ui_print "Flashing EronXCore OSS Kernel..."
ui_print "Active slot: $slot"

# boot install
if [ -L "/dev/block/bootdevice/by-name/init_boot_a" -o -L "/dev/block/by-name/init_boot_a" ]; then
    split_boot # for devices with init_boot ramdisk
    flash_boot # for devices with init_boot ramdisk
else
    dump_boot # use split_boot to skip ramdisk unpack, e.g. for devices with init_boot ramdisk
    write_boot # use flash_boot to skip ramdisk repack, e.g. for devices with init_boot ramdisk
fi
## end boot install
