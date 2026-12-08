# Hardware notes

Findings about this machine that are not part of the freeze fix but matter for running Linux on it.

## 1. Memory

The x86 BIOS describes cacheability with eight variable MTRRs. Covering 16 GB with power-of-two ranges needs eight. BIOS A13 spends one on a write-protected 2 MB flash window at `0xFFE00000`, so the 128 MB range at `0x430000000` gets none and stays **uncached** (`cat /proc/mtrr` shows `reg00` as write-protect and `reg01`–`reg07` as write-back). The machine is rated for 8 GB, where the problem does not arise.

Linux normally trims RAM that the MTRRs leave uncached, but `mtrr_trim_uncached_memory()` silently skips any layout containing types other than write-back and uncached (since commit 42651f15824d, 2008). A write-protect range is such a type, so nothing is trimmed and nothing is logged. (`mtrr=debug`, formerly `mtrr_cleanup_debug`, prints the layout.)

Consequences and remedies:

| Effect | Remedy |
| --- | --- |
| Every boot is slower (the kernel touches uncached memory) | `mem=17152M` excludes the strip (17152 MiB = `0x430000000`) |
| When KASLR places the kernel in the strip, boot runs at roughly 1/1000 speed ("crawl boots") | also `mem=17152M`: with the strip excluded the kernel cannot land there, so KASLR stays on (validated 0 % freezes, n = 30) |

Removing the strip shortens the boot by a few seconds, which is also what exposed the freeze races (see [how-it-works.md](how-it-works.md#23-timing-why-the-memory-fix-made-things-worse-first)).

## 2. Fan

The embedded controller (EC) runs the fan by itself. The ACPI fan devices in the DSDT are inert: their power-resource methods only set ACPI variables. Linux's `dell-smm-hwmon` reports the fan, but writes to `pwm1` are ignored in the BIOS's automatic mode.

On this machine the EC has been running the fan at its maximum (about 4850 rpm) continuously. The EC's own CPU temperature (offset `0x5A`, `DTS1`) reads correctly, but its external sensor bytes (GPU, chipset, system; offsets `0x55`–`0x59`) intermittently read 0, which is consistent with a failsafe. This is inferred, not proven.

**Taking control back without touching firmware.** Dell's SMM interface accepts the "BIOS fan control off" command on this BIOS, although `dell-smm-hwmon` does not list the model:

| SMM command (`eax`) | Effect |
| --- | --- |
| `0x34a3` (or `0x30a3`) | BIOS fan control off (manual) |
| `0x35a3` (or `0x31a3`) | BIOS fan control on (automatic) |
| `0x01a3`, `ebx = state << 8` | set fan 0 to state 0 (off), 1 (≈ 3000 rpm) or 2 (≈ 4850 rpm) |

`system/sbin/smmcall.c` issues one such call (it must run on CPU 0: `taskset -c 0`). `system/sbin/fancurve.sh` uses it to run a fan curve on the hottest of the CPU cores and the GPU, smoothed over about 10 s:

$$\text{state} = \begin{cases} 0 & T < 42\ ^\circ\mathrm{C} \\ 1 & 50 \le T < 68\ ^\circ\mathrm{C} \\ 2 & T \ge 68\ ^\circ\mathrm{C}\ \text{(back to 1 below 60)} \end{cases}$$

with hysteresis between the bands. An instantaneous reading of 78 °C or more, a failed sensor read, or the script exiting for any reason sets the fan to full. After a reboot the EC is in control again. A gotcha: after `0x35a3` (automatic) the fan stayed at 0 until a state was set, so the script always leaves a manual state 2 on exit.

What does **not** work: writing the EC's fan bytes through `ec_sys` (`FLVL` at `0x63` is overwritten within two seconds and has no effect on speed; the mode bits at `0x60` have no observable effect; `0x64`–`0x65` is a live counter).

**Cooling check.** Idle CPU residency in C6 is about 97 % at 44 °C; eight threads at 1.2 GHz level off at 60 °C with the fan at maximum. These figures do not indicate a failed cooling path. The fan bearing has become audible; the fan is a standard replaceable part (buy by the part number on its label).

`thermal-guard` caps the CPU frequency under sustained heat, because the BIOS sets TZ01's passive trip (95 °C) above its critical trip (85 °C), so the kernel never throttles and the machine powers off at 85 °C instead.

## 3. Battery

A pack whose gas gauge has died reports `energy_full = 0`; upower then computes 0 % and requests suspend through logind, which on this machine never resumes. `unbind-broken-battery.service` (opt-in) unbinds the ACPI battery so upower sees an AC-only machine. With a dead pack inserted, the BIOS also stops every boot at "The battery cannot be identified … Press F1", which blocks unattended reboots; remove the pack for boot-loop testing.

## 4. Keyboard backlight

The firmware switches the keyboard and touchpad-strip lights off together with the panel and never switches them back on, while `/sys/class/leds/dell::kbd_backlight/brightness` keeps reading the old level. Its `stop_timeout` accepts only `1m`, `5m` and `15m`; any other value, including `0s`, falls back to `0s`, which switched the light off. `kbd-backlight-keeper` sets `15m` and the full level after boot, and re-applies them when the panel brightness changes (KDE fades it on blank and wake) or on input after a minute idle, twice (+2 s, +8 s), because a write made while the panel is still waking is ignored. Every write is a Dell SMBIOS (SMM) call, so nothing is written during boot.

## 5. Wi-Fi and suspend

The Broadcom Wi-Fi card works properly only with `broadcom-wl-dkms` (`brcmsmac` managed about 15 kB/s). Suspend is masked: resume never returns.

## 6. Diagnostics and firmware

Dell's pre-boot assessment (PSA, build 4124) passes memory and disk and reports `2000-0411 "Cables – Clock generator not detected"`. The PCH SMBus is healthy (both memory SPD EEPROMs at `0x50` and `0x52` answer; nothing answers at the usual clock-generator address `0x69`), and the machine clocks normally, so the code is treated as benign.

The BIOS, SMM handlers, EC firmware and CPU microcode are closed. The ACPI tables decompile to near-source with `iasl` (that is where the backlight SMI path was found), and the GPU's AtomBIOS is interpreted bytecode that can be disassembled. Flashing anything was excluded throughout.
