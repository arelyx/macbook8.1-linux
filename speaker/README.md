# Speakers

The stock kernel detects the CS4208 audio chip but cannot make the built-in speakers play.
The fix is a third-party project. `driver/` is an unmodified copy of it:

- https://github.com/omnidecker/macbook8.1-speaker-driver at commit `e4134fb`
- attribution and licence notes: `driver/UPSTREAM.md`
- `driver/README.md` explains installation, `driver/HOW_IT_WORKS.md` explains the problem.

None of it was written for this repo. It patches three kernel audio modules
(`snd-hda-intel`, `snd-hda-codec-generic`, `snd-hda-codec-cs420x`) and builds them through
DKMS as `macbook12-audio/0.1`. The build downloads the matching kernel source from
kernel.org, so it needs network access each time a new kernel is installed.

## Install

`./install.sh` runs the upstream `sudo bash install.sh`. Reboot afterwards.

What the upstream installer puts on the system:

| Piece | Where |
|---|---|
| DKMS package `macbook12-audio/0.1` | `/usr/src/macbook12-audio-0.1` |
| Driver options (`single_cmd=1 power_save=0`, load order) | `/etc/modprobe.d/mb81-singlecmd.conf` |
| PipeWire and WirePlumber speaker config | `~/.config/pipewire/pipewire.conf.d/51-macbook81-speaker.conf`, `~/.config/wireplumber/wireplumber.conf.d/51-mb81-rawpcm-speaker.conf` |
| Headphone jack switching (user service) | `mb81-jack-switch.service`, `/usr/local/bin/mb81-jack-switch` |
| Recovery after suspend (system service) | `mb81-resume-recover.service`, `/usr/local/bin/mb81-resume-recover` |

## Check

```
dkms status | grep macbook12-audio          # "installed" for the running kernel
wpctl status | grep -i speaker              # a "MacBook Speaker" output
journalctl -k -b | grep 'MB81'              # the patched codec driver logging
```

## State on this machine

- Worked audibly on Ubuntu 25.10, kernel 6.17.
- After the upgrade to 26.04 / kernel 7.0.0-44 the driver rebuilt on its own, loads, and the
  speaker output is present. Not yet confirmed by ear.
- Upstream says headphone/speaker switching is still rough.
- `/usr/src` also contains an older `macbook12-audio-driver-0.1` directory. DKMS does not
  list it, so it appears to be a leftover; it was left alone.
