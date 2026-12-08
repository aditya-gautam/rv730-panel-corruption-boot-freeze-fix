#!/usr/bin/env python3
# Every boot recorded in the journal since the run started must either be counted in the loop log or be
# reported here as FROZEN (record never reached a counted greeter). Appends new FROZEN lines to the log.
import json, subprocess, sys
D = "/var/lib/bootloop"
start = int(open(f"{D}/run_start_usec").read())
log = open(f"{D}/log").read()
cur = open("/proc/sys/kernel/random/boot_id").read().strip().replace("-", "")
boots = json.loads(subprocess.run(["journalctl", "--list-boots", "-o", "json", "--no-pager"],
                                  capture_output=True, text=True).stdout)
out = []
for b in boots:
    bid = b["boot_id"]
    if b["first_entry"] < start or bid == cur:
        continue
    dashed = f"{bid[:8]}-{bid[8:12]}-{bid[12:16]}-{bid[16:20]}-{bid[20:]}"
    if f"boot={dashed}" in log or f"FROZEN boot={bid}" in log:
        continue
    dur = (b["last_entry"] - b["first_entry"]) / 1e6
    last = subprocess.run(["journalctl", "-b", bid, "-n", "1", "-o", "cat", "--no-pager"],
                          capture_output=True, text=True).stdout.strip()[:120]
    out.append(f"FROZEN boot={bid} record_len={dur:.1f}s last=\"{last}\"")
with open(f"{D}/log", "a") as f:
    for l in out:
        f.write(l + "\n")
print(len(out))
