#!/usr/bin/env python3
"""boots.py - the statistics used for every boot-loop verdict in this repo (pure Python, no deps).

  boots.py bound OK FROZEN          95% upper bound on the per-boot freeze rate (exact, Clopper-Pearson)
  boots.py fisher A_FROZEN A_N B_FROZEN B_N
                                    two-sided Fisher exact test: is run A's freeze rate different from B's?
  boots.py plan RATE [CONF]         how many clean boots in a row are needed to show the rate is below RATE

Why 30 boots: before the fixes this machine froze on roughly 10-40% of boots. If the true rate were
still 10%, 30 clean boots in a row would happen with probability 0.9^30 = 0.042 < 0.05, so a 30/30
run rejects "still >= 10%" at the 5% level. It does NOT prove 0%: 0/30 still allows up to ~9.5%.
Pool runs of the identical configuration to tighten it (0/120 -> <= 2.5%).
"""
import sys
from math import comb


def upper_bound(k, n, conf=0.95):
    """Exact one-sided upper bound on p after k events in n trials (bisection on the binomial CDF)."""
    lo, hi = k / n, 1.0
    for _ in range(100):
        mid = (lo + hi) / 2
        cdf = sum(comb(n, i) * mid**i * (1 - mid) ** (n - i) for i in range(k + 1))
        lo, hi = (mid, hi) if cdf > 1 - conf else (lo, mid)
    return hi


def fisher(a, n1, b, n2):
    """Two-sided Fisher exact p for a/n1 vs b/n2 (sum of tables no more likely than the observed one)."""
    tot, k = n1 + n2, a + b
    def p(x):
        return comb(n1, x) * comb(n2, k - x) / comb(tot, k)
    obs = p(a)
    return min(1.0, sum(p(x) for x in range(max(0, k - n2), min(k, n1) + 1) if p(x) <= obs * (1 + 1e-9)))


def main(argv):
    if len(argv) >= 3 and argv[0] == "bound":
        ok, fr = int(argv[1]), int(argv[2]); n = ok + fr
        print(f"{fr}/{n} frozen: observed {fr/n:.1%}, 95% upper bound {upper_bound(fr, n):.1%}")
    elif len(argv) == 5 and argv[0] == "fisher":
        a, n1, b, n2 = map(int, argv[1:])
        print(f"{a}/{n1} vs {b}/{n2}: two-sided Fisher p = {fisher(a, n1, b, n2):.4f}")
    elif len(argv) >= 2 and argv[0] == "plan":
        r = float(argv[1]); c = float(argv[2]) if len(argv) > 2 else 0.95; n = 1
        while (1 - r) ** n > 1 - c: n += 1
        print(f"{n} clean boots in a row show the rate is below {r:.0%} with {c:.0%} confidence")
    else:
        print(__doc__); return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
