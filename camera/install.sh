#!/bin/bash
# FaceTime HD camera for the MacBook8,1. Safe to run again. See README.md in this folder.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)

[ -f "$here/driver/dkms.conf" ] && [ -f "$here/firmware/Makefile" ] || {
	echo "driver/ or firmware/ is empty. Run: git submodule update --init" >&2; exit 1; }
command -v dkms >/dev/null || { echo "missing dkms (sudo apt install dkms linux-headers-\$(uname -r))" >&2; exit 1; }

# 1. Firmware and sensor calibration files.
if [ ! -f /usr/lib/firmware/facetimehd/firmware.bin ] || [ ! -f /usr/lib/firmware/facetimehd/1675_01XX.dat ]; then
	"$here/fetch-firmware.sh" "$here/firmware"
	sudo make -C "$here/firmware" install
else
	echo "firmware already in /usr/lib/firmware/facetimehd"
fi

# 2. Driver, through DKMS so it is rebuilt for every new kernel.
ver=$(sed -n 's/^PACKAGE_VERSION=//p' "$here/driver/dkms.conf")
state=$(dkms status "facetimehd/$ver")   # captured first: grep -q on the pipe trips pipefail
if [ -z "$state" ]; then
	sudo rm -rf "/usr/src/facetimehd-$ver"
	sudo mkdir "/usr/src/facetimehd-$ver"
	(cd "$here/driver" && git archive HEAD) | sudo tar -x -C "/usr/src/facetimehd-$ver"
	sudo dkms add -m facetimehd -v "$ver"
fi
grep -q "$(uname -r).*installed" <<<"$state" || sudo dkms install -m facetimehd -v "$ver"
state=$(dkms status "facetimehd/$ver")
grep -q "$(uname -r).*installed" <<<"$state" || {
	echo "facetimehd did not build for $(uname -r); see /var/lib/dkms/facetimehd/$ver/build/make.log" >&2; exit 1; }

# 3. Keep a conflicting in-tree driver away from the camera.
echo 'blacklist bdc_pci' | sudo tee /etc/modprobe.d/facetimehd.conf >/dev/null

sudo modprobe facetimehd
echo "Done. The camera is /dev/video0."
