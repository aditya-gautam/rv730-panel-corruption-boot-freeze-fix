#!/usr/bin/env python3
"""fr_analyze.py (2026-12-02): death report for one flight-recorder trace (persistent ftrace text).
usage: python3 -I fr_analyze.py <trace.txt> [--tail N]
Prints: which boot wrote it, per-CPU last sign of life, AtomBIOS tables still open (AT> without AT<) and
delays in progress (AD+ without AD-) per CPU, the SMI counter around the end, the last kernel messages,
and the last N events overall with times relative to the end of the trace."""
import re, sys
from collections import defaultdict

LINE = re.compile(r"^\s*(?P<task>.+?)-(?P<pid>\d+)\s+\[(?P<cpu>\d+)\]\s+\S+\s+(?P<ts>\d+\.\d+):\s+(?P<ev>[^:]+):\s?(?P<body>.*)$")
SMI = re.compile(r"smi=(\d+)")

def main():
    path = sys.argv[1]
    ntail = int(sys.argv[sys.argv.index("--tail") + 1]) if "--tail" in sys.argv else 40
    ev = []
    for l in open(path, errors="replace"):
        if l.startswith("#"):
            continue
        m = LINE.match(l.rstrip("\n"))
        if m:
            d = m.groupdict(); d["ts"] = float(d["ts"]); d["cpu"] = int(d["cpu"]); ev.append(d)
    if not ev:
        print("no events"); return
    ev.sort(key=lambda e: e["ts"])
    end = ev[-1]["ts"]
    boot = next((e["body"].split()[-1] for e in ev if "trace-arm: armed" in e["body"]), "?")
    print(f"trace {path}\n  written by boot {boot}; {len(ev)} events; span {ev[0]['ts']:.3f} .. {end:.3f} s")

    last = {}; open_tab = defaultdict(list); open_delay = {}
    smis = []
    for e in ev:
        last[e["cpu"]] = e
        b = e["body"]
        if "AT> " in b:
            open_tab[e["cpu"]].append((b.split("AT> ")[1].split()[0], e["ts"]))
        elif "AT< " in b and open_tab[e["cpu"]]:
            open_tab[e["cpu"]].pop()
        elif "AD+ " in b:
            open_delay[e["cpu"]] = (b.split("AD+ ")[1].split()[0], e["ts"])
        elif "AD- " in b:
            open_delay.pop(e["cpu"], None)
        s = SMI.search(b)
        if s:
            smis.append((e["ts"], int(s.group(1)), e["cpu"]))

    print("\nper-CPU last sign of life (s before end):")
    for c in sorted(last):
        e = last[c]
        print(f"  cpu{c}: -{end - e['ts']:.4f}  {e['task'][-16:]:>16}  {e['ev'][:22]:22} {e['body'][:70]}")

    print("\nAtomBIOS still in progress at the end (per CPU):")
    any_open = False
    for c in sorted(set(open_tab) | set(open_delay)):
        if open_tab.get(c) or c in open_delay:
            any_open = True
            tabs = " > ".join(f"{t}@{end - ts:.4f}s" for t, ts in open_tab.get(c, []))
            dl = open_delay.get(c)
            print(f"  cpu{c}: open tables [{tabs}]" + (f"; delay {dl[0]} started -{end - dl[1]:.4f}s" if dl else ""))
    if not any_open:
        print("  none (no table or delay left open)")

    if smis:
        print("\nSMI counter (MSR 0x34) in the last breadcrumbs:")
        for ts, v, c in smis[-8:]:
            print(f"  -{end - ts:.4f}s cpu{c} smi={v}")
        first = smis[0][1]
        print(f"  total SMIs during radeon AtomBIOS work: {smis[-1][1] - first} (from {first} to {smis[-1][1]})")

    print("\nlast kernel messages:")
    for e in [e for e in ev if e["ev"] == "console"][-12:]:
        print(f"  -{end - e['ts']:.4f}s cpu{e['cpu']} {e['body'][:110]}")

    print(f"\nlast {ntail} events overall:")
    for e in ev[-ntail:]:
        print(f"  -{end - e['ts']:.4f}s cpu{e['cpu']} {e['task'][-14:]:>14} {e['ev'][:20]:20} {e['body'][:80]}")

if __name__ == "__main__":
    main()
