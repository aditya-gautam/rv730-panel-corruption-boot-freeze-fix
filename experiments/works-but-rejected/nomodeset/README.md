# nomodeset (no radeon kernel modesetting)

**Verdict: REJECTED.** It removes the display corruption, but only by giving up the radeon driver's modesetting.

## What we thought
The corruption appears only once radeon KMS programs the replacement LVDS panel, so the firmware's own mode should be clean.

## What we did
Kernel cmdline `nomodeset` (or `radeon.modeset=0`) on Ubuntu and Arch.

## Result
Clean picture, but at the 1024x768 fallback resolution instead of the panel's native 1366x768, with no GPU acceleration. It was also the recovery path when other display experiments (for example `drm.edid_firmware=`) failed to boot.

## Why it was rejected / what it taught us
It confirmed that the fault is in how radeon KMS sets up the LVDS link, not in the panel or the cable (HDMI and Windows were also clean). The real fix turns off LVDS spread spectrum in the driver and keeps full KMS.

## Date
Before July 2026 (exact date not recorded).
