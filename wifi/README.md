# Wi-Fi

The BCM4350 (`14e4:43a3`) works with the stock `brcmfmac` driver and the firmware Ubuntu ships.

`brcmfmac-macbook.conf` turns off the chip's own roaming logic, which caused spurious
disconnects. It was on this machine before these notes were written; its effect has not
been re-tested.

```
sudo install -m644 brcmfmac-macbook.conf /etc/modprobe.d/
```

The kernel log shows a few failed firmware loads at boot (`brcmfmac4350c2-pcie.txt`,
`.clm_blob`, `.txcap_blob`, and a `MacBook8,1`-specific `.bin`). Wi-Fi works without them.
Without the `clm_blob` the driver warns that some channels may be unavailable; that has not
been a problem here and was not investigated.
