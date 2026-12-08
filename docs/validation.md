# Validation

**Result: the shipped configuration and its predecessors had 0 % freezes (n = 180) at the fast (worst-case) timing.** The 95 % upper bound on the per-boot freeze rate is 1.7 %. Before the fixes, the same timing froze on 4 of 34 boots (p ≈ 0.002, two-sided Fisher exact).

Method: [tests/README.md](../tests/README.md). Statistics: `tests/stats/boots.py`. Every other experiment: [experiments.md](experiments.md).

## The runs that matter

All at fast timing (`mem=17152M`), linux-lts 6.18.51, native backlight. C1–C6 also used `nokaslr`; C7, the shipped configuration, does not.

| Config | Run | Configuration | Clean | Frozen | Notes |
| --- | --- | --- | --- | --- | --- |
| C3 | R1 | native backlight, no DPM/touchpad fixes, flight recorder on | 30 | 4 | baseline at fast timing |
| C4 | R2 | C3 + `radeon.dpm=0`, recorder on | 30 | 2 | both remaining freezes were touchpad-class |
| C5 | R3 | C3 + `radeon.dpm=0` + touchpad gate, recorder on | 30 | 0 | |
| C5 | V2 | the same as the daily entry, no recorder | 30 | 0 | |
| C6 | R4 | DPM ON + `radeon.defer_linkpm=1` + touchpad gate, recorder on | 30 | 0 | DPM initialised 30/30; link PM applied after the greeter 30/30 |
| C6 | V3 | the same, no recorder, + forced display changes inside the post-login link burst | 30 | 0 | the link was renegotiating during the display changes in 29 of 30 boots (in the other it did not renegotiate) |
| **C7** | **V4** | **the shipped cmdline exactly** (C6 without `nokaslr`, KASLR on), + forced display changes | **30** | **0** | KASLR on in 30/30 boots; link renegotiating during the display changes in 28 of 30 |
| **C7** | **V5** | the same on a **clean reinstallation** (fixes installed from this repository, kernel 6.18.67), rebooted 30 times over SSH with no test software on the machine | **30** | **0** | display changes inside the link burst in 22 of 30 |

Configurations C1–C6 are defined in the report's Appendix A; the run IDs (R1–R4, V1–V3, T1–T3) are the internal names used in [experiments.md](experiments.md).

Pooled fixed runs (C5–C7, six runs): 0 % (n = 180), 95 % upper bound 1.7 %. The DPM-on runs (C6, C7): 0 % (n = 120), upper bound 2.5 %; the shipped C7 alone 0 % (n = 60).

Separately: about 2.5 h of interactive desktop use with link power management on, including screen blanking, lock and unlock, and video, gave no GPU ring/fence/lockup or PCIe AER errors (`scripts/verify.sh`).

## Earlier contrasts that set the method

| Comparison | Result | Meaning |
| --- | --- | --- |
| slow vs fast timing, before the backlight fix | 0/30 vs 24/74 (p = 0.0002) | the uncached RAM strip had been hiding the races; test at fast timing |
| firmware vs native backlight, fast timing | 42% vs 12% (22/52 vs 4/34; p ≈ 0.004) | the backlight class is real |
| stock Ubuntu at fast timing | 1 clean, 5 frozen (hard hangs) | Ubuntu was never immune; it only looked so at slow timing |

## What 30 boots can and cannot show

30 clean boots in a row would happen only 4% of the time if the true rate were 10% (0.9^30), so a 30/30 run rejects "10% or worse". It does not prove zero: 0/30 still allows up to 9.5%. That is why identical configurations were pooled, and why the residual risks are listed in [how-it-works.md](how-it-works.md#4-remaining-known-risks).
