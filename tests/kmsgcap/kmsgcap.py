#!/usr/bin/python3
# Hard-hang capture: Ubuntu freezes hard-hang (no warm reset), so RAM-based capture is lost and
# the journal only holds what was synced (~5 s). This streams every kernel message to disk with O_DSYNC, plus a
# 250 ms heartbeat (uptime + PCIe bwctrl count), so the frozen boot's last ~0.25 s of life is on disk.
# Stops at 150 s uptime. Output: /var/lib/bootloop/kmsgcap/<stamp>-<boot>.txt
import os, time, threading
D = "/var/lib/bootloop/kmsgcap"; os.makedirs(D, exist_ok=True)
boot = open("/proc/sys/kernel/random/boot_id").read()[:8]
fd = os.open(f"{D}/{time.strftime('%Y%m%d-%H%M%S')}-{boot}.txt", os.O_WRONLY | os.O_CREAT | os.O_APPEND | os.O_DSYNC, 0o644)
lk = threading.Lock()
def w(s):
    with lk: os.write(fd, s.encode(errors="replace"))
def up(): return float(open("/proc/uptime").read().split()[0])
def bw():
    for l in open("/proc/interrupts"):
        if "bwctrl" in l: return sum(int(x) for x in l.split()[1:9] if x.isdigit())
    return -1
def hb():
    while up() < 150:
        w(f"HB {up():.2f} bwctrl={bw()}\n"); time.sleep(0.25)
    os._exit(0)
threading.Thread(target=hb, daemon=True).start()
k = os.open("/dev/kmsg", os.O_RDONLY)
while True:
    try: r = os.read(k, 8192).decode(errors="replace")
    except BrokenPipeError: continue
    w("K " + r.split("\n")[0] + "\n")
