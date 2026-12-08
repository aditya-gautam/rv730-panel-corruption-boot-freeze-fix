# Does the netconsole recorder cause or amplify freezes?

**Verdict: REFUTED** (fast timing: 24/74 with full netconsole logging, 22/52 with the same logging into RAM only).

## What we thought
netconsole streams every kernel line through the tg3 ethernet NIC, which is more PCIe traffic during radeon's AtomBIOS steps. November's fast-timing rate (25-32%) was far above October's pstore runs (about 5%), and the recorder was the obvious new variable.

## What we did
- Recorder (files in this folder): initramfs with `MODULES=(tg3 netconsole)` (`mkinitcpio-netcap.conf`), `softdep netconsole pre: tg3` (`modprobe-netcap.conf`), netconsole target on the cmdline so it is live about 5 s into boot, plus `netcap.service` / `netcap-start.sh` for a boot marker and a late fallback target. Fill in the placeholders for your own cable addresses.
- T1: normal daily + netconsole at default loglevel, 30 boots.
- T2: fast timing + full log to the cable (`console=netcon_ext0 ignore_loglevel loglevel=8 drm.debug=0x06`).
- T2d: T2 minus the network target, so the same printk volume goes to RAM only (`grub-entries.cfg`).
- Capture host: `tcpdump` on UDP 6666 (the capture host's firewall dropped unsolicited UDP otherwise).

## Result
- T1: 0/30 at normal timing.
- T2: 24/74 (32%), every freeze captured.
- T2d: 22/52 (42%), higher without the network traffic.

## Why it failed / what it taught us
The recorder does not create or amplify the freezes; if anything, cheaper logging froze more. netconsole over a direct cable was a good tool (49/49 freezes captured in T2 + T2c) and was later replaced by a RAM flight recorder that needs no cable.

## Date
2026-11-14 to 2026-11-15.
