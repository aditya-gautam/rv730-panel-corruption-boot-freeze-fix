#!/usr/bin/env python3
"""radeon-lvds-ssfix: stop AUX traffic on an EMPTY DisplayPort connector.

Root cause found 2026-10-04 (pstore console captures, drm.debug): on every boot radeon_dp_detect()
probes the unused DP-1 connector with ~300 failing AUX/AtomBIOS transactions (sink-type query, DPCD
retries, EDID-over-AUX for audio) even though the HPD line says nothing is plugged in. Each failing
transaction carries a small chance of wedging this PM55/RV730 platform; all captured boot freezes died
inside that barrage.

Fix: if HPD is low on a native DP connector, report disconnected without touching AUX; and only fetch
the EDID when the connector is actually connected. Plugging a monitor in raises HPD, the hotplug
interrupt re-runs detect, and the normal path runs - DisplayPort keeps working.
Idempotent; exit 0 = applied/already applied, 1 = anchor missing.
"""
import os, sys

REL = "drivers/gpu/drm/radeon/radeon_connectors.c"
MARK = "radeon-lvds-ssfix: empty-DP-no-AUX"

A1_OLD = ("\t} else {\n"
          "\t\tradeon_dig_connector->dp_sink_type = radeon_dp_getsinktype(radeon_connector);\n"
          "\t\tif (radeon_hpd_sense(rdev, radeon_connector->hpd.hpd)) {\n")
A1_NEW = ("\t} else if (!radeon_hpd_sense(rdev, radeon_connector->hpd.hpd)) {\n"
          "\t\t/* " + MARK + ": HPD low = nothing plugged in. Report disconnected\n"
          "\t\t * WITHOUT any AUX traffic (sink-type query, DPCD retries); on this\n"
          "\t\t * PM55/RV730 the failing AUX barrage can wedge the platform at boot. */\n"
          "\t\tret = connector_status_disconnected;\n"
          "\t} else {\n"
          "\t\tradeon_dig_connector->dp_sink_type = radeon_dp_getsinktype(radeon_connector);\n"
          "\t\tif (radeon_hpd_sense(rdev, radeon_connector->hpd.hpd)) {\n")

A2_OLD = ("\tradeon_connector_update_scratch_regs(connector, ret);\n"
          "\n"
          "\tif ((radeon_audio != 0) && encoder) {\n"
          "\t\tradeon_connector_get_edid(connector);\n")
A2_NEW = ("\tradeon_connector_update_scratch_regs(connector, ret);\n"
          "\n"
          "\tif ((radeon_audio != 0) && encoder) {\n"
          "\t\t/* " + MARK + ": no EDID-over-AUX on a disconnected connector */\n"
          "\t\tif (ret == connector_status_connected)\n"
          "\t\t\tradeon_connector_get_edid(connector);\n")

def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    path = os.path.join(root, REL)
    src = open(path).read()
    if MARK in src:
        print("[dp-hpd] already applied"); return 0
    for old in (A1_OLD, A2_OLD):
        n = src.count(old)
        if n != 1:
            print("[dp-hpd] ERROR: anchor found %d times (expected 1) - refusing" % n, file=sys.stderr)
            return 1
    src = src.replace(A1_OLD, A1_NEW, 1).replace(A2_OLD, A2_NEW, 1)
    open(path, "w").write(src)
    print("[dp-hpd] applied to", REL)
    return 0

if __name__ == "__main__":
    sys.exit(main())
