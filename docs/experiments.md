# Everything we tried

This is the catalogue of every hypothesis and experiment from the Dell Studio XPS 1645 investigation (Arch Linux, Mobility Radeon HD 4670 / RV730, BIOS A13, 16 GB RAM, replacement 1366x768 LVDS panel). It includes the ideas that worked. Each idea that looked promising but failed has a folder under `experiments/refuted/`; each idea that worked but costs a feature has a folder under `experiments/works-but-rejected/`. The shipped fix is documented elsewhere in this repo.

## How to read the numbers

**Run IDs.** Rows use the internal run names. The report's configurations map to them as follows: C1 = T1, C2 = T2 (with network logging) and T2d (without), C3 = T2g and R1 (with recorder), C4 = R2, C5 = R3 (recorder) and V2, C6 = R4 (recorder) and V3 (with forced display changes), C7 = V4 (shipped: KASLR on), U = Ubuntu at fast timing.

**Pass rule.** A boot configuration passes when it reaches the login screen 30 times in a row with zero freezes. If the true freeze rate were 10% per boot, the chance of 30 clean boots would be 0.9^30 ≈ 0.04, so a pass rejects "freezes at 10% or more" at about α = 0.05. One freeze fails the test. With 0 freezes in n boots the 95% upper bound on the per-boot rate is about 3/n: 0/30 → 9.5%, 0/60 → 4.9%, 0/90 → 3.3%, 0/120 → 2.5%.

**Counting.** Results are written `frozen/total` (for example 4/34 = 30 clean + 4 frozen). The harness keeps booting until it has 30 clean boots, so the total is clean + frozen, unless a run was stopped early ("fail-fast", "aborted"). A freeze is counted when a journal boot record exists that never reached the greeter, so self-resetting freezes are not missed. Comparisons use the two-sided Fisher exact test unless stated otherwise.

**Timing.** "Fast timing" means `mem=17152M` on the kernel cmdline (from November on, also `nokaslr`). It removes the uncached top-128 MB strip that this BIOS leaves on a 16 GB machine, so the boot runs a few seconds faster. That is the timing a machine with its shipped 4 GB (or up to 8 GB) always has, and it exposes the races much more often, so it is the stress test. "Normal timing" means no `mem=` (strip in use, slower boot). The same config can pass at normal timing and fail at fast timing, so every boot-freeze row says which timing it was measured at. "n/a" means timing does not matter for that row.

**Verdicts.**
- **FIX**: works and is part of the shipped setup (for diagnostic methods: worked and is kept as a tool).
- **REFUTED**: tested and did not do what we thought.
- **REJECTED**: works (or probably works) but costs a feature, or was ruled out without running for a stated reason.
- **INCONCLUSIVE**: not enough data, not run, or the result cannot separate the explanations.
- **CONFIRMED**: a finding about the mechanism (not itself a fix) that the data supports.

Eras: July 2026 runs used Arch `linux` 7.0.10 on the first install; from 2026-09-13 on, a fresh install with `linux-lts` 6.18.51 (plus a `-diag` build of it with `CONFIG_PSTORE_CONSOLE=y`). Configs differ across eras, so only comparisons inside one table block are single-variable.

## 1. Display corruption (replacement panel)

Symptom: after a lid swap (original 1920x1080 dual-link panel replaced by a 1366x768 single-link 6 bpc panel), Linux radeon showed coloured noise and striations over the picture; Windows 10 and HDMI were fine.

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| DC-1 nomodeset | Corruption comes from radeon KMS | `nomodeset` / `radeon.modeset=0` | [n/a] Clean picture, but only the 1024x768 fallback, no acceleration | REJECTED | [nomodeset](../experiments/works-but-rejected/nomodeset/) |
| DC-2 lcd_misc bits | Wrong DUAL/888RGB/dither bits in the driver's LVDS setup | Patched `dig->lcd_misc` | [n/a] No effect: UNIPHY-routed LCDs read the VBIOS LVDS_Info directly; only the legacy LVTM1 path uses these bits | REFUTED | [display-corruption-dead-ends](../experiments/refuted/display-corruption-dead-ends/) |
| DC-3 sync polarity | VBIOS HSync/VSync polarity is inverted relative to EDID | XOR-toggled the polarity bits | [n/a] Pattern changed but corruption stayed; the change also broke SSH | REFUTED | same |
| DC-4 EDID override | Panel EDID mismatch | `drm.edid_firmware=` | [n/a] Boot loop on Ubuntu; recovered with `nomodeset` | REFUTED | same |
| DC-5 colour depth | Wrong bpc | Checked VBIOS panel info | [n/a] VBIOS already says 18-bit single-link, which is correct | REFUTED | same |
| DC-6 force legacy LVDS encoder | Use the LVTM1 path instead of UNIPHY | Would need a modified VBIOS Object_Header | Not attempted: requires a VBIOS reflash (brick risk) | REJECTED | same |
| DC-7 partial spread-spectrum | The VBIOS PPLL_SS_Info entry (1.4% centre spread, tuned for the original panel) is too strong for the new panel | Tested 1.40%, 1.00%, 0.50% | [n/a] Corruption at every non-zero value | REFUTED | same |
| DC-8 spread spectrum off | The new panel cannot track any LVDS SS modulation | `radeon_atombios_get_ppll_ss_info()`: `if (id < 0xF0) return false;` (LVDS ids skip SS; DP ids 0xF1/0xF2 untouched) | [n/a] 0.00% = clean display on Ubuntu 26.04 and Arch | FIX | shipped DKMS patch |
| DC-9 display patch causes the boot freeze | The SS patch is behind the freezes | Booted the stock radeon module | [normal] Stock module also froze | REFUTED | none |

## 2. Memory, MTRR and KASLR

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| MEM-1 bad RAM | Faulty RAM causes the freezes | memtest86 | [n/a] Passed; other OSes boot fine | REFUTED | none |
| MEM-2 crawl boots | Some boots run ~1000x slow because the kernel image lands in uncached RAM | On a crawling boot: `/proc/mtrr` vs `/proc/iomem`; 200k-iteration shell loop took 5m21s vs ~0.3 s; no SMI storm, no throttling | [n/a] Write-back MTRRs end at 0x430000000 but RAM runs to 0x437ffffff; physical KASLR sometimes put the kernel in that uncached strip | CONFIRMED | none |
| MEM-3 nokaslr | Keeping the kernel image out of the strip ends the crawl | `nokaslr` | [normal] Crawl boots gone (the "unknown parameter" warning is cosmetic) | FIX | shipped cmdline |
| MEM-4 mem=17152M | Cutting RAM to the last write-back address removes the strip entirely | `mem=17152M` (= 0x430000000) | [fast] Startup 11.3 s; kernel phase 2.03 s vs 4.48 s; costs 128 MB of 16 GB. With the October fixes the freeze rate jumped to 12/27 (log; notes say 11/25) | FIX (also defines "fast timing") | shipped cmdline |
| MEM-5 why Linux does not trim | Lost MTRR sanitizer code | Research; `mtrr_cleanup_debug` boot | [n/a] Parameter renamed `mtrr=debug` in v6.5; the trim silently skips any layout with a non-WB/UC MTRR (since 2.6.27). `/proc/mtrr` shows reg00 write-protecting the 2 MB BIOS flash + 7 WB, so 16 GB needs a 9th register | CONFIRMED | none |
| MEM-6 memmap= reservation | Reserve only the strip instead of `mem=` | `memmap=128M$0x430000000` | Not run (GRUB eats `$0`, which would cap RAM at 128 MB; needs a one-shot test) | INCONCLUSIVE | none |

## 3. Boot freezes

Symptom: some boots stop dead (all CPUs, no panic, NMI watchdog blind), usually during radeon's display bring-up; the machine then resets by itself after about 20-45 s, or (rarely) powers off or hangs hard.

### 3.1 July 2026: flags, ordering and device suspects (Arch 7.0.10, normal timing)

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| J-1 no flags | Baseline | Stock radeon (SS-patched), radeon early | [normal] ~9% success (2/22 + 0/~4), later ~50% freeze in loops | CONFIRMED (bug) | none |
| J-2 radeon.aspm=0 | GPU-side ASPM entry triggers it | flag | [normal] 30/48 success (62.5%) | REFUTED alone | [july-radeon-flag-trio](../experiments/works-but-rejected/july-radeon-flag-trio/) |
| J-3 aspm=0 dpm=0 | + DPM | flags | [normal] 39/47 success (83%) | REFUTED alone | same |
| J-4 aspm=0 dpm=0 pcie_gen2=0 | All three link/power features | flags | [normal] 51/51 (light initramfs; never re-measured on the heavy one) | REJECTED (costs DPM, ASPM, Gen2) | same |
| J-5 STABLE aspm=0 pcie_gen2=0 | DPM on, link features off | daily Jul-Oct | [normal] 54/54 in the retained journal (retrospective, not a controlled loop) | REJECTED (costs ASPM, Gen2; untested at fast timing) | same |
| J-6 pcie_gen2=0 alone | The Gen2 retrain is the trigger | flag | [normal] froze repeatedly (count not recorded) | REFUTED | [pcie-gen2-aspm-off](../experiments/refuted/pcie-gen2-aspm-off/) |
| J-7 deferred radeon load | Loading radeon after early boot avoids it | `modprobe.blacklist=radeon,amdgpu` + a late `modprobe radeon` unit | [normal] 30/30 once, then froze on a cold boot; retained-journal total 13/86 | REFUTED | [radeon-deferred-load-july](../experiments/refuted/radeon-deferred-load-july/) |
| J-8 no kms hook (config C) | Early KMS in the initramfs is the problem | initramfs without `kms`, udev autoloads radeon | [normal] 12/22 | REFUTED | [no-kms-hook-config-c](../experiments/refuted/no-kms-hook-config-c/) |
| J-9 C-state limit | Deep C-state / mwait entry wedges Nehalem | `intel_idle.max_cstate=1` on config C | [normal] 4/5 | REFUTED | [cstate-limit](../experiments/refuted/cstate-limit/) |
| J-10 USB 2-1.6 / Bluetooth | The USB reset storm on internal hub port 2-1.6 (Broadcom BT) seen in the first capture causes the freeze | Bluetooth disabled in BIOS (off the USB bus), same vanilla loop | [normal] 7/14 with BT off vs 7/14 with BT on | REFUTED | [usb-2-1.6-bluetooth-disable](../experiments/refuted/usb-2-1.6-bluetooth-disable/) |
| J-11 tg3 + ite_cir | The early-probe modules in the freeze tail collide | `modprobe.blacklist=tg3,ite_cir` | [normal] 9/20 (45%) vs ~50% baseline | REFUTED | [tg3-ite-cir-blacklist](../experiments/refuted/tg3-ite-cir-blacklist/) |
| J-12 preempt=lazy | Ubuntu's preemption model is the differentiator | `preempt=lazy`, no radeon flags | [normal] froze on the first boot (1/1) | REFUTED (n=1) | [preempt-lazy](../experiments/refuted/preempt-lazy/) |
| J-13 thermal | Heat from reboot-looping trips the freeze | Temperature logging, cooling dwells, cold boots | [normal] Cold boots froze; freezes at 64-81 °C and on cool early boots alike; a later freeze powered off at 50 °C | REFUTED | [thermal](../experiments/refuted/thermal/) |
| J-14 contaminated install | Two months of hacks on one install cause it | Clean reinstall (2026-09-13), stock `linux-lts`, no flags | [normal] Froze on the third boot of the fresh install | REFUTED | [contaminated-install](../experiments/refuted/contaminated-install/) |
| J-15 PCI/IRQ config diffs | `pci=realloc=on`, `pcie_aspm=off`, `clocksource=hpet`, `idle=poll`, posted-MSI | Proposed only | Not run (superseded by the captures) | INCONCLUSIVE | none |

### 3.2 October 2026: ordering, the ACPI backlight class and DP AUX (linux-lts 6.18.51)

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| O-1 Ubuntu-like boot | Ubuntu's boot model (classic `base udev` initramfs, no GPU in initramfs) is why Ubuntu is clean | mkinitcpio `HOOKS=(base udev ...)`, `MODULES=()`, amdgpu blacklisted | [normal] 3 truncated-record freezes in a row (user counted 3-6) | REFUTED | [ubuntu-like-classic-initramfs](../experiments/refuted/ubuntu-like-classic-initramfs/) |
| O-2 amdgpu blacklist | amdgpu loading alongside radeon is an amplifier | `blacklist amdgpu` (part of O-1) | [normal] made radeon load right inside the probe burst; part of the O-1 failure | REFUTED | [amdgpu-blacklist](../experiments/refuted/amdgpu-blacklist/) |
| O-3 radeon after udev settle | Loading radeon only after udev coldplug settles avoids the probe race | `radeon-after-udev.service` (`udevadm settle`, `modprobe radeon`), radeon blacklisted for autoload | [normal] 2/32 | REFUTED as sole fix (the unit stays in the shipped ordering) | [udev-settle-ordering](../experiments/refuted/udev-settle-ordering/) |
| O-4 capture run (ramoops) | A kernel lockup panic will leave a dump | O-3 + lockup→panic + ramoops | [normal] 4/34, 0 dumps; ramoops intact after the self-reset | CONFIRMED (total platform wedge, not a software deadlock) | none |
| O-5 diag kernel capture | pstore console shows the last line | `-diag` kernel, `console=pstore`, O-3 config | [normal] 5/35; 4 captures die as `systemd-backlight@backlight:acpi_video0` starts 1-30 ms after `Initialized radeon` | CONFIRMED (backlight class) | none |
| O-6 backlight waits for radeon | The firmware `_BCM` brightness restore (an SMI) colliding with radeon init causes it | Drop-in: ACPI backlight restore waits until radeon has finished loading | [normal] 30/30, then 30/30 again with DKMS 1.2 (60/60). [fast, diag kernel] 12/24: the restore just moved to the display-manager start | REFUTED at fast timing (superseded by O-9) | [acpi-backlight-wait-for-radeon](../experiments/refuted/acpi-backlight-wait-for-radeon/) |
| O-7 Plymouth + quit-after-radeon | Holding Plymouth until radeon is up shortens the blank gap | `plymouth-quit.service` After=radeon-after-udev | [normal] 1/10 then aborted; reverted | INCONCLUSIVE | none |
| O-8 mem= with October fixes | The fixes hold at faster timing | O-6 + `mem=17152M` | [fast] 12/27 (log; notes say 11/25) | CONFIRMED (race is very timing-sensitive) | none |
| O-9 native backlight | Removing the firmware backlight path removes the class | `acpi_backlight=native` (radeon_bl0, no acpi_video0) | [fast] 4/23 with Plymouth vs ~50% with ACPI backlight; diag capture 3/28. Re-measured in December as T2g (below) | FIX | shipped cmdline |
| O-10 no Plymouth | Plymouth's modeset is the residual collision | O-9 with Plymouth uninstalled | [fast] 7/37 (19%) vs 4/23 with Plymouth | REFUTED | [no-plymouth](../experiments/refuted/no-plymouth/) |
| O-11 radeon last | Load radeon after everything else | `radeon-last.service` After=multi-user.target | [fast] 1/7 (fail-fast) | REFUTED | [radeon-last-ordering](../experiments/refuted/radeon-last-ordering/) |
| O-12 drm.debug capture | Find the exact radeon step at death | diag + `drm.debug=0x06` | [fast] 4/19; deaths after 0-85 failed AUX transactions on the empty DP-1 port | CONFIRMED (DP AUX barrage) | none |
| O-13 DP output off | Disabling the empty DP port avoids the AUX barrage | `video=DP-1:d` | [fast] 1/2 (fail-fast); death moved to the first full LVDS modeset | REFUTED | [dp-output-off](../experiments/refuted/dp-output-off/) |
| O-14 DP HPD fix | No AUX on a DP port whose HPD is low | DKMS patch: HPD low → disconnected, no AUX, EDID only when connected | [fast] 1/21 vs 4/19 without; [normal] default 30/30 | FIX | shipped DKMS patch |
| O-15 boot crash after crawl | (not a hypothesis) one boot panicked "Fatal exception in interrupt" into freed module memory | Photos only | [normal] once in ~150 boots; explained by MEM-2 (extreme slowness → driver error paths) | CONFIRMED | none |

### 3.3 November 2026: netconsole era (fast timing, ACPI backlight)

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| T1 | The recorder does not disturb normal boots | daily + netconsole from the initramfs | [normal] 0/30 | CONFIRMED | none |
| T2 | Fast timing exposes the race; capture every death | `mem=17152M nokaslr`, full log to the cable | [fast] 24/74 (32%), all 24 captured; T1 vs T2 p = 0.0002 | CONFIRMED | none |
| T3 Gen2 off | The Gen2 retrain is the trigger | T2 + `radeon.pcie_gen2=0` | [fast] 10/40 (25%), not different from T2 | REFUTED | [pcie-gen2-aspm-off](../experiments/refuted/pcie-gen2-aspm-off/) |
| T2b old Wi-Fi driver | The new `wl` driver is involved | T2 + brcmsmac for that boot | [fast] booted once; loop never run (non-actionable: brcmsmac cannot be used with the router) | INCONCLUSIVE | [wifi-brcmsmac-ab](../experiments/refuted/wifi-brcmsmac-ab/) |
| T2c Wi-Fi late | `wl` start-up collides with radeon | T2 + `wl` blacklisted, loaded 8 s after the display manager | [fast] 15/45 (33%); `wl` absent in every frozen boot | REFUTED | [wifi-wl-late](../experiments/refuted/wifi-wl-late/) |
| T2d no netconsole | The recorder's own tg3 PCIe traffic amplifies the freezes | T2 minus network logging (RAM only) | [fast] 22/52 (42%), higher than T2 | REFUTED | [netconsole-recorder-traffic](../experiments/refuted/netconsole-recorder-traffic/) |
| T2e 1 ms AtomBIOS settle | radeon's AtomBIOS steps run before the hardware has settled | T2d + `radeon.atom_settle_us=1000` (DKMS knob) | [fast] 60/90 (67%), worse than T2d (p ≈ 0.004) | REFUTED | [atombios-settle-1ms](../experiments/refuted/atombios-settle-1ms/) |
| T2f Dell SMM callers | OS-initiated SMM calls (dell_laptop, dell_smbios, dell_wmi, dcdbas, dell_smm_hwmon) collide | blacklist them | Not run (superseded by T2g) | INCONCLUSIVE | none |
| T2g native backlight | November's freezes are the October backlight class, re-timed | T2d + `acpi_backlight=native` | [fast] 4/34 (12%) vs 22/52, p = 0.0035 (one freeze powered off instead of resetting) | FIX (confirms O-9) | shipped cmdline |

### 3.4 December 2026: flight recorder, the DPM-link class and the touchpad class (fast timing, native backlight)

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| V1 old daily | The native-backlight daily is safe at normal timing | `nokaslr acpi_backlight=native` | [normal] 2/32 | REFUTED | none |
| R1 recorder baseline | The persistent-ftrace recorder does not perturb timing | native backlight + recorder | [fast] 4/34, identical to T2g; 3 class B (link change 9-47 ms before death), 1 class A | CONFIRMED | none |
| B-1 radeon.dpm=0 | DPM's autonomous PCIe link management (234-478 link changes per boot) collides with panel steps | R1 + `radeon.dpm=0` (R2) | [fast] 2/32, both class A; class B 3/34 → 0/32 (p = 0.24) | REJECTED (GPU idles at full clocks) | [radeon-dpm-0](../experiments/works-but-rejected/radeon-dpm-0/) |
| A-1 touchpad gate | radeon's early init during the EC-served PS/2 touchpad probe | R2 + radeon waits until the touchpad is registered (R3) | [fast] 0/30; R2 vs R3 p = 0.49 alone; mechanism not identified | FIX | shipped units |
| V2 dpm=0 daily | Validate R3 as the daily without recorder | daily with `radeon.dpm=0` + gate | [fast] 0/30 | REJECTED (dpm=0 cost) | [radeon-dpm-0](../experiments/works-but-rejected/radeon-dpm-0/) |
| B-2 defer link PM (R4) | Only DPM's link features are dangerous, and only during bring-up | DKMS `radeon.defer_linkpm=1`, applied 2 s after the greeter connects; DPM on; gate; recorder | [fast] 0/30; link changes before the apply: median 8 vs 329 in R1 | FIX | shipped DKMS + units |
| V3 shipped daily | The shipped cmdline holds, including a modeset inside the post-apply link storm | exact daily + VT switch / fb blank-unblank 0-6 s after the apply | [fast] 0/30; storm active during the stress in 29/30. Pooled R3+R4+V2+V3 0/120 vs R1 4/34, p ≈ 0.002 | FIX | shipped |
| V4 KASLR on | `nokaslr` is redundant once `mem=17152M` excludes the uncached strip | the V3 daily without `nokaslr` + forced display changes | [fast] 0 % (n = 30); KASLR on in 30/30 boots | FIX (shipped; KASLR restored) | none |
| BL-parent | Native backlight caused the slow KDE login | DKMS: radeon_bl0 parent falls back to the PCI GPU device | [n/a] kwin +43-45 s → +2.0 s, plasma +121-124 s → +5.3 s | FIX | shipped DKMS patch |
| Radeon fully last | Waiting for everything else is a simpler fix | Analysis of R1-R4 traces | [fast] would add +6.4-7.2 s to the greeter and still overlap SCI and device IRQs | REJECTED | [radeon-last-ordering](../experiments/refuted/radeon-last-ordering/) |
| Skip boot-time panel-off | `drm_helper_disable_unused_functions` powering the BIOS-lit panel off and on is a hazard | Identified by stack trace | Not run | INCONCLUSIVE | none |

## 4. Capture and diagnostic methods

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| C-1 greeter process oracle | "sddm-greeter exists" means the boot succeeded | process check | [n/a] The process exists seconds before anything is drawn; replaced by the journal line `sddm: Message received from greeter: Connect` | REFUTED (replaced) | none |
| C-2 SSH reachability oracle | No SSH = frozen | live SSH probing | [n/a] Misleading many times (Wi-Fi drops, slow boots) | REFUTED | none |
| C-3 frozen detector | Every journal boot since the run start must be a counted boot | `bootloop-checkfrozen.py` | [n/a] Found the 2 uncounted freezes in O-3; caveat: a boot paused by the operator is misflagged | FIX (tool) | tests/ |
| C-4 verbose on-screen log | Watch the freeze happen | verbose console | [normal] Suppressed the freeze 16/16 (the slower boot hides the race) | REFUTED | none |
| C-5 ramoops panic dump | lockup → panic → dump | `hardlockup_panic=1` etc. + ramoops | [normal] 0 dumps; also `hardlockup_panic=1` is not a valid boot parameter on this 6.18 build | REFUTED | none |
| C-6 PSTORE_CONSOLE diag kernel | Whole console log in RAM survives a warm reset | custom kernel, `console=pstore`, validated with `sysrq-b` | [normal/fast] Worked; caught the backlight and AtomBIOS deaths. Lost on a cold power-cycle | FIX (tool, retired) | none |
| C-7 netconsole over cable | Stream the kernel log from the initramfs | tg3 + netconsole in initramfs | [normal/fast] Caught 49/49 freezes in T2 + T2c; did not amplify freezes (T2d) | FIX (tool, retired) | [netconsole-recorder-traffic](../experiments/refuted/netconsole-recorder-traffic/) |
| C-8 flight recorder | Persistent ftrace in reserved RAM, kprobes, AtomBIOS breadcrumbs with SMI count | `reserve_mem` + `trace_instance` + DKMS `radeon.atom_trace` | [fast] Worked (R1 = T2g, no perturbation); CPUs mid-write at reset lose their buffer; the `gpe` kprobe never fired (0 events in 129 traces) | FIX (tool) | tests/ |
| C-9 kmsgcap (Ubuntu) | O_DSYNC kmsg writer + 250 ms heartbeat | user-space capture | [fast] Captured one Ubuntu death at ~15.2-15.5 s | FIX (tool) | tests/ |

## 5. Ubuntu comparison

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| U-0 Ubuntu stock, normal timing | Ubuntu is immune | 30-boot loop, `quiet splash` | [normal] 0/30; vs Arch at normal timing V1 2/32, p = 0.49 | INCONCLUSIVE | none |
| U-1 Ubuntu stock, fast timing | Ubuntu is immune at fast timing too | stock + `mem=17152M nokaslr` | [fast] 5 frozen, 1 ok; all hard hangs (power button needed) | REFUTED | [ubuntu-fast-timing](../experiments/refuted/ubuntu-fast-timing/) |
| U-2 iTCO watchdog | A hardware watchdog would reset Ubuntu's hard hangs | `iTCO_wdt` un-blacklisted + `RuntimeWatchdogSec=30s` | [fast] Did not reset the hang | REFUTED | [itco-watchdog-ubuntu](../experiments/refuted/itco-watchdog-ubuntu/) |
| U-3 amdgpu delays radeon | amdgpu (first in the modalias order) takes ~4-5 s and pushes radeon past the probe burst | Ubuntu journal timing | Ordering holds 31/32; the 4-5 s delay is not reproduced (median 0.29 s, journald receive stamps) | INCONCLUSIVE | none |
| U-4 touchpad ordering | Ubuntu loads psmouse in its initramfs and radeon later | Ubuntu journals | [normal] true in 32/32 boots | CONFIRMED | none |
| U-5 radeon source differs | Ubuntu patches radeon | byte-level diff of Arch 7.0.10 and Ubuntu 7.0.0 sources | [n/a] RV730 path byte-identical; Ubuntu also does the Gen2 switch | REFUTED | none |
| U-6 kernel config | preempt / HZ / RCU_BOOST / PCI realloc differ | config diff (1578 symbols) | Only preempt=lazy was tested (J-12) | INCONCLUSIVE | none |

## 6. Fan, EC and thermal

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| FAN-1 OS PWM control | dell_smm_hwmon can drive the fan | write `pwm1`, `pwm1_enable` | [n/a] Ignored; values do not stick | REFUTED | [ec-fan-register-writes](../experiments/refuted/ec-fan-register-writes/) |
| FAN-2 EC RAM writes | Writing EC fan fields regains control | `ec_sys` writes to FLVL, FATO, FTST, TCTL, FCNT, DAC1, DAC2 | [n/a] FLVL is overwritten (status only); FATO/FTST/TCTL/DAC1/DAC2 no effect; FCNT reasserted; CTL1 is a live counter | REFUTED | same |
| FAN-3 EC reset | A stuck EC state holds the fan at max | AC and battery out, hold power | [n/a] Fan still at max (~4900 rpm) | REFUTED | same |
| FAN-4 dead CPU sensor failsafe | EC CPUT = 0 means a dead sensor, so the EC runs the fan flat out | DSDT re-read, EC dump | [n/a] The EC has a working CPU temperature (DTS1 matches coretemp); CPUT is a separate, likely unused channel | REFUTED | none |
| FAN-5 Dell SMM manual fan | BIOS fan control can be turned off through SMM | SMM 0x34a3 (BIOS control off), 0x01a3 set state 0/1/2, 0x35a3 back to auto; temperature-driven daemon | [n/a] Works on A13: state 0 = 0 rpm, 1 ≈ 3000, 2 ≈ 4850. After 0x35a3 the fan stayed at 0 until a state was set | FIX | shipped tool |
| FAN-6 PSA diagnostics | Hardware fault | Dell ePSA | [n/a] Memory and disk pass; only 2000-0411 "clock generator not detected" (benign) | CONFIRMED | none |
| TH-1 kernel passive cooling | The kernel throttles when hot | ACPI trip points | [n/a] BIOS sets critical 85 °C below passive 95 °C, so passive cooling never engages | CONFIRMED | none |
| TH-2 thermal guard | Toggle turbo by temperature (cap frequency, not cores) | `thermal-guard.service` | [n/a] Keeps sustained load in check | FIX | shipped unit |

## 7. Keyboard backlight

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| KBD-1 stop_timeout 0 | Disable the firmware timeout | write `0s` (and other values) to `stop_timeout` | [n/a] Only 1m/5m/15m are accepted; anything else falls back to 0s, which switched the light off | REFUTED | none |
| KBD-2 boot-time udev rule | Restore the light at boot | udev rule + mask the kbd restore unit | Reverted at the user's request to keep the boot identical to the V3-tested one; result not recorded | REJECTED | none |
| KBD-3 keeper service | Firmware turns the keyboard and touchpad-strip lights off with the LCD and never back on | user-space service after the display manager: sets 15m, level 1→2, re-applies on brightness change or input after ≥60 s idle | [n/a] Works | FIX | shipped unit |

## 8. Other platform issues met on the way

| ID / name | Hypothesis | What was done | Result | Verdict | Folder |
| --- | --- | --- | --- | --- | --- |
| MISC-1 Wi-Fi throughput | brcmsmac is the bottleneck | broadcom-wl DKMS | [n/a] 15 KB/s → ~50 Mbit/s (no WPA3-SAE) | FIX | shipped |
| MISC-2 resume hang | Suspend is unreliable | resume test | [n/a] Hard lock ~20 s after resume; sleep targets masked | REJECTED (suspend left masked, not fixed) | none |
| MISC-3 dead battery gauge | upower false-suspends on bogus battery readings; F1 prompt blocks unattended boots | `unbind-broken-battery.service`, pack removed, EC reset | [n/a] No false suspends, no F1 prompt | FIX | shipped unit |
| MISC-4 grub one-shot on btrfs | `grub-reboot` works | — | [n/a] GRUB cannot write its env on btrfs; set the default from user space instead | CONFIRMED | none |
| MISC-5 backups in /etc/grub.d | — | `cp` backups left executable in `/etc/grub.d` | [n/a] grub-mkconfig ran them and duplicated every entry; keep backups elsewhere | CONFIRMED | none |
| MISC-6 DKMS module in initramfs | — | DKMS radeon in `updates/dkms/` | [n/a] The kms hook silently drops it; list it in `MODULES=()` explicitly if it must be in the initramfs | CONFIRMED | none |
