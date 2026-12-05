#!/bin/bash
# Internal Bluetooth for the MacBook8,1. Safe to run again. See README.md in this folder.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cpio_name=acpi_override.cpio

# 1. Keep the LPSS DMA driver from loading, so the Bluetooth UART runs in interrupt mode.
sudo install -m644 "$here/macbook81-bluetooth.conf" /etc/modprobe.d/macbook81-bluetooth.conf
echo "installed /etc/modprobe.d/macbook81-bluetooth.conf"

# 2. ACPI override that hides the SSD debug port, so the UART goes to the Bluetooth chip.
tmp=$(mktemp)
trap 'rm -f "$tmp" "$tmp.log"' EXIT
"$here/acpi/build-override.sh" -o "$tmp" 2> >(tee "$tmp.log" >&2)
if grep -q 'already patched' "$tmp.log" && [ -e "/boot/$cpio_name" ]; then
	echo "this boot already runs with the override; leaving /boot/$cpio_name alone"
else
	if [ -e "/boot/$cpio_name" ]; then
		sudo cp -p "/boot/$cpio_name" "/boot/$cpio_name.bak-$(date +%F)"
	fi
	sudo install -m644 "$tmp" "/boot/$cpio_name"
	echo "installed /boot/$cpio_name"
fi

# 3. Have GRUB load the override ahead of the normal initrd.
if grep -q '^GRUB_EARLY_INITRD_LINUX_CUSTOM=' /etc/default/grub; then
	grep '^GRUB_EARLY_INITRD_LINUX_CUSTOM=' /etc/default/grub | grep -q "$cpio_name" || {
		echo "GRUB_EARLY_INITRD_LINUX_CUSTOM is already set to something else in /etc/default/grub." >&2
		echo "Add $cpio_name to it by hand, then run: sudo update-grub" >&2
		exit 1
	}
else
	echo "GRUB_EARLY_INITRD_LINUX_CUSTOM=\"$cpio_name\"" | sudo tee -a /etc/default/grub >/dev/null
fi
sudo update-grub 2>/dev/null
sudo grep -q "$cpio_name" /boot/grub/grub.cfg || { echo "grub.cfg does not mention $cpio_name; check /etc/default/grub" >&2; exit 1; }

echo
echo "Done. Reboot, then check:"
echo "  journalctl -k -b | grep 'Table Upgrade'    # ACPI: Table Upgrade: override [DSDT-APPLE - MacBook]"
echo "  bluetoothctl show                          # a controller with a real address, Powered: yes"
