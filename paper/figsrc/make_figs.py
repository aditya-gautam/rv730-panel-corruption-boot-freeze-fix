#!/usr/bin/env python3
"""Figures for the technical report and the README (monochrome; vector PDF for LaTeX, PNG for GitHub).

  python3 figsrc/make_figs.py        (run from paper/; reads data/*.csv, writes figs/*.pdf)
"""
import csv, os, statistics as st
from math import comb
import matplotlib
matplotlib.use("pdf")
import matplotlib.pyplot as plt

plt.rcParams.update({
    "font.family": "serif", "font.serif": ["Latin Modern Roman", "CMU Serif", "Computer Modern Roman", "DejaVu Serif"],
    "mathtext.fontset": "cm", "font.size": 7, "xtick.labelsize": 6.5, "ytick.labelsize": 6.5, "axes.labelsize": 7, "axes.linewidth": 0.6, "xtick.major.width": 0.6,
    "ytick.major.width": 0.6, "axes.spines.top": False, "axes.spines.right": False, "pdf.fonttype": 42,
})
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
os.makedirs(os.path.join(ROOT, "figs"), exist_ok=True)


def binom_cdf(x, n, p):
    """P(X <= x) for X ~ Binomial(n, p)."""
    return sum(comb(n, i) * p**i * (1 - p) ** (n - i) for i in range(x + 1))


def bisect(f, lo=0.0, hi=1.0, steps=80):
    """Root of a function that is decreasing on [lo, hi]."""
    for _ in range(steps):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if f(mid) > 0 else (lo, mid)
    return (lo + hi) / 2


def clopper_pearson(k, n, alpha=0.05):
    """Exact two-sided (1 - alpha) interval for a binomial proportion after k events in n trials.

    The lower limit solves P(X >= k | p) = alpha/2 and the upper limit solves P(X <= k | p) = alpha/2.
    """
    lower = 0.0 if k == 0 else bisect(lambda p: alpha / 2 - (1 - binom_cdf(k - 1, n, p)))
    upper = 1.0 if k == n else bisect(lambda p: binom_cdf(k, n, p) - alpha / 2)
    return lower, upper


def fig_rates():
    import textwrap
    rows = list(csv.DictReader(open(os.path.join(ROOT, "data", "runs.csv"))))
    fig, ax = plt.subplots(figsize=(3.35, 4.1))
    step = 1.35                                   # vertical spacing between configurations
    ys = []
    for i, r in enumerate(reversed(rows)):
        y = i * step; ys.append(y)
        k, n = int(r["frozen"]), int(r["total"])
        lo, hi = clopper_pearson(k, n)
        filled = r["group"] == "fixed"
        ax.plot([100 * lo, 100 * hi], [y, y], color="black", lw=0.9)
        ax.plot(100 * k / n, y, marker="o", ms=4, mfc="black" if filled else "white", mec="black", mew=0.9)
        ax.text(101.5, y, f"{100 * k / n:.0f} % (n = {n})", va="center", ha="left", fontsize=6.5)
    labels = []
    for r in reversed(rows):
        text = r["label"] + ("" if r["timing"] == "fast" else ", slow timing")
        labels.append(r["id"].rstrip("r") + ": " + "\n".join(textwrap.wrap(text, 20)))
    ax.set_yticks(ys); ax.set_yticklabels(labels, fontsize=6.5, linespacing=1.15)
    ax.set_ylim(-0.8, ys[-1] + 0.9)
    ax.set_xlim(0, 100); ax.set_xticks([0, 20, 40, 60, 80, 100])
    ax.set_xlabel("per-boot freeze rate (%)")
    ax.tick_params(axis="y", length=0)
    ax.axvline(10, color="0.55", lw=0.6, ls=(0, (2, 2)))
    ax.text(11, ys[-1] + 0.55, "10 %", fontsize=6, color="0.35")
    fig.subplots_adjust(left=0.40, right=0.79, top=0.98, bottom=0.09)
    for ext in ("pdf", "png"):
        fig.savefig(os.path.join(ROOT, "figs", f"freeze_rates.{ext}"), dpi=300)
    plt.close(fig)


def fig_timeline():
    rows = list(csv.DictReader(open(os.path.join(ROOT, "data", "boot_timings.csv"))))
    def med(run, key):
        return st.median(float(r[key]) for r in rows if r["run"] == run and r[key] not in ("", "None"))
    fig, ax = plt.subplots(figsize=(3.35, 2.0))
    ev = [("udev_trigger_done", "udev coldplug done", "|"), ("radeon_modprobe", "modprobe radeon", "v"),
          ("gen2_enabled", "DPM init / Gen2", "D"), ("radeon_done", "radeon ready", "s"), ("greeter_t", "login screen", "^")]
    for y, run, title in [(1, "C3r", "C3: link PM from DPM initialisation"), (0, "C6", "C6: link PM deferred")]:
        g, d = med(run, "greeter_t"), med(run, "gen2_enabled")
        start = d if run == "C3r" else g + 2.0
        ax.add_patch(plt.Rectangle((start, y - 0.18), 9.2, 0.36, facecolor="0.85", edgecolor="0.4", lw=0.5, hatch="////"))
        for key, name, m in ev:
            ax.plot(med(run, key), y, marker=m, ms=4, color="black", mfc="white" if m in "vs^" else "black", mew=0.8)
        ax.text(5.6, y + 0.27, title, fontsize=6.5, ha="left")
    ax.set_yticks([]); ax.set_ylim(-0.45, 1.65); ax.set_xlim(5.5, 27)
    ax.set_xlabel("seconds since kernel start (median of 30 clean boots)")
    handles = [plt.Line2D([], [], ls="", marker=m, color="black", mfc="white" if m in "vs^" else "black", ms=4, label=n) for _, n, m in ev]
    handles.append(plt.Rectangle((0, 0), 1, 1, facecolor="0.85", edgecolor="0.4", hatch="////", lw=0.5, label="PCIe link renegotiation"))
    fig.legend(handles=handles, fontsize=5.6, frameon=False, ncol=3, loc="lower center", bbox_to_anchor=(0.5, 0.0))
    ax.spines["left"].set_visible(False)
    fig.subplots_adjust(left=0.03, right=0.98, top=0.97, bottom=0.42)
    for ext in ("pdf", "png"):
        fig.savefig(os.path.join(ROOT, "figs", f"boot_timeline.{ext}"), dpi=300)
    plt.close(fig)


if __name__ == "__main__":
    fig_rates(); fig_timeline(); print("figs/freeze_rates.{pdf,png} figs/boot_timeline.{pdf,png}")
