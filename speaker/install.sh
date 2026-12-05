#!/bin/bash
# Built-in speakers for the MacBook8,1. This only runs the upstream installer from
# driver/ (github.com/omnidecker/macbook8.1-speaker-driver). See README.md in this folder.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
[ -f "$here/driver/install.sh" ] || { echo "driver/ is empty. Run: git submodule update --init" >&2; exit 1; }
cd "$here/driver"
sudo bash install.sh
echo "Reboot to use the speakers."
