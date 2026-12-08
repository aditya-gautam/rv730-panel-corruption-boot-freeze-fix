#!/usr/bin/env python3
"""radeon-lvds-ssfix: give the native radeon backlight device a real parent.

Finding 2026-12-01: with acpi_backlight=native (which cut fast-timing boot freezes from 42% to 12%,
T2G), radeon registers "radeon_bl0" from radeon_atom_backlight_init() with
parent = drm_connector->kdev. That runs during encoder init, BEFORE the connector is registered in
sysfs, so kdev is NULL and the device lands in /sys/devices/virtual/backlight/radeon_bl0.

Consequences of the parentless device:
  * systemd's udev rule (IMPORT{builtin}="path_id") fails, so the device never gets TAG systemd and
    systemd-backlight never saves or restores it;
  * the KDE Wayland login stalls ~40 s before kwin starts and ~2 min until plasmashell, against ~2 s
    and ~11 s with the ACPI backlight. The ACPI backlight hangs off the GPU's PCI device.

Fix: fall back to the GPU's own struct device (dev->dev = PCI 0000:02:00.0) when the connector kdev
does not exist yet. That is the same sysfs placement acpi_video0 has. Only the ATOM path is patched,
because this GPU (RV730) uses it; the legacy-encoder path is for pre-AtomBIOS radeons.

Idempotent; exit 0 = applied/already applied, 1 = anchor missing.
"""
import os, sys

REL = "drivers/gpu/drm/radeon/atombios_encoders.c"
MARK = "radeon-lvds-ssfix: bl-parent"
OLD = "\tbd = backlight_device_register(bl_name, drm_connector->kdev,\n"
NEW = ("\t/* " + MARK + ": connector kdev is still NULL here (connector not yet in sysfs);\n"
       "\t * fall back to the GPU's PCI device so the backlight is not a parentless virtual device */\n"
       "\tbd = backlight_device_register(bl_name, drm_connector->kdev ? drm_connector->kdev : dev->dev,\n")


def main(root):
    p = os.path.join(root, REL)
    s = open(p).read()
    if MARK in s:
        print("[bl-parent] already applied")
        return 0
    if s.count(OLD) != 1:
        print("[bl-parent] anchor not found exactly once (found %d)" % s.count(OLD), file=sys.stderr)
        return 1
    open(p, "w").write(s.replace(OLD, NEW))
    print("[bl-parent] applied")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "."))
