#!/bin/bash
# Keyboard, touchpad and Bluetooth after suspend on the MacBook8,1. Safe to run again.
# See README.md in this folder.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
sudo install -m755 "$here/macbook81-lpss-sleep" /usr/lib/systemd/system-sleep/macbook81-lpss
echo "installed /usr/lib/systemd/system-sleep/macbook81-lpss (takes effect at the next suspend)"
