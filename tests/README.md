# Tests and measurement tools

These are the tools that produced every number in [docs/experiments.md](../docs/experiments.md) and [docs/validation.md](../docs/validation.md). None of them is needed to *use* the fix. They are here so a result can be re-measured, or a new problem diagnosed, without starting from scratch.

| Folder | What it measures | Perturbs boot? |
| --- | --- | --- |
| [bootloop/](bootloop/) | freeze rate: unattended reboot loop, counts clean boots, detects frozen ones | no (runs after the login screen) |
| [bootloop/modeset-stress.*](bootloop/) | forces display mode changes inside the post-login PCIe link-PM burst | only when armed |
| [flight-recorder/](flight-recorder/) | what every CPU was doing in the last moments before a freeze that warm-resets | slightly (about 1 µs per event) |
| [kmsgcap/](kmsgcap/) | last 0.25 s before a HARD hang (no reset, RAM lost): kernel log written to disk synchronously | yes: extra disk writes during boot |
| [cooling/](cooling/) | cooling characterisation: 1 Hz temperature/EC logger, stepped CPU load, safety guard | thermlog reads the EC every second: never run it during a boot-freeze test |
| [stats/boots.py](stats/boots.py) | the statistics: upper bounds, Fisher exact tests, boots needed | no |

## The pass rule

30 clean boots in a row at the configuration under test, 0 freezes. `python3 stats/boots.py plan 0.10` explains why 30: if the real rate were 10%, 30 clean boots in a row would happen only 4% of the time. 0/30 still allows up to 9.5% (`boots.py bound 30 0`), so identical runs are pooled: the shipped configuration is at 0/120, a 95% upper bound of 2.5%.

## bootloop/

The harness boots the GRUB default entry repeatedly. Each boot it waits for the SDDM greeter, waits `dwell` s more, never reboots before `minup` s of uptime, checks that the test condition really held (radeon loaded after udev, native backlight present, amdgpu absent), records the boot, and reboots. Every journal boot since the run started that has no record is written as `FROZEN` by `bootloop-checkfrozen.py`. Freezes on this machine warm-reset by themselves after 20-40 s, so a run continues unattended.

Arming (as root):

```sh
install -m 755 bootloop.sh bootloop-checkfrozen.py /usr/local/sbin/
install -m 644 bootloop.service /etc/systemd/system/ && systemctl daemon-reload && systemctl enable bootloop.service
D=/var/lib/bootloop; mkdir -p $D
grub-editenv list | sed -n 's/^saved_entry=//p' > $D/home_entry   # entry to restore at the end
echo 30 > $D/cap; echo 0 > $D/count; echo 15 > $D/dwell; echo 30 > $D/minup
date +%s%6N > $D/run_start_usec; echo "$(date -Is) START <what you are testing>" > $D/log
rm -f $D/STOP; touch $D/enabled; systemctl reboot
```

Disarm at any time: `touch /var/lib/bootloop/STOP`. Results: `/var/lib/bootloop/log` (`n=` lines are clean boots, `FROZEN` lines are freezes). Rename the log when a run ends (`log.<run>-<ok>ok-<frozen>frozen-<date>`).

Two gotchas: the battery's F1 prompt at power-on stops an unattended loop (remove a dead pack first), and a boot paused by `STOP` is reported as `FROZEN` (it never reached a record), so annotate it.

`modeset-stress.sh` / `.service`: when `/var/lib/bootloop/modeset-stress` exists, after the deferred link-PM step it waits a random 0-6 s, then switches to a text console, blanks and unblanks the framebuffer, and switches back. This puts real display mode changes inside the ~9 s PCIe link renegotiation burst that follows the link-PM apply. The `bwctrl=` counts it logs show the burst was running.

## flight-recorder/

A persistent ftrace instance in reserved RAM (`reserve_mem=16M:0x2000000:trace trace_instance=boot_map^traceprintk^traceoff@trace`, plus the token `tracecap`) survives the warm reset after a freeze. `trace-define.service` runs before any module loads: it defines the kprobes in a fixed order (so event IDs decode across boots), saves the previous boot's buffer with a hard size and time cap, clears it and arms console, exec, IRQ and kprobe events. `trace-arm.service` moves the saved trace to `/var/lib/bootloop/tracecap/`. With the DKMS debug patch `91-debug-flight-recorder.py` and `radeon.atom_trace=1`, every AtomBIOS table entry/exit and delay also leaves a breadcrumb with the CPU's SMI count.

`fr_analyze.py <trace>` prints the death report: per-CPU last sign of life, AtomBIOS tables still open, SMI counts, the last console lines and the final events.

Limits: a CPU that was writing when the reset hit loses its buffer page; dropping `sched_switch` events made that rare. A hard hang that needs the power button loses the RAM entirely: use kmsgcap.

## kmsgcap/

For hangs that never reset (seen on Ubuntu at fast timing). Streams `/dev/kmsg` to a file opened `O_DSYNC`, plus a 250 ms heartbeat with uptime and the PCIe bandwidth-interrupt count, until 150 s of uptime. Gated on the `tracecap` cmdline token. The file of a frozen boot ends within ~0.25 s of the hang.

## cooling/

- `thermlog.sh` / `.service`: 1 Hz CSV of per-core, ACPI zone, GPU, fan rpm, the EC temperature bytes (0x55-0x5B), EC fan flags/level and CPU frequency. Read-only, but it reads the EC every second.
- `cooltest.sh`: turbo and thermal-guard off, then steps 8 threads at 1.2 GHz, 1/2/4 threads at 2.13 GHz, 8 threads at 1.6 and 2.13 GHz, until each step is steady; aborts a step at 82 °C core or 80 °C TZ01 (the BIOS trip is 85 °C); restores everything on exit.
- `fanguard.sh`: safety net for fan experiments; restores the baseline if a core reaches 72 °C or the GPU 78 °C.
