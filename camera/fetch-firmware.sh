#!/bin/bash
# Download and extract the FaceTime HD camera firmware (5.60.0) and sensor calibration
# files from Apple's macOS 10.12.6 update. Works in camera/firmware (the
# facetimehd-firmware checkout) unless another directory is given.
#
# Usage: fetch-firmware.sh [firmware-checkout-dir]
#
# The upstream Makefile does the same job, but on this machine its step for
# AppleCameraAssistant twice produced a wrong file (554,537 bytes, bad hash). So that
# one file is cut out by hand here, using the offsets from the upstream Makefile, and
# its hash is checked before use.
set -euo pipefail
dir=${1:-$(cd "$(dirname "$0")" && pwd)/firmware}
cd "$dir"

url=https://updates.cdn-apple.com/2019/cert/041-90765-20191011-837e856d-b522-4865-b64c-641048ed77c4/macOSUpdCombo10.12.6.dmg
asst_range=430282546-439105037
asst_skip=7477241
asst_size=515632
asst_sha=af6a9de00472657e925f546753c818f9e33636030892b14ca96a1b4817ea58c7

for tool in curl xzcat make sha256sum; do
	command -v "$tool" >/dev/null || { echo "missing '$tool'" >&2; exit 1; }
done

# The driver binary (source of firmware.bin): the upstream Makefile handles this fine.
[ -f AppleCameraInterface ] || make AppleCameraInterface

# The camera assistant (source of the *_01XX.dat sensor set files).
if ! echo "$asst_sha  AppleCameraAssistant" | sha256sum -c --quiet 2>/dev/null; then
	echo "Downloading the camera assistant..."
	curl -s -L -r "$asst_range" "$url" | xzcat -q > AppleCameraAssistant.chunk
	# head first, then tail: the other order kills tail with a broken pipe under pipefail
	head -c $((asst_skip + asst_size)) AppleCameraAssistant.chunk | tail -c "$asst_size" > AppleCameraAssistant
	rm -f AppleCameraAssistant.chunk
	echo "$asst_sha  AppleCameraAssistant" | sha256sum -c --quiet
fi

./extract-firmware.sh -x AppleCameraInterface -s AppleCameraAssistant
ls -l firmware.bin 1675_01XX.dat
echo "Firmware is ready in $dir. Install it with: sudo make -C '$dir' install"
