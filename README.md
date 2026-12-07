# Linux on the 12" MacBook (MacBook8,1, Early 2015)

Everything needed to get the built-in hardware working on Ubuntu, with notes on why each
piece is needed. Written for one machine: a MacBook8,1 (Core M-5Y71), set up on Ubuntu 25.10
and then upgraded to **Ubuntu 26.04.1 LTS, kernel 7.0.0-44**, where the status below was
last checked (2026-12-05).

## Status

| Hardware | Works out of the box? | What this repo adds | State |
|---|---|---|---|
| Keyboard, touchpad | Not confirmed either way | two modules in the initramfs: [`keyboard/`](keyboard/) | working |
| Wi-Fi (BCM4350) | Yes | one stability option: [`wifi/`](wifi/) | working |
| Bluetooth (BCM4350C0, UART) | No | ACPI override + one blacklist line: [`bluetooth/`](bluetooth/) | working |
| Speakers (CS4208) | No | third-party DKMS driver: [`speaker/`](speaker/) | driver loads, output device present |
| Camera (FaceTime HD) | No | third-party DKMS driver + Apple firmware: [`camera/`](camera/) | working |
| Suspend / resume | No: keyboard, touchpad and Bluetooth dead after wake | a sleep hook: [`suspend/`](suspend/) | working, tested once |

Not tested yet on any kernel: the camera after a suspend, long or repeated suspends, and
pairing an actual Bluetooth device. After the move to kernel 7.0 the speakers were checked only as far
as "driver loaded and output device present", not by ear.

## Setting up a fresh install

```
sudo apt install git dkms build-essential linux-headers-$(uname -r) acpica-tools cpio curl xz-utils wget
git clone https://github.com/arelyx/macbook8.1-linux ~/src/macbook8.1-linux
cd ~/src/macbook8.1-linux

keyboard/install.sh      # may need an external USB keyboard to get this far
bluetooth/install.sh
camera/install.sh
speaker/install.sh
suspend/install.sh
sudo install -m644 wifi/brcmfmac-macbook.conf /etc/modprobe.d/
sudo reboot
```

Each script can be run again without harm. Each folder's README says what the script
changes, how to check it worked, and how to undo it.

How far the scripts have been tested: the keyboard, Bluetooth and camera scripts were run on
the already-configured machine, where they correctly found nothing to do. The suspend hook
was tested with a real suspend. The pieces with
real logic were tested separately (rebuilding the ACPI override from a pristine table, and
fetching the camera firmware from scratch; both reproduced what is installed). **None of
them has been run end to end on a fresh install.** `speaker/install.sh` only calls the
upstream installer, which is what was used here originally.

## After a kernel or release upgrade

Both DKMS drivers rebuild on their own, but they are out-of-tree and a new kernel can break
them. Before rebooting into a new kernel:

```
dkms status                                              # both drivers "installed" for the new kernel
lsinitramfs /boot/initrd.img-<new> | grep -E 'applespi|spi-pxa2xx-pci'
sudo grep -c acpi_override.cpio /boot/grub/grub.cfg      # not 0
```

The 25.10 to 26.04 upgrade (kernel 6.17 to 7.0) needed no changes to anything here.

## Layout

```
keyboard/    install.sh, README
wifi/        brcmfmac-macbook.conf, README
bluetooth/   install.sh, modprobe file, acpi/build-override.sh, README (includes how the fix was found)
camera/      install.sh, fetch-firmware.sh, README; driver/ and firmware/ are copies of upstream projects
speaker/     install.sh, README; driver/ is a copy of an upstream project
suspend/     install.sh, the sleep hook, README
```

## Other people's work, and licences

Three folders are copies of other projects, at the commits that work on this machine. They
are included so the setup does not depend on those repositories staying online. Each has
an `UPSTREAM.md` naming its source and commit.

| Folder | Source | Licence |
|---|---|---|
| `camera/driver/` | https://github.com/patjak/facetimehd | GPL-2.0 (`LICENSE` in the folder) |
| `camera/firmware/` | https://github.com/patjak/facetimehd-firmware | GPL-2.0 (`LICENSE` in the folder) |
| `speaker/driver/` | https://github.com/omnidecker/macbook8.1-speaker-driver | no licence file upstream; its kernel-derived sources are marked GPL-2.0-or-later. See `speaker/driver/UPSTREAM.md` |

The speaker driver is the hard part of this whole setup and is entirely that author's work.
Everything outside those three folders was written for this repo.

Apple's files are deliberately not in this repo: the camera firmware is downloaded from
Apple by `camera/fetch-firmware.sh`, and the ACPI table is read from the machine by
`bluetooth/acpi/build-override.sh`.
