# Internal Bluetooth

**Status: working** on Ubuntu 26.04.1 (kernel 7.0.0-44) and before that on 25.10 (kernels
6.17.0-8 and 6.17.0-41). The adapter comes up on its own at every boot as a BCM4350C0.
Not yet tested: pairing a real device, audio quality. Bluetooth does not survive a suspend
without the hook in [`../suspend/`](../suspend/); with it, it does.

## The fix

Two changes, both applied by `./install.sh`. No driver patch is needed.

| # | Change | File |
|---|---|---|
| 1 | Stop the LPSS DMA driver from loading | `/etc/modprobe.d/macbook81-bluetooth.conf` (`blacklist dw_dmac_pci`) |
| 2 | ACPI override that disables the SSD debug port device | `/boot/acpi_override.cpio`, loaded by `GRUB_EARLY_INITRD_LINUX_CUSTOM="acpi_override.cpio"` in `/etc/default/grub` |

### Why each one is needed

The Bluetooth chip is not a USB device on this model. It hangs off a serial port:
ACPI device `\_SB.PCI0.URT0.BLTH` (HID `BCM2E7C`), on the LPSS UART `00:15.5`
(`8086:9ce3`, driver `8250_lpss`, `ttyS4`). Linux drives it with `hci_uart` / `hci_bcm`.

**1. The DMA engine never interrupts.** The UART's DMA engine is `00:15.0` (`8086:9ce0`,
driver `dw_dmac_pci`). On this machine its interrupt (IRQ 20, `dw:dmac`) stays at 0 for the
whole boot. When the UART uses DMA, nothing is ever sent and Bluetooth start-up times out:

```
Bluetooth: hci0: command 0xfc18 tx timeout
Bluetooth: hci0: BCM: Reset failed (-110)
```

With `dw_dmac_pci` blacklisted the UART logs `8250_lpss 0000:00:15.5: failed to request DMA`
and falls back to plain interrupt mode, which works. Why the DMA interrupt is dead was not
found; this is a workaround, not a root-cause fix. The keyboard's SPI controller is on the
same LPSS block and also runs without DMA.

**2. Two ACPI devices claim one UART.** The same UART is also described as an SSD debug port
(`URT0.SSDC`). Linux allows one device per serial port, takes SSDC first, and rejects
Bluetooth:

```
serial serial0-0: controller busy
serial serial0-0: failure adding ACPI serdev device. status -EBUSY
```

The override is this machine's own DSDT with `SSDC._STA` returning `Zero` (device absent)
and the table's OEM revision raised from `0x00080001` to `0x00080002`. The revision bump
matters: Linux silently ignores an override whose revision is not higher than the
firmware's. An earlier attempt (Aug 2026) missed that and never took effect.

`acpi/build-override.sh` produces the override from the live table. It was tested by
feeding it a reconstructed unpatched table: the result matched the installed override
except for the compiler-version and checksum bytes in the header.

## Check

```
journalctl -k -b | grep 'Table Upgrade'   # ACPI: Table Upgrade: override [DSDT-APPLE - MacBook]
lsmod | grep dw_dmac_pci                  # nothing
journalctl -k -b | grep 'hci0'            # ... BCM4350C0 UART 37.4 MHz ...
bluetoothctl show                         # real address, Powered: yes
sudo grep '^4:' /proc/tty/driver/serial   # tx and rx both counting up
```

These lines appear at every boot and are harmless:

```
hci_uart_bcm serial0-0: Unexpected ACPI gpio_int_idx: -1
hci_uart_bcm serial0-0: Unexpected number of ACPI GPIOs: 0
hci_uart_bcm serial0-0: No reset resource, using default baud rate
Bluetooth: hci0: BCM: failed to write update baudrate (-16)
Bluetooth: hci0: BCM: firmware Patch file not found, tried: 'brcm/BCM.hcd'
```

The chip runs its built-in ROM firmware (build 1523). A `BCM.hcd` patch file might improve
it; none was tried.

## Undo

```
sudo rm /etc/modprobe.d/macbook81-bluetooth.conf /boot/acpi_override.cpio
# remove the GRUB_EARLY_INITRD_LINUX_CUSTOM line from /etc/default/grub
sudo update-grub && sudo reboot
```

## Hardware notes

- **Speed:** the BLTH `_DSM` gives 3,000,000 baud, and the driver uses that from the start.
- **Power:** ACPI methods `BTPU` / `BTPD` set the EC field `BTPC` (EC byte 0x03, bit 4).
  `BTLP` drives the wake pin, GPIO 54. The stock `hci_bcm` Apple code path handles these.
- **UART mux:** PCH GPIO 36 selects which device the UART lines reach.
  **High (the firmware default) = Bluetooth. Low = SSD debug port. Leave it alone.**
- Legacy PCH GPIO registers: config dword at I/O port `0x900 + pin*8` (GPIO 36 at `0xA20`,
  default `0xc0000001`; GPIO 54 at `0xAB0`, default `0x40000005`). Bit 0 = GPIO mode,
  bit 2 = input, bit 30 = input level, bit 31 = output level.

## How it was found, and the wrong turns

Recorded so nobody repeats them.

1. The override from August was in the initrd but did nothing. Cause: same OEM revision as
   the firmware table. After the bump, `hci0` appeared but timed out as shown above.
2. **Wrong turn: the mux.** The UART showed `tx:0 rx:0` and no CTS. Driving GPIO 36 low made
   CTS come up, which looked like "low = Bluetooth". It was the opposite: low connects the
   SSD debug port. Hours went into trying to wake a chip that was not on the line: five
   baud rates, forcing the wake pin both ways, long power-offs, and a patched `hci_bcm`
   (`experiments/macbook-test.patch`, based on leifliddy's and christophgysin's work).
   None of that was needed, and the patch is kept only as a record.
3. The observation that mattered was made early and under-used: with `dw_dmac_pci` bound,
   `tx` stayed at 0 even with CTS up; with it gone, bytes went out. Retesting with DMA off
   **and the mux at its default** brought the chip up immediately with the stock driver.

**Do not unbind `dw_dmac_pci` at runtime while the UART is open and then unbind
`8250_lpss`.** That caused a kernel oops in `dw_dma_suspend_chan` and left `00:15.5`
unusable until reboot. Use the blacklist and a reboot instead.

## Files here

- `install.sh`: applies both changes.
- `macbook81-bluetooth.conf`: the modprobe blacklist.
- `acpi/build-override.sh`: builds `acpi_override.cpio` from the machine's DSDT.
- `acpi/local/`: not in git. This machine's patched DSDT source and a copy of the working
  override, kept as a local backup because they are Apple's table.
- `experiments/`: the unneeded `hci_bcm` test patch.

## Sources

- Lukas Wunner's Apple support for hci_bcm and the MacBook8,1 UART/SSDC note:
  https://www.spinics.net/lists/linux-serial/msg28691.html
- Kernel bug 110901 (BCM2E7C): https://bugzilla.kernel.org/show_bug.cgi?id=110901
- leifliddy/macbook12-bluetooth-driver: https://github.com/leifliddy/macbook12-bluetooth-driver
- christophgysin's patch: https://github.com/christophgysin/linux/commit/ddf622a0a19697af473051c8019fffc1eb66efe7
- mbp-2016-linux issue #29: https://github.com/Dunedan/mbp-2016-linux/issues/29
- Manjaro thread with the same errors: https://archived.forum.manjaro.org/t/bluetooth-and-suspend-on-12-macbook-retina/75688/38
- Ubuntu bug 2097681: https://www.mail-archive.com/kernel-packages@lists.launchpad.net/msg538988.html
