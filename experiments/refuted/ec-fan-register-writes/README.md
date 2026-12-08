# Take fan control from the OS or the EC registers

**Verdict: REFUTED** for OS PWM writes, EC RAM writes and an EC reset. (What worked instead: Dell SMM calls, see the table in `docs/experiments.md`, FAN-5.)

## What we thought
The fan ran at about 4900 rpm (EC fan level 0xFF) from power-on. The OS side reports `fan1_max` = `fan1_target` = 4200, `pwm1` = 255. Either the OS could ask for less through `dell_smm_hwmon`, or the EC fan fields could be written directly.

## What we did
- `dell_smm_hwmon`: wrote `pwm1=128` and `pwm1_enable=2`.
- `ec_sys write_support=1`: wrote EC RAM fields FLVL (0x63), FATO, FTST, TCTL, FCNT, DAC1, DAC2.
- EC reset: AC adapter and battery out, hold the power button.
- Read the decompiled DSDT: the ACPI fan `_ON`/`_OFF` methods are empty and the fan power resources only set ACPI variables, so the EC alone drives the fan.

## Result
- PWM writes ignored; the values did not even stick.
- FLVL is overwritten by the EC (status only); FATO, FTST, TCTL, DAC1, DAC2 had no effect; FCNT is reasserted by the EC; CTL1 is a live counter.
- After the EC reset the fan was still at maximum.

## Why it failed / what it taught us
Without the BIOS releasing fan control, the EC overrides everything the OS writes. On this A13 BIOS the Dell SMM commands 0x34a3 (BIOS fan control off), 0x01a3 (set fan state 0/1/2) and 0x35a3 (back to auto) are accepted, even though `dell-smm-hwmon` does not allowlist the model. EC RAM writes are volatile but risky (a wrong bit could stop the fan or upset charging), so they are not part of any fix. No BIOS or EC flashing was attempted (brick risk).

## Date
2026-11-14 to 2026-12-06.
