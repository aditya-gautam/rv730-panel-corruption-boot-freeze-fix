#!/usr/bin/env python3
"""radeon-lvds-ssfix: optional settle time around AtomBIOS table execution (test knobs, default OFF).

Finding 2026-11-14/15 (netconsole captures, fast-timing boot loops): boot freezes die inside radeon's
AtomBIOS display steps (LVDS encoder DPMS off at display takeover, first modeset PLL programming,
unused-encoder DPMS off, Gen2 link speed-up). The freeze rate tracks how FAST radeon's own steps run:
cheap logging 42%, netconsole logging 32%, slow pstore logging (Oct) ~5%. Hypothesis: the next
AtomBIOS step touches the GPU before the previous one has settled in hardware.

Knobs (module params, /sys/module/radeon/parameters/, writable at runtime):
  radeon.atom_settle_us=N    sleep N us after every TOP-LEVEL table (atom_execute_table*), default 0
  radeon.atom_delay_scale=K  multiply the BIOS's own in-table DELAY opcodes by K, default 1
  radeon.atom_calls          read-only count of top-level table executions (cost accounting)
Both defaults are no-ops, so the daily boot is unchanged until a knob is set on the cmdline.
Idempotent; exit 0 = applied/already applied, 1 = anchor missing.
"""
import os, sys

REL = "drivers/gpu/drm/radeon/atom.c"
MARK = "radeon-lvds-ssfix: atom-settle"

PARAMS = (
    "\n/* " + MARK + ": test knobs, both default to no-op */\n"
    "static unsigned int atom_settle_us;\n"
    "module_param(atom_settle_us, uint, 0644);\n"
    "MODULE_PARM_DESC(atom_settle_us, \"sleep this many us after every top-level AtomBIOS table (0 = off)\");\n"
    "static unsigned int atom_delay_scale = 1;\n"
    "module_param(atom_delay_scale, uint, 0644);\n"
    "MODULE_PARM_DESC(atom_delay_scale, \"multiply AtomBIOS in-table DELAY opcodes by this (1 = off)\");\n"
    "static atomic_t atom_calls_cnt = ATOMIC_INIT(0);\n"
    "static int atom_calls_get(char *buf, const struct kernel_param *kp)\n"
    "{ return sysfs_emit(buf, \"%d\\n\", atomic_read(&atom_calls_cnt)); }\n"
    "static const struct kernel_param_ops atom_calls_ops = { .get = atom_calls_get };\n"
    "module_param_cb(atom_calls, &atom_calls_ops, NULL, 0444);\n"
)
A0_OLD = '#include "radeon.h"\n'

A1_OLD = ("\tunsigned count = U8((*ptr)++);\n"
          "\tSDEBUG(\"   count: %d\\n\", count);\n"
          "\tif (arg == ATOM_UNIT_MICROSEC)\n")
A1_NEW = ("\tunsigned count = U8((*ptr)++);\n"
          "\tSDEBUG(\"   count: %d\\n\", count);\n"
          "\tcount *= atom_delay_scale ? atom_delay_scale : 1;\t/* " + MARK + " */\n"
          "\tif (arg == ATOM_UNIT_MICROSEC)\n")

A2_OLD = ("\tr = atom_execute_table_locked(ctx, index, params, params_size);\n"
          "\tmutex_unlock(&ctx->mutex);\n"
          "\treturn r;\n")
A2_NEW = ("\tr = atom_execute_table_locked(ctx, index, params, params_size);\n"
          "\tmutex_unlock(&ctx->mutex);\n"
          "\tatomic_inc(&atom_calls_cnt);\n"
          "\tif (atom_settle_us)\t/* " + MARK + ": let the hardware settle before the next step */\n"
          "\t\tusleep_range(atom_settle_us, atom_settle_us + atom_settle_us / 4 + 10);\n"
          "\treturn r;\n")


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    path = os.path.join(root, REL)
    src = open(path).read()
    if MARK in src:
        print("[atom-settle] already applied"); return 0
    for old in (A0_OLD, A1_OLD, A2_OLD):
        n = src.count(old)
        if n != 1:
            print("[atom-settle] ERROR: anchor found %d times (expected 1) - refusing" % n, file=sys.stderr)
            return 1
    src = src.replace(A0_OLD, A0_OLD + PARAMS, 1).replace(A1_OLD, A1_NEW, 1).replace(A2_OLD, A2_NEW, 1)
    open(path, "w").write(src)
    print("[atom-settle] applied to", REL)
    return 0


if __name__ == "__main__":
    sys.exit(main())
