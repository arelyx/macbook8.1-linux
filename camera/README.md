# FaceTime HD camera

**Status: working** on Ubuntu 26.04.1 (kernel 7.0.0-44). The camera is `/dev/video0`.
Set up on 25.10 (kernel 6.17), where frames were captured and looked right. It has loaded
by itself on every boot since, and the driver rebuilt for kernel 7.0 without changes.
On 7.0 it was checked as far as "driver bound, `/dev/video0` present"; no frame was
captured there. Suspend/resume is untested.

## Hardware

- Broadcom "720p FaceTime HD Camera", PCIe `02:00.0`, ID `14e4:1570`.
- Not a USB webcam, so `uvcvideo` does not apply. Ubuntu ships no driver for it.
- Sensor on this model: `1675` (the driver loads `facetimehd/1675_01XX.dat`).

## What gets installed

`./install.sh` does all of this.

| Piece | Where | Source |
|---|---|---|
| Driver `facetimehd` 0.7.0.1 (DKMS) | `/usr/src/facetimehd-0.7.0.1` | `driver/` = github.com/patjak/facetimehd @ `4159eef` |
| Firmware 5.60.0 | `/usr/lib/firmware/facetimehd/firmware.bin` | extracted with `firmware/` = github.com/patjak/facetimehd-firmware @ `961774d` |
| Eleven sensor calibration files | `/usr/lib/firmware/facetimehd/*_01XX.dat` | same |
| Blacklist of a conflicting driver | `/etc/modprobe.d/facetimehd.conf` (`blacklist bdc_pci`) | recommended by the driver project |

The firmware and calibration files are cut out of Apple's macOS 10.12.6 combo update,
downloaded from `updates.cdn-apple.com` (about 17 MB of byte ranges, not the whole update).
The 12" MacBook needs firmware **5.60.0**; the older 1.43.0 does not know this sensor.
The extracted files are git-ignored inside `firmware/` and are not part of this repo.
`driver/` and `firmware/` are copies of the two upstream projects (GPL-2.0, see `UPSTREAM.md`
in each).

### Why `fetch-firmware.sh` exists

The upstream `make` got `firmware.bin` fine but twice produced a wrong
`AppleCameraAssistant` (554,537 bytes, no Mach-O header), so no calibration files came out:

```
Error: Mismatching set file source hash for AppleCameraAssistant
Error: The unknown hash is 0d54c429dcf2cfb77625a507fe3e8fb0325a17e8334df34909167ce9ecfac16d
```

The cause was not found. `fetch-firmware.sh` fetches the same byte range itself, cuts the
file at the offsets the upstream Makefile lists (offset 7477241, size 515632), and checks
the result's SHA-256 (`af6a9de0…58c7`) before extracting. Run from a clean checkout it
reproduced all twelve installed files byte for byte.

## Check

```
lspci -k -s 02:00.0                       # Kernel driver in use: facetimehd
journalctl -k -b | grep facetimehd
dkms status | grep facetimehd             # "installed" for the running kernel
```

To capture frames (**this turns the camera and its light on**):

```
gst-launch-1.0 v4l2src device=/dev/video0 num-buffers=15 ! videoconvert ! jpegenc ! multifilesink location=/tmp/cam-%02d.jpg
```

The first few frames are dark while exposure settles; look at a later one. `v4l2-ctl`,
`ffmpeg` and `cheese` were not installed on this machine; GStreamer was.

## Known issues and unknowns

- **Suspend/resume not tested.** If the camera is dead after resume:
  `sudo rmmod facetimehd && sudo modprobe facetimehd`.
- **One kernel warning on the very first capture** (kernel 6.17):
  `WARNING ... fs/exec.c:118 path_noexec`, in the GStreamer capture thread. It did not
  repeat and nothing crashed. Not investigated.
- **Image quality** was only seen in a dim room (dark and grainy, as expected).
- DKMS prints `Deprecated feature: MODULES_CONF`, which is why the blacklist file is
  written by the install script instead of by DKMS.
- The module is not signed by a trusted key. That is fine while Secure Boot is off.

## Undo

```
sudo dkms remove -m facetimehd -v 0.7.0.1 --all
sudo rm -rf /usr/src/facetimehd-0.7.0.1 /usr/lib/firmware/facetimehd /etc/modprobe.d/facetimehd.conf
```
