# Display corruption: approaches that did not work

**Verdicts: REFUTED** (DC-2 to DC-5, DC-7 in `docs/experiments.md`) and **REJECTED** (DC-6). The fix that worked is turning LVDS spread spectrum off.

## What we thought
After a lid swap (original 1920x1080 dual-link 8 bpc panel replaced by a 1366x768 single-link 6 bpc panel, encoder route `LCD1: INTERNAL_UNIPHY2`), Linux radeon showed coloured noise and striations on every distro tried; Windows 10, HDMI and `nomodeset` (1024x768) were clean. So the driver was programming the panel link in a way Windows does not.

## What we did, and the result of each
- **lcd_misc bits** (DUAL / 888RGB / dither) patched in the driver: no effect. UNIPHY-routed LCDs take these from the VBIOS LVDS_Info inside `UNIPHYTransmitterControl`; only the legacy LVTM1 encoder path (`atombios_digital_setup`) reads `dig->lcd_misc`.
- **Sync polarity**: the VBIOS polarity bits are inverted relative to the EDID; XOR-toggling them changed the corruption pattern but did not remove it, and broke SSH.
- **`drm.edid_firmware=`**: boot loop on Ubuntu, recovered with `nomodeset`.
- **Colour depth**: the VBIOS already says 18-bit single-link, which is right for the panel.
- **Force the legacy LVDS encoder**: would need an edited VBIOS Object_Header and a reflash. Not attempted (brick risk).
- **Weaker spread spectrum**: the VBIOS PPLL_SS_Info entry id 1 asks for 1.4% centre-spread modulation of the LVDS pixel clock. Corruption at 1.40%, 1.00% and 0.50%; clean only at 0.00%.

## What it taught us
The new panel's input PLL cannot track any spread-spectrum modulation that was tuned for the original panel. The fix skips SS for LVDS entries (ids below 0xF0) in `radeon_atombios_get_ppll_ss_info()` and leaves DisplayPort (0xF1/0xF2) alone. Cost: slightly higher peak EMI. The stock module was later shown to freeze at boot as well, so this patch is not behind the boot freezes.

## Date
Before July 2026 (exact dates not recorded).
