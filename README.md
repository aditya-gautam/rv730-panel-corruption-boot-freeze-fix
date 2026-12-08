# Radeon RV730 under Linux: panel corruption and boot freezes

**aditya-gautam** · preprint, 7 December 2026 · Mobility Radeon HD 4670 (RV730) in a Dell Studio XPS 1645 · technical report: [`paper/report.pdf`](paper/report.pdf)

## Abstract

An AMD Mobility Radeon HD 4670 (RV730) graphics processor, driven by the Linux `radeon` driver in a Dell Studio XPS 1645 laptop under Arch Linux, exhibited two faults that were absent under Windows: corruption of the internal display after its panel was replaced, and intermittent freezes of the whole system during boot. Neither fault produced diagnostic output that identified its cause, and the freeze occurred in only a fraction of boots. This report traces both faults to their causes. Candidate mechanisms were identified from driver source code, firmware tables and boot-time instrumentation, stated as hypotheses, and tested by intervention under a fixed experimental design of repeated, unattended boots, with failure rates reported with exact confidence intervals. The display fault is removed deterministically. The boot-freeze rate is reduced from 12 % (n = 34) to 0 % (n = 150; 95 % upper bound 2.0 %) at the most demanding boot timing, without disabling any hardware or power-management feature.

<p align="center"><img src="paper/figs/freeze_rates.png" width="440" alt="Per-boot freeze probability with exact 95% intervals for each validation run"></p>

**Figure 1.** Per-boot freeze rate with exact (Clopper–Pearson) 95 % intervals. Filled markers are fixed configurations; configurations are defined in the report's Appendix A.

## 1. Use

On Arch Linux:

```sh
git clone https://github.com/aditya-gautam/rv730-panel-corruption-boot-freeze-fix.git && cd rv730-panel-corruption-boot-freeze-fix
sudo ./scripts/install.sh                  # the complete fix
sudo ./scripts/install.sh --display-only   # only the replacement-panel fix; boot is not touched
# reboot, then
sudo ./scripts/verify.sh                   # every line should read PASS
```

The installer is idempotent and backs up whatever it edits. Every step is also given by hand, with the reason for it, in [`docs/install.md`](docs/install.md), which also describes a fresh installation of Arch on this machine without installation media.

## 2. What is fixed, and how

| Fault | Cause | Fix | Feature cost |
| --- | --- | --- | --- |
| Coloured noise on a replacement panel | VBIOS spread spectrum tuned for the original panel | no spread spectrum on internal-panel PLLs (patch 01) | none |
| Freeze: firmware backlight | ACPI `_BCM` takes the EC lock and raises an SMI while radeon sequences the panel | `acpi_backlight=native`; native backlight given a proper parent device (patch 03) | none |
| Freeze: DPM link management | 234–438 PCIe link renegotiations during boot | `radeon.defer_linkpm=1`: link power management applied after the login screen, exactly as stock (patch 04) | link PM starts ≈ 2 s after the login screen |
| Freeze: touchpad probe | radeon's early initialisation overlapping the EC-emulated PS/2 probe | radeon loaded after udev settles and the touchpad registers | a fraction of a second |
| Freeze: empty DisplayPort | ≈ 300 failing AUX transactions per boot | no AUX while the hot-plug line is low (patch 02) | none |
| Slow and "crawling" boots | BIOS leaves the top 128 MB of 16 GB uncached | `mem=17152M` (KASLR stays on) | 128 MB |

The driver changes are anchor-based patches rebuilt by DKMS for every installed kernel; a pacman hook refuses to let a kernel without them pass unnoticed. DPM, PCIe Gen2 and ASPM all remain enabled. The reasoning and evidence are in [`docs/how-it-works.md`](docs/how-it-works.md) and, at length, in the report.

## 3. Repository

| Path | Contents |
| --- | --- |
| [`paper/`](paper/) | the technical report (LaTeX source, PDF, figure data and scripts) |
| [`docs/`](docs/) | how it works · install · operations (updates, recovery) · validation · hardware notes · [every experiment](docs/experiments.md) |
| [`dkms/`](dkms/) | the DKMS package: source fetch and the patches (`01`–`04` fixes, `90`–`91` inert debug instrumentation) |
| [`system/`](system/) | units, scripts, kernel command line and masks that the installer deploys |
| [`scripts/`](scripts/) | install, verify, uninstall, and the kernel-update guard |
| [`tests/`](tests/) | the boot-loop harness, flight recorder, hard-hang capture, cooling tests and statistics that produced every number here |
| [`experiments/`](experiments/) | the hypotheses that failed, and the fixes that worked but were rejected, each reproducible |
| [`reference/`](reference/) | the complete patch set as a unified diff against stock Linux 6.18.51 |

## 4. Scope and limitations

The fixes were developed and validated on one machine, on `linux-lts` 6.18, at the fast boot timing that a machine with its shipped 4 GB (or up to the rated 8 GB) always has. Every trigger involves stock parts, so other Studio XPS 1645 machines are likely to be affected in the same way; that is inferred, not tested. The mechanism behind the touchpad-class freeze is not identified, and the account of the stall itself (all CPUs held in System Management Mode, or a PCIe transaction that never completes) is inferred from its signature, since firmware execution is invisible to the operating system. See [`docs/operations.md`](docs/operations.md) for kernel policy and recovery.

## Licence

GPL-2.0, matching the Linux driver code the patches modify. See [`LICENSE`](LICENSE).
