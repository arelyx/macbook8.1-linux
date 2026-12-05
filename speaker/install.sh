#!/bin/bash
# Built-in speakers for the MacBook8,1. This only runs the upstream installer from
# driver/ (a copy of github.com/omnidecker/macbook8.1-speaker-driver). See README.md here.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
[ -f "$here/driver/install.sh" ] || { echo "driver/ is missing from this checkout" >&2; exit 1; }
cd "$here/driver"
sudo bash install.sh
echo "Reboot to use the speakers."
