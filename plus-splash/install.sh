#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
theme_dir=/usr/share/plymouth/themes/whisplay-plus
boot_dir=/boot/firmware
[[ -f "$boot_dir/config.txt" ]] || boot_dir=/boot
cmdline="$boot_dir/cmdline.txt"

die() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

[[ "$EUID" == 0 ]] || die "Run with sudo on Raspberry Pi OS."
[[ -f "$cmdline" ]] || die "Raspberry Pi OS boot command line was not found."
modinfo st7701p_pisugar >/dev/null 2>&1 ||
    die "Install the Whisplay Plus display driver for the running kernel first."
command -v plymouth-set-default-theme >/dev/null ||
    die "Install plymouth and plymouth-themes first."
command -v update-initramfs >/dev/null ||
    die "Install initramfs-tools first."

original_boot_args="$(cat "$cmdline")"
[[ -n "$original_boot_args" && "$original_boot_args" != *$'\n'* ]] ||
    die "$cmdline must contain a single nonempty line."

boot_args="$original_boot_args"
for option in quiet splash plymouth.ignore-serial-consoles; do
    if [[ " ${boot_args//$'\t'/ } " != *" $option "* ]]; then
        boot_args+=" $option"
    fi
done

install -d -m 0755 "$theme_dir"
install -m 0644 "$script_dir"/{whisplay-plus.plymouth,whisplay-plus.script,logo.png} "$theme_dir/"
install -m 0755 "$script_dir/initramfs-hook" /etc/initramfs-tools/hooks/whisplay-plus
plymouth-set-default-theme whisplay-plus
update-initramfs -u -k "$(uname -r)"

case "$(uname -r)" in
    *2712*) initramfs=initramfs_2712 ;;
    *) initramfs=initramfs8 ;;
esac
[[ -s "$boot_dir/$initramfs" ]] ||
    die "$boot_dir/$initramfs is missing after updating initramfs."

if [[ "$boot_args" != "$original_boot_args" ]]; then
    cp -n "$cmdline" "$cmdline.whisplay-plus.bak"
    printf '%s\n' "$boot_args" > "$cmdline"
fi
printf 'Whisplay Plus splash installed for %s. Reboot to display it.\n' "$(uname -r)"
