# Experiments

Every idea tried during the investigation is in one table: [docs/experiments.md](../docs/experiments.md). It also explains the statistics (30 clean boots = pass, Fisher exact tests, fast vs normal timing). This folder keeps the ideas worth reproducing, each with a short README and the exact final script, unit or GRUB entry that ran it.

## refuted/

Ideas that looked promising and failed when measured. Read these before re-trying something "obvious": most of them were obvious to us too.

| Folder | One line |
| --- | --- |
| [radeon-last-ordering](refuted/radeon-last-ordering/) | load radeon after everything else: 1/7 at fast timing |
| [udev-settle-ordering](refuted/udev-settle-ordering/) | radeon after `udevadm settle`: 2/32 at normal timing |
| [radeon-deferred-load-july](refuted/radeon-deferred-load-july/) | July deferred load: 30/30 once, then froze cold |
| [no-kms-hook-config-c](refuted/no-kms-hook-config-c/) | no kms hook in the initramfs: 12/22 |
| [ubuntu-like-classic-initramfs](refuted/ubuntu-like-classic-initramfs/) | classic base+udev initramfs: 3 freezes in a row |
| [amdgpu-blacklist](refuted/amdgpu-blacklist/) | removed Ubuntu's accidental radeon delay |
| [acpi-backlight-wait-for-radeon](refuted/acpi-backlight-wait-for-radeon/) | 60/60 normal, 12/24 fast; replaced by native backlight |
| [no-plymouth](refuted/no-plymouth/) | 7/37 without vs 4/23 with Plymouth |
| [dp-output-off](refuted/dp-output-off/) | `video=DP-1:d`: death moved to the LVDS modeset |
| [pcie-gen2-aspm-off](refuted/pcie-gen2-aspm-off/) | `radeon.pcie_gen2=0`: 10/40 at fast timing |
| [atombios-settle-1ms](refuted/atombios-settle-1ms/) | 1 ms sleep after each AtomBIOS table: 60/90, worse |
| [wifi-wl-late](refuted/wifi-wl-late/) | Wi-Fi driver after the display manager: 15/45 |
| [wifi-brcmsmac-ab](refuted/wifi-brcmsmac-ab/) | old Wi-Fi driver A/B: not run (non-actionable) |
| [netconsole-recorder-traffic](refuted/netconsole-recorder-traffic/) | the recorder does not amplify freezes; also the netconsole setup |
| [cstate-limit](refuted/cstate-limit/) | `intel_idle.max_cstate=1`: 4/5 |
| [usb-2-1.6-bluetooth-disable](refuted/usb-2-1.6-bluetooth-disable/) | Bluetooth off: 7/14 vs 7/14 |
| [tg3-ite-cir-blacklist](refuted/tg3-ite-cir-blacklist/) | 9/20 vs about 50% |
| [preempt-lazy](refuted/preempt-lazy/) | froze on the first boot |
| [thermal](refuted/thermal/) | cold boots froze too |
| [contaminated-install](refuted/contaminated-install/) | the fresh install froze on its third boot |
| [ubuntu-fast-timing](refuted/ubuntu-fast-timing/) | Ubuntu at fast timing: 5 frozen, 1 ok |
| [itco-watchdog-ubuntu](refuted/itco-watchdog-ubuntu/) | the TCO watchdog did not reset Ubuntu's hangs |
| [ec-fan-register-writes](refuted/ec-fan-register-writes/) | OS PWM and EC RAM writes ignored; EC reset no change |
| [display-corruption-dead-ends](refuted/display-corruption-dead-ends/) | lcd_misc, sync polarity, EDID override, weaker spread spectrum |

## works-but-rejected/

Ideas that work (or mostly work) but cost a feature, so they are not shipped. They are valid emergency options if you accept the cost.

| Folder | Works | Costs |
| --- | --- | --- |
| [radeon-dpm-0](works-but-rejected/radeon-dpm-0/) | 0/30 at fast timing with the touchpad gate | GPU at full clocks: about 5x idle power, about +10 °C |
| [july-radeon-flag-trio](works-but-rejected/july-radeon-flag-trio/) | 51/51 at normal timing (all three flags) | DPM, GPU ASPM, PCIe Gen2; never validated at fast timing |
| [nomodeset](works-but-rejected/nomodeset/) | clean picture | 1024x768 fallback, no acceleration |

Placeholders in the snippets: `<root-uuid>` (btrfs filesystem UUID), `<subvol>` / `<ubuntu-subvol>` (btrfs subvolume names), `<dell-ip>`, `<capture-ip>`, `<capture-mac>`, `<dell-nic-mac>` (addresses on the direct capture cable).
