#!/usr/bin/env python3
"""radeon-lvds-ssfix: DEFER (not disable) the GPU's PCIe link power management until after boot.

Why (flight recorder, configurations C3-C5 of the report):
  * With DPM on, the GPU link renegotiates speed/width 234-438 times per boot ("PCIe bwctrl" interrupts),
    starting at "dpm initialized". 3 of 4 C3 freezes came 9-47 ms after such a change.
  * radeon.dpm=0 stopped the renegotiations (7 per boot) and those freezes (C4, C5 30/30), but it also kills
    DPM's clock/voltage scaling: about 5x the GPU idle power (220 MHz/0.90 V -> 675 MHz/1.20 V), +10 C GPU.
  * June history: DPM on with radeon.aspm=0 (+pcie_gen2=0) was stable, so the dangerous part is DPM's LINK
    features, not its clock scaling.
This patch keeps DPM (clock/voltage scaling, thermal) fully on from init. With radeon.defer_linkpm=1 it only holds
back the three link features until user space says the boot display is up:
  - GPU-side ASPM L0s / L1 inactivity timers and PLL power-down in L1 (rv770_dpm_setup_asic);
  - DPM dynamic PCIe gen2 speed switching (rv770_dpm_enable).
Writing 1 to /sys/module/radeon/parameters/linkpm_now (radeon-linkpm-late.service, after the greeter connects)
applies exactly the stock programming, under rdev->pm.mutex. After that the behaviour is the same as stock.
Default defer_linkpm=0 = stock behaviour. Idempotent; exit 0 = applied/already, 1 = anchor missing.
"""
import os, sys

REL = "drivers/gpu/drm/radeon/rv770_dpm.c"
MARK = "radeon-lvds-ssfix: linkpm-defer"

# helper + params: inserted just before rv770_dpm_setup_asic(), where every function it calls is already defined
A0_OLD = "void rv770_dpm_setup_asic(struct radeon_device *rdev)\n{\n"
A0_ADD = (
    "/* " + MARK + ": hold GPU link power management back during boot, apply it later on request */\n"
    "static struct radeon_device *fr_linkpm_rdev;\n"
    "static bool fr_linkpm_pending;\n"
    "static int fr_linkpm_now_set(const char *val, const struct kernel_param *kp)\n"
    "{\n"
    "\tstruct radeon_device *rdev = fr_linkpm_rdev;\n"
    "\tstruct rv7xx_power_info *pi;\n"
    "\tbool v;\n"
    "\tint r = kstrtobool(val, &v);\n"
    "\n"
    "\tif (r)\n\t\treturn r;\n"
    "\tif (!v || !rdev || !fr_linkpm_pending)\n\t\treturn 0;\n"
    "\tpi = rv770_get_pi(rdev);\n"
    "\tmutex_lock(&rdev->pm.mutex);\n"
    "\tif (radeon_aspm != 0) {\n"
    "\t\tif (rdev->pm.dpm.platform_caps & ATOM_PP_PLATFORM_CAP_ASPM_L0s)\n\t\t\trv770_enable_l0s(rdev);\n"
    "\t\tif (rdev->pm.dpm.platform_caps & ATOM_PP_PLATFORM_CAP_ASPM_L1)\n\t\t\trv770_enable_l1(rdev);\n"
    "\t\tif (rdev->pm.dpm.platform_caps & ATOM_PP_PLATFORM_CAP_TURNOFFPLL_ASPML1)\n\t\t\trv770_enable_pll_sleep_in_l1(rdev);\n"
    "\t}\n"
    "\tif (pi->dynamic_pcie_gen2)\n\t\trv770_enable_dynamic_pcie_gen2(rdev, true);\n"
    "\tfr_linkpm_pending = false;\n"
    "\tmutex_unlock(&rdev->pm.mutex);\n"
    "\tDRM_INFO(\"radeon-lvds-ssfix: deferred link power management now enabled\\n\");\n"
    "\treturn 0;\n"
    "}\n"
    "static int fr_linkpm_now_get(char *buf, const struct kernel_param *kp)\n"
    "{\n\treturn sysfs_emit(buf, \"%d\\n\", fr_linkpm_pending ? 0 : 1);\n}\n"
    "static const struct kernel_param_ops fr_linkpm_now_ops = { .set = fr_linkpm_now_set, .get = fr_linkpm_now_get };\n"
    "module_param_cb(linkpm_now, &fr_linkpm_now_ops, NULL, 0644);\n"
    "MODULE_PARM_DESC(linkpm_now, \"write 1 to apply deferred GPU link power management (reads 1 once applied)\");\n"
    "\n"
)

AT_OLD = "#include <linux/seq_file.h>\n"
AT_ADD = ("\n/* " + MARK + ": declared at the top because rv770_dpm_enable() uses it */\n"
           "static bool defer_linkpm;\n"
           "module_param(defer_linkpm, bool, 0444);\n"
           "MODULE_PARM_DESC(defer_linkpm, \"hold GPU-side ASPM (L0s/L1/PLL-off-in-L1) and DPM dynamic PCIe gen2 off at init; enable via linkpm_now=1\");\n"
          )

A1_OLD = "\tif (radeon_aspm != 0) {\n\t\tif (rdev->pm.dpm.platform_caps & ATOM_PP_PLATFORM_CAP_ASPM_L0s)\n"
A1_NEW = ("\tif (defer_linkpm) {\t/* " + MARK + ": applied later via linkpm_now */\n"
          "\t\tfr_linkpm_rdev = rdev;\n\t\tfr_linkpm_pending = true;\n"
          "\t} else if (radeon_aspm != 0) {\n\t\tif (rdev->pm.dpm.platform_caps & ATOM_PP_PLATFORM_CAP_ASPM_L0s)\n")

A2_OLD = "\tif (pi->dynamic_pcie_gen2)\n\t\trv770_enable_dynamic_pcie_gen2(rdev, true);\n\n\tret = rv770_upload_firmware(rdev);\n"
A2_NEW = ("\tif (pi->dynamic_pcie_gen2 && !defer_linkpm)\t/* " + MARK + " */\n"
          "\t\trv770_enable_dynamic_pcie_gen2(rdev, true);\n\n\tret = rv770_upload_firmware(rdev);\n")


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    p = os.path.join(root, REL)
    s = open(p).read()
    if MARK in s:
        print("[linkpm-defer] already applied"); return 0
    for old in (AT_OLD, A0_OLD, A1_OLD, A2_OLD):
        n = s.count(old)
        if n != 1:
            print("[linkpm-defer] ERROR: anchor found %d times (expected 1): %r" % (n, old[:60]), file=sys.stderr)
            return 1
    # patch the original call sites FIRST: the helper inserted by A0 contains a copy of A1's text
    s = s.replace(A1_OLD, A1_NEW, 1).replace(A2_OLD, A2_NEW, 1)
    s = s.replace(A0_OLD, A0_ADD + A0_OLD, 1)
    s = s.replace(AT_OLD, AT_OLD + AT_ADD, 1)
    open(p, "w").write(s)
    print("[linkpm-defer] applied to", REL)
    return 0


if __name__ == "__main__":
    sys.exit(main())
