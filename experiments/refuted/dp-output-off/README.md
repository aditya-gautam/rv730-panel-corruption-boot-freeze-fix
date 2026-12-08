# Disable the empty DisplayPort output (video=DP-1:d)

**Verdict: REFUTED** (fast timing, 1/2 frozen, fail-fast).

## What we thought
`drm.debug` captures (diag kernel, fast timing, native backlight) showed freezes while radeon probed the empty DP-1 port: after 0, 68 and 85 failed `dp_aux_ch flags not zero` transactions. Good boots do about 294 failed AUX transactions per boot. Telling DRM to ignore the connector should stop the barrage.

## What we did
- The diag capture config (6.18.51-diag, `console=pstore`, `drm.debug=0x06`, `mem=17152M`, `acpi_backlight=native`) plus `video=DP-1:d` on the cmdline. The other tokens of this run are not recorded beyond that.
- Fail-fast loop.

## Result
Boot 1 clean, boot 2 froze. The capture died in the first full LVDS modeset (`drm_crtc_helper_set_mode` crtc-0 1366x768), after DP-1 had been skipped.

## Why it failed / what it taught us
Disabling the connector moved the death to the next AtomBIOS display step instead of removing it. The real fix was in the driver: with the DKMS HPD patch (HPD low on a native DP port → disconnected, no AUX; EDID only when connected), the AUX failures went to 0 and the same stress run froze 1/21 instead of 4/19. The remaining deaths at LVDS panel steps were later explained by the DPM link and touchpad classes.

## Date
2026-10-04.
