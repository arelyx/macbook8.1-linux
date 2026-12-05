# Keyboard and touchpad

The keyboard and touchpad are one SPI device (ACPI `APP000D`) driven by `applespi`, on the
SPI controller `00:15.4` (`8086:9ce6`) driven by `spi_pxa2xx_pci`. Both drivers ship with
the Ubuntu kernel.

## The fix

`install.sh` adds these two lines to `/etc/initramfs-tools/modules` and rebuilds the initramfs:

```
spi_pxa2xx_pci
applespi
```

That puts both drivers in the early-boot image and loads them there, so the keyboard works
from the start of boot.

This was set up before these notes existed. The configuration was reviewed and is correct,
and it survived the upgrade to kernel 7.0, but nobody has gone back to check exactly how the
keyboard behaves without it on current kernels.

## Check

```
grep -E 'applespi|spi_pxa2xx_pci' /etc/initramfs-tools/modules
lsinitramfs /boot/initrd.img-$(uname -r) | grep -E 'applespi|spi-pxa2xx-pci'
lsmod | grep applespi
```

## Undo

Remove the two lines from `/etc/initramfs-tools/modules`, then `sudo update-initramfs -u -k all`.

## Unrelated but worth knowing

Kinto (a macOS-style key remapper, service name `xkeysnail`) was installed on this machine
at one point. Its service crash-looped and flooded the log with "virtual input device"
messages, so it was uninstalled on 2026-12-04. It has nothing to do with this fix.
