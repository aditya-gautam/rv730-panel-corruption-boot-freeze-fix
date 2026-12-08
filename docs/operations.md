# Living with it: updates, long gaps, recovery

## Kernel policy

Use **`linux-lts` only**. Every kernel update rebuilds the patched radeon module automatically (DKMS, 1-2 min, needs network because it downloads the radeon source from kernel.org).

- LTS point releases (about weekly) barely touch radeon; the patches keep applying.
- About once a year Arch moves `linux-lts` to the next LTS series. That is when a patch may stop applying, because the radeon source changed under it.
- The mainline `linux` package changes series every 9-10 weeks, so it would need patch refreshes several times a year. It works (the patches are anchor-based), but it is more upkeep for no gain on this machine.

The patches are anchor-based Python scripts: each looks for an exact piece of the stock code and inserts its change there, and fails loudly if the anchor is gone. A failed patch means **no** new module is built, never a half-patched one.

## What protects you on an update

1. **The update guard** (`/etc/pacman.d/hooks/95-radeon-lvds-ssfix-guard.hook`). After every kernel or DKMS transaction it checks that every installed kernel has the patched module. If one does not, it prints a large warning with the recovery steps. **Do not reboot into a kernel the guard marks MISSING**: the stock driver brings back the garbled panel and the boot freezes.
2. **Snapshots** (snap-pac + snapper). Every pacman transaction takes a snapshot before and after.
3. **The failsafe menu** (grub-btrfs). Those snapshots appear in GRUB under "Arch Linux snapshots". Booting one gives you the system exactly as it was before the update.

## Updating after a long gap (months)

```sh
$ sudo pacman -Sy archlinux-keyring && sudo pacman -Su   # keyring first: old keys can block a big catch-up
```

Watch the end of the output for the guard's lines (`OK` or `MISSING` for each kernel). If the guard reports `MISSING`:

1. Look at the build log: `dkms status`, then `/var/lib/dkms/radeon-lvds-ssfix/2.0/<kernel>/x86_64/log/make.log`. The prepare step logs which patch failed, or that the download failed.
2. No network at the time? Retry: `sudo dkms install radeon-lvds-ssfix/2.0 -k <kernel> --force`.
3. A patch no longer applies? `git pull` this repo (it may already be fixed) and re-run `sudo ./scripts/install.sh`. Or keep running the previous kernel from the snapshot until it is fixed.

## Recovery

| Situation | What to do |
| --- | --- |
| Boot freezes or the panel is garbled after an update | Reboot, choose a pre-update snapshot in the GRUB snapshots submenu, then fix as above. |
| Need to boot without the fix once | At the GRUB menu press `e` and delete tokens from the `linux` line (for example `radeon.defer_linkpm=1`). It only lasts for that boot. |
| A service misbehaves | Boot with `systemd.mask=<unit>` added to the `linux` line, or `systemctl disable <unit>`. |
| Panel black after the radeon module fails to load | Switch to a text console (Ctrl+Alt+F3), log in, check `journalctl -b -u radeon-after-udev`. |
| Roll the whole system back | `snapper -c root list`, then `snapper -c root rollback <number>` and reboot. |
| Remove the fix entirely | `sudo ./scripts/uninstall.sh` (the panel will be garbled again on this laptop). |

## Comfort services (post-boot, optional)

These start only after the login screen and the deferred link-PM step, so the validated boot sequence is untouched:

- `kbd-backlight-keeper`: keeps the keyboard light on (see [hardware-notes.md](hardware-notes.md#keyboard-backlight)).
- `fancurve` (opt-in): a Linux fan curve instead of the EC's always-full fan (see [hardware-notes.md](hardware-notes.md#fan)).
- `thermal-guard`: caps CPU frequency under sustained heat, because the BIOS trip points never let the kernel throttle.
