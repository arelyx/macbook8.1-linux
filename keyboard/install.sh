#!/bin/bash
# Built-in keyboard and touchpad for the MacBook8,1. Safe to run again. See README.md here.
# Puts the two SPI drivers in the initramfs so the keyboard works from early boot
# (including at a disk-encryption prompt).
set -euo pipefail
f=/etc/initramfs-tools/modules
changed=0
for m in spi_pxa2xx_pci applespi; do
	if ! grep -qx "$m" "$f"; then
		echo "$m" | sudo tee -a "$f" >/dev/null
		changed=1
	fi
done
if [ "$changed" = 1 ]; then
	sudo update-initramfs -u -k all
	echo "Done. Reboot to use it."
else
	echo "Both modules are already listed in $f; nothing to do."
fi
