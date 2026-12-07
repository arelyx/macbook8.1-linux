# Suspend and resume

**Status: fixed and tested** on Ubuntu 26.04.1, kernel 7.0.0-44 (2026-12-07): one
suspend/wake cycle with the hook installed, no keyboard errors, Bluetooth back without
help. Tested once, with a 35-second timed suspend; long sleeps and repeated cycles are
not tested yet.

## The problem

After every wake from suspend the built-in keyboard and touchpad were dead, and the log
filled with:

```
applespi spi-APP000D:00: SPI transfer timed out
applespi spi-APP000D:00: Error reading from device: -110
```

The journal on this machine shows the same thing after every suspend on kernels 6.14,
6.17 and 7.0, so it is not a recent regression. Bluetooth was dead after wake too
(`Bluetooth: hci0: command 0x0c01 tx timeout`). On 7.0 the stuck keyboard driver also
triggered a kernel warning (`list_add double add` in the SPI queue thread).

## The cause

The keyboard/touchpad SPI controller (`00:15.4`) and the Bluetooth UART (`00:15.5`) are
Intel LPSS devices in PCI mode. Each has "private" registers at BAR0 + 0x800:

| Offset | Register | SPI value at boot | After S3 |
|---|---|---|---|
| `0x800` | clock divider | `0x80190005` | `0x00000000` |
| `0x804` | resets | `0x00000003` (both released) | `0x00000000` (held in reset) |

The firmware sets these at boot. After S3 it leaves them zeroed, so the block is held in
reset with its clock off. The Linux drivers used for these PCI-mode devices
(`spi_pxa2xx_pci`, `8250_lpss`) never write the reset register, so the hardware stays
dead: every other register reads back zero and writes do not stick. Rebinding the driver
alone does not help, which was checked. PCI power state is D0 throughout, so nothing looks
wrong from the outside.

(For the same hardware enumerated through ACPI, the kernel's `acpi_lpss` code saves and
restores exactly these registers. The PCI-mode path has no equivalent, which looks like a
kernel gap that could be reported upstream.)

## The fix

`macbook81-lpss-sleep`, a systemd sleep hook installed by `./install.sh` as
`/usr/lib/systemd/system-sleep/macbook81-lpss`.

- **Before sleep:** remember the SPI clock value, unload `hci_uart`, unbind the SPI driver.
- **After wake:** on both devices write resets `0` then `3`; on SPI write the clock value
  back and latch it; bind the SPI driver; load `hci_uart`.

The UART's clock register is left to its driver, which programs it when the port opens.

What you will notice: the keyboard and touchpad come back about a second after the screen
does, because the hook runs once userspace is awake again. They reappear as new input
devices, so the desktop re-applies pointer settings; if the touchpad feels different after
a wake, `xfsettingsd --replace` re-applies them.

## Check

```
journalctl -b | grep macbook81-lpss          # one "before sleep" and three "after wake" lines per cycle
journalctl -k -b | grep -c 'SPI transfer timed out'     # 0
bluetoothctl show | grep Powered             # yes
```

To test without touching the lid (wakes by itself after 35 seconds):

```
sudo rtcwake -m no -s 35 && sudo systemctl suspend
```

Use `systemctl suspend`, not `rtcwake -m mem`: the latter bypasses systemd and the hook.

## Undo

```
sudo rm /usr/lib/systemd/system-sleep/macbook81-lpss
```

## Related

- The speaker driver has its own resume service (`mb81-resume-recover`), which runs after
  this hook and is independent of it.
- The camera driver re-initialises itself on resume; whether the camera actually works
  after a wake has not been checked.
- Hibernate was also set up on this machine (16 GB swap file, `resume=` and
  `resume_offset=` on the kernel command line, a polkit rule re-enabling it) but has not
  been tested, so it is not scripted here.
