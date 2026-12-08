# A/B with the old brcmsmac Wi-Fi driver

**Verdict: INCONCLUSIVE (not run).** Built and booted once; the 30-boot loop was cancelled as non-actionable.

## What we thought
The fast-timing freeze rate jumped between October and November, and the switch from brcmsmac to broadcom-wl happened in between. Booting the old driver would show whether `wl` matters.

## What we did
- `wifi-brcmsmac.service` (in this folder), gated by the cmdline token `wifi_brcmsmac`: before udev starts, writes `/run/modprobe.d/broadcom-wl-dkms.conf` (which overrides the package file that blacklists bcma/brcmsmac) so coldplug loads brcmsmac as before.
- T2b = T2 capture entry + `wifi_brcmsmac` (`grub-entry.cfg`). One boot, fine.

## Result
No loop was run.

## Why it was dropped / what it taught us
brcmsmac cannot be used with the current router (it managed 15 KB/s; `wl` gives about 50 Mbit/s), so a result either way would change nothing. Standing rule from this: test "same component, different timing or ordering" instead of "component removed" when the component cannot be removed. The ordering version is `../wifi-wl-late/`, which refuted the `wl` hypothesis.

## Date
2026-11-15.
