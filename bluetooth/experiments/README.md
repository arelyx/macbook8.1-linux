Not needed for working Bluetooth. Kept as a record of a dead end; see "How it was found" in
`../README.md`.

`macbook-test.patch` applies to `drivers/bluetooth/hci_bcm.c` from Linux 6.17.2. It removes
the `set_device_wakeup` call from `bcm_gpio_set_power()` and adds a test-only module
parameter `apple_baud=` that overrides the ACPI baud rate.
