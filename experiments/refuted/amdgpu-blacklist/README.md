# Blacklist amdgpu

**Verdict: REFUTED** (normal timing; tested only inside the Ubuntu-like boot, which froze 3 times in a row).

## What we thought
The GPU's modalias resolves to `amdgpu, radeon` (in that order, on every kernel), so udev loads the ~16 MB amdgpu on every boot although it cannot drive the RV730 [1002:9488]. On the stock initramfs `systemd-udevd` could not stop until 20.0 s because it was still loading amdgpu. Removing it looked like a free speed-up and one less driver in the probe burst.

## What we did
`blacklist-amdgpu.conf` (in this folder) in `/etc/modprobe.d/`, combined with the classic initramfs of `../ubuntu-like-classic-initramfs/`.

## Result
Three freezes in a row; radeon loaded 10.3-12.7 s, right inside the device-probe burst.

## Why it failed / what it taught us
On Ubuntu, udev loads amdgpu first and radeon after it, which moves radeon later. The blacklist removed that accidental delay. The 4-5 s size of the delay was later not reproduced (median 0.29 s in December's journals), but the ordering (amdgpu first) held in 31/32 Ubuntu boots. The shipped setup still keeps amdgpu out (`modprobe.blacklist=radeon,amdgpu`), and loads radeon explicitly at a controlled point instead.

## Date
2026-10-03.
