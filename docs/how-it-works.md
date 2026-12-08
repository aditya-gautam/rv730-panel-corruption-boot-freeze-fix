# How it works: what was wrong and why each fix works

**Summary.** On this Dell Studio XPS 1645 (Core i7-940XM, 16 GB, Mobility Radeon HD 4670 / RV730, BIOS A13, replacement LVDS panel), Linux had two separate problems. (1) **A garbled panel**: the BIOS spread-spectrum setting for the original panel corrupts the replacement panel. (2) **Random boot freezes**: the whole machine stops dead during boot, in roughly 10-40% of boots depending on timing. The freezes come from one weakness of the stock platform that three different boot-time collisions trigger. Each fix removes one collision without disabling any feature. Together they gave **0 freezes in 120 boots** at the fastest boot timing, against 4 in 34 without them.

The evidence for every statement here is in [experiments.md](experiments.md) and [validation.md](validation.md).

## 1. The garbled panel (spread spectrum)

The VBIOS has a table (PPLL_SS_Info) that tells the driver to apply spread-spectrum modulation to the LVDS pixel clock. The entries are tuned for the panel the laptop shipped with. The replacement panel cannot lock onto the modulated clock and shows coloured noise and striations. Windows ignores those entries; Linux's radeon applies them.

**Fix** ([dkms/patches/01-lvds-spread-spectrum.py](../dkms/patches/01-lvds-spread-spectrum.py)): skip the spread-spectrum lookup for LVDS (internal-panel) IDs, so the clock is delivered unmodulated. External outputs keep spread spectrum.

## 2. The boot freezes

### 2.1 What a freeze is

All CPUs stop within one timer tick of each other, timers stop, and nothing more is logged. After 20-40 s the machine resets itself; occasionally it powers off. No CPU was inside a GPU register access when it stopped. That pattern fits a stall below the operating system: most plausibly every CPU held in a firmware System Management Interrupt (SMI) handler that never returns, or a PCIe transaction that never completes. The GPU's PCIe root port (Intel PM55, 8086:d138) has **Completion Timeout disabled**, so a request the GPU never answers is never aborted. That last part is inferred; nothing in Linux can see inside SMM.

### 2.2 The three triggers

Each one is a moment when the GPU (or its PCIe link) is busy at the same time as the firmware or embedded controller (EC).

| Class | Collision | Evidence | Fix |
| --- | --- | --- | --- |
| **Backlight** | systemd restores the ACPI ("firmware") backlight right after radeon starts. The firmware `_BCM` method takes the EC lock and fires a software SMI while radeon is driving the panel. | 4/4 early crash captures died as that restore started. Switching to radeon's own backlight cut fast-timing freezes from 42% to 4/34 (p ≈ 0.004). The SMI path is in the DSDT. | `acpi_backlight=native`: radeon drives the backlight itself; the firmware path never runs at boot. |
| **DPM link** | With DPM on, the GPU renegotiates its PCIe link speed/width 234-438 times during boot, starting the moment DPM initialises, overlapping driver init and the panel setup. | The flight recorder showed freezes 9-47 ms after link changes. Without link management: about 8 changes per boot and no freezes in this class. | `radeon.defer_linkpm=1` ([patch 04](../dkms/patches/04-defer-linkpm.py)): DPM (clocks, voltages, thermal) is fully on from boot; only the three link features (ASPM L0s/L1, PLL off in L1, dynamic Gen2 switching) wait until after the login screen, then are applied exactly as stock. |
| **Touchpad** | radeon's first ~0.1-0.2 s of initialisation overlapping the PS/2 touchpad probe. The touchpad (i8042) is emulated by the EC. | The overlap was present in 40/52 ungated boots and 0/52 gated; 3/66 freezes ungated vs 0/60 gated. The mechanism is not identified (2 of the 3 freezes died before radeon touched the GPU). Best lead: the EC. | **Touchpad gate**: `radeon_after_touchpad` + `wait-touchpad.sh` load radeon only once the touchpad has registered. Costs a short wait (0.14 s in a typical boot). |

Two more pieces support these:

- **radeon is loaded after udev's coldplug** (`modprobe.blacklist=radeon,amdgpu` + `radeon-after-udev.service`), not by udev in the middle of the device-probe storm. That gives the touchpad gate something to order against. It also halves radeon's early-init time (188 to 77 ms median).
- **The empty DisplayPort connector** used to be probed with about 300 failing AUX transactions every boot. Each one was a chance to wedge the platform; all early captures died inside that burst. [Patch 02](../dkms/patches/02-dp-hpd-no-aux.py) skips AUX when the hot-plug line says nothing is plugged in. Plugging a monitor in still works (hot-plug re-runs detection).
- **The native backlight needs a parent device** ([patch 03](../dkms/patches/03-backlight-parent.py)). Without it, `radeon_bl0` registers before its connector exists, lands in `/sys/devices/virtual`, systemd ignores it, and KDE stalls up to 2 minutes at login.

### 2.3 Timing: why the memory fix made things worse first

The BIOS leaves the top 128 MB of the 16 GB uncached (it runs out of MTRR registers: 8 are needed for 16 GB plus a write-protected flash range, and this BIOS has 8 but uses one for the flash). Linux's automatic MTRR trimming silently skips this layout. With the strip in use, boot is slower, and if KASLR places the kernel in the strip, boot crawls (about 1000x slower). `mem=17152M` removes the strip and `nokaslr` stops the crawl.

The slow strip had been **hiding** the races: it delayed radeon past the dangerous moments. With it removed, freezes went from 0/30 to 24/74 (p = 0.0002). A machine with its shipped 4 GB (or the rated maximum of 8 GB) has no strip, so it boots at the fast, dangerous timing. All validation was therefore done at the fast timing, the worst case. See [hardware-notes.md](hardware-notes.md#memory) for the MTRR details.

### 2.4 Why Ubuntu seemed immune, and why it is not

Ubuntu went 30/30 in an early test, but only at the slow timing. There it registers the touchpad in its initramfs, seconds before radeon loads, and its slower start delays the backlight restore. At the fast timing, stock Ubuntu froze on 5 of 6 boots (hard hangs). The last one died about 1 s after radeon started, while the DPM link renegotiation was running and the firmware backlight restore was due: the same triggers the fixes remove.

### 2.5 Is it this machine, or every 1645?

Every trigger involves stock parts: the PM55 root port, the RV730, the A13 firmware and EC. The owner's three modifications don't cause any of them:

- **16 GB** creates the uncached strip, which if anything *masked* the problem. It also causes the separate KASLR crawl, which `mem=17152M` removes as well (KASLR stays on; `nokaslr`.
- **The i7-940XM CPU** only changes timing.
- **The replacement panel** only needs the spread-spectrum fix.

So a stock 1645 on a modern kernel very likely has the same risk. That is inferred: no stock machine was tested. One kernel-side factor makes the DPM class more likely on new kernels. Linux 6.13 added a driver for PCIe bandwidth-change interrupts, which upstream already disables on the older P45 chipset because they hung its boot. Windows uses the same firmware but a different driver stack and order, and was never seen to freeze.

## 3. What is deliberately NOT done

- **No feature is disabled.** `radeon.dpm=0` also stops the freezes, but the GPU then idles at full clocks: about 5x idle power and +10 °C on a shared heatsink. It is documented in [experiments/works-but-rejected/](../experiments/works-but-rejected/). Gen2 and ASPM stay on (deferred, not off).
- **radeon is not loaded "last".** Waiting for everything to finish would add 6-7 s to the login screen. It still would not avoid the firmware and device interrupts that run all through boot, and the data shows no need for it.
- **Nothing at boot was changed for comfort features.** The keyboard-backlight and fan services start after the login screen and the link-PM step, so the validated boot sequence is untouched.

## 4. Remaining known risks

- Wi-Fi bring-up now overlaps radeon's start in about 70% of boots, with 0 freezes in 36. If a freeze ever comes back, gating radeon after Wi-Fi is the next lever (cost about 0.2-0.4 s).
- Runtime with link power management on has about 2.5 h of interactive desktop use and 30 forced display changes inside the link burst behind it, with no errors. Suspend is masked (resume hangs, a separate issue).
