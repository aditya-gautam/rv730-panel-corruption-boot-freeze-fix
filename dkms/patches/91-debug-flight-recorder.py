#!/usr/bin/env python3
"""radeon-lvds-ssfix: flight-recorder breadcrumbs inside AtomBIOS execution (default OFF).

Purpose (2026-12-02): tell the two leading residual-freeze mechanisms apart at the moment of death:
  M1  firmware (SMM/EC) activity during the LVDS panel power-sequencing tables -> SMI count jumps;
  M2  PCIe link power-state (ASPM L1 + PLL power-down) wake-up failing after an in-table delay -> the
      last breadcrumb is a delay end with no SMI change, and the other CPUs keep running for a while.
With radeon.atom_trace=1 every AtomBIOS table entry/exit (top-level and nested, with table index and
return code) and every in-table DELAY start/end is written with fr_log(), together with
MSR_SMI_COUNT (0x34, counts SMIs on Nehalem). The persistent ftrace instance
(trace_instance=boot_map^traceprintk^traceoff@trace) keeps it across the freeze reset.
Cost: one MSR read plus a ring-buffer write per event (~1 us). Default 0 = only an if() test.
Applies after 90-debug-atom-settle.py. Idempotent; exit 0 = applied/already, 1 = anchor missing.
"""
import os, sys

REL = "drivers/gpu/drm/radeon/atom.c"
MARK = "radeon-lvds-ssfix: flightrec"

A0_OLD = '#include "radeon.h"\n'
A0_ADD = (
    "\n/* " + MARK + ": AtomBIOS breadcrumbs for the persistent trace, default off */\n"
    "#include <asm/msr.h>\n#include <linux/trace.h>\n#include <linux/kernel.h>\n"
    "static bool atom_trace;\n"
    "module_param(atom_trace, bool, 0644);\n"
    "MODULE_PARM_DESC(atom_trace, \"trace_printk every AtomBIOS table entry/exit and DELAY with MSR_SMI_COUNT (0 = off)\");\n"
    "static inline unsigned long long fr_smi(void)\n"
    "{ u64 v = 0; if (rdmsrq_safe(MSR_SMI_COUNT, &v)) return ~0ULL; return v; }\n"
    "/* plain-text records: trace_printk stores a pointer to a format string inside this module, which is\n"
    " * at a different address after the reboot, so the previous boot's records would not decode */\n"
    "static __printf(1, 2) void fr_log(const char *fmt, ...)\n"
    "{ char b[96]; va_list a; va_start(a, fmt); vscnprintf(b, sizeof(b), fmt, a); va_end(a); __trace_puts(_THIS_IP_, b); }\n"
)

# table entry: right after the code pointer is computed
A1_OLD = "\tptr = base + ATOM_CT_CODE_PTR;\n"
A1_NEW = A1_OLD + "\tif (atom_trace)\t/* " + MARK + " */\n\t\tfr_log(\"AT> %d smi=%llu\\n\", index, fr_smi());\n"

# table exit (normal and abort paths both pass the free: label)
A2_OLD = "free:\n\tkfree(ectx.ws);\n\treturn ret;\n"
A2_NEW = ("free:\n\tif (atom_trace)\t/* " + MARK + " */\n"
          "\t\tfr_log(\"AT< %d r=%d smi=%llu\\n\", index, ret, fr_smi());\n"
          "\tkfree(ectx.ws);\n\treturn ret;\n")

# in-table DELAY start/end
A3_OLD = ("\tif (arg == ATOM_UNIT_MICROSEC)\n\t\tudelay(count);\n"
          "\telse if (!drm_can_sleep())\n\t\tmdelay(count);\n"
          "\telse\n\t\tmsleep(count);\n}\n")
A3_NEW = ("\tif (atom_trace)\t/* " + MARK + " */\n"
          "\t\tfr_log(\"AD+ %u%s smi=%llu\\n\", count, arg == ATOM_UNIT_MICROSEC ? \"us\" : \"ms\", fr_smi());\n"
          "\tif (arg == ATOM_UNIT_MICROSEC)\n\t\tudelay(count);\n"
          "\telse if (!drm_can_sleep())\n\t\tmdelay(count);\n"
          "\telse\n\t\tmsleep(count);\n"
          "\tif (atom_trace)\n\t\tfr_log(\"AD- smi=%llu\\n\", fr_smi());\n}\n")


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    p = os.path.join(root, REL)
    s = open(p).read()
    if MARK in s:
        print("[flightrec] already applied"); return 0
    for old in (A0_OLD, A1_OLD, A2_OLD, A3_OLD):
        n = s.count(old)
        if n != 1:
            print("[flightrec] ERROR: anchor found %d times (expected 1): %r" % (n, old[:50]), file=sys.stderr)
            return 1
    s = s.replace(A0_OLD, A0_OLD + A0_ADD, 1).replace(A1_OLD, A1_NEW, 1).replace(A2_OLD, A2_NEW, 1).replace(A3_OLD, A3_NEW, 1)
    open(p, "w").write(s)
    print("[flightrec] applied to", REL)
    return 0


if __name__ == "__main__":
    sys.exit(main())
