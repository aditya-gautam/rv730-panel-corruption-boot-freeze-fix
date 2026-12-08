# Install

Three parts: **A** sets up Arch on this laptop (skip it if Arch is already installed), **B** applies the fix (one script, or every step by hand), **C** checks that it worked. Everything here was done on the real machine; commands are meant to be copied.

Conventions: `#` means a root shell (`sudo -i`). The Linux partition is `/dev/sda3` (btrfs); adjust if yours differs. Nothing here touches the Windows partitions.

## A. A fresh Arch install, from a running Linux, with no USB stick

This is how the laptop was reinstalled: the new system goes into new btrfs subvolumes next to the running one, so the old system stays bootable as a fallback until the new one is proven. If you are installing from the Arch ISO instead, follow the Arch wiki installation guide and use the same subvolume layout and the same package list.

### A.1 Layout

Partitions (MBR, legacy BIOS boot) are left exactly as they are. The btrfs partition holds these subvolumes, which is the standard layout `archinstall`, Timeshift, snapper and grub-btrfs expect:

| Subvolume | Mount point | Why separate |
| --- | --- | --- |
| `@` | `/` | the system |
| `@home` | `/home` | user data survives a root rollback |
| `@log` | `/var/log` | logs survive a root rollback (you want the evidence of a bad boot) |
| `@pkg` | `/var/cache/pacman/pkg` | keeps the package cache out of snapshots |
| `@.snapshots` | `/.snapshots` | snapper's snapshots |

If any of these names already exist (an older install using them), install into temporary names first (for example `@new`, `@new-home`), and rename them after the old install is deleted (section A.6).

### A.2 Back up first

The old install stays untouched during all of this, but back it up anyway, to a different partition or disk (here the NTFS data partition, mounted at `/mnt/data`):

```sh
# mkdir -p /mnt/top && mount -o subvolid=5 /dev/sda3 /mnt/top
# for s in <old-root> <old-home>; do btrfs subvolume snapshot -r /mnt/top/$s /mnt/top/$s-ro; \
    btrfs send /mnt/top/$s-ro | zstd -T0 > /mnt/data/backup-$(date +%F)/$s.btrfs.zst; done
# dd if=/dev/sda of=/mnt/data/backup-$(date +%F)/sda-first-1MiB.bin bs=1M count=1   # MBR + GRUB core area
# sfdisk -d /dev/sda > /mnt/data/backup-$(date +%F)/sda.sfdisk
# zstd -t /mnt/data/backup-$(date +%F)/*.zst                                          # read-back check
```

Restore later with `zstd -dc <file> | btrfs receive /mnt/top/`.

### A.3 Create the subvolumes and install the base system

From the running Linux (any distribution with `arch-install-scripts`; on Arch: `pacman -S arch-install-scripts`):

```sh
# T=/mnt/top; mount -o subvolid=5 /dev/sda3 $T 2>/dev/null
# for s in @ @home @log @pkg @.snapshots; do btrfs subvolume create $T/$s; done
# O=rw,relatime,compress=zstd:3,ssd,discard=async,space_cache=v2
# N=/mnt/new; mkdir -p $N && mount -o $O,subvol=@ /dev/sda3 $N
# mkdir -p $N/{home,var/log,var/cache/pacman/pkg,.snapshots}
# mount -o $O,subvol=@home /dev/sda3 $N/home
# mount -o $O,subvol=@log /dev/sda3 $N/var/log
# mount -o $O,subvol=@pkg /dev/sda3 $N/var/cache/pacman/pkg
# mount -o $O,subvol=@.snapshots /dev/sda3 $N/.snapshots
# pacstrap -K $N base base-devel linux-lts linux-lts-headers linux-firmware intel-ucode btrfs-progs \
    grub os-prober dkms git curl python networkmanager openssh sudo nano \
    broadcom-wl-dkms plasma-meta sddm konsole dolphin firefox pipewire pipewire-pulse wireplumber \
    snapper snap-pac grub-btrfs inotify-tools zstd github-cli
# genfstab -U $N >> $N/etc/fstab       # check it: one line per subvolume, by UUID, subvol=/@...
```

Only `linux-lts` is installed: the fix is maintained against the LTS kernel (see [operations.md](operations.md#kernel-policy)).

### A.4 Configure inside the new system

```sh
# arch-chroot /mnt/new
# ln -sf /usr/share/zoneinfo/<Region/City> /etc/localtime && hwclock --systohc
# echo 'en_US.UTF-8 UTF-8' >> /etc/locale.gen && locale-gen && echo 'LANG=en_US.UTF-8' > /etc/locale.conf
# echo <hostname> > /etc/hostname
# useradd -m -G wheel <user> && passwd <user> && passwd     # then: EDITOR=nano visudo -> allow %wheel
# systemctl enable NetworkManager sshd sddm
# install -d -m 700 -o <user> -g <user> /home/<user>/.ssh     # copy authorized_keys here if you log in over SSH
```

Snapshots and the failsafe boot menu (a snapshot before and after every pacman transaction, listed in GRUB):

```sh
# umount /.snapshots && rmdir /.snapshots
# snapper --no-dbus -c root create-config /
# btrfs subvolume delete /.snapshots && mkdir /.snapshots && mount -a   # use the @.snapshots subvolume, not snapper's nested one
# snapper --no-dbus -c root set-config TIMELINE_CREATE=no NUMBER_LIMIT=20
# systemctl enable grub-btrfsd
```

GRUB (legacy BIOS, MBR disk; this rewrites the boot code in the MBR, so the GRUB menu after this comes from the NEW system):

```sh
# echo 'GRUB_DISABLE_OS_PROBER=false' >> /etc/default/grub      # keeps the Windows entry
# grub-install --target=i386-pc /dev/sda
# grub-mkconfig -o /boot/grub/grub.cfg
```

To keep the OLD install bootable as a fallback, add an entry for it to `/etc/grub.d/40_custom` before `grub-mkconfig` (copy the old system's `menuentry` from its own `/boot/grub/grub.cfg`; it points at its own subvolume).

### A.5 First boot

Reboot, pick the new entry, log in. Then part B.

### A.6 After the new install has passed validation

Delete the old subvolumes (`btrfs subvolume delete /mnt/top/<old>`), remove its fallback GRUB entry, and keep the backup from A.2 until you are sure. If you installed into temporary names, rename them now (`mv /mnt/top/@new /mnt/top/@` and so on, fix `/etc/fstab`), then `grub-install` and `grub-mkconfig` again: GRUB finds its files by subvolume name.

## B. Apply the fix

### B.1 With the script

```sh
$ git clone https://github.com/<owner>/<repo>.git && cd <repo>
$ sudo ./scripts/install.sh                 # everything
$ sudo ./scripts/install.sh --display-only  # only the garbled-panel fix
```

Options: `--with-fancurve` (Linux-side fan curve; see [hardware-notes.md](hardware-notes.md#fan)), `--with-battery-unbind` (only while the battery gauge is dead), `--no-grub` (set the kernel cmdline yourself). It is idempotent and backs up what it edits. Reboot when it finishes.

### B.2 By hand (what the script does)

1. **Packages**: `pacman -S --needed dkms base-devel python curl linux-lts-headers`.
2. **DKMS module.** Copy `dkms/dkms.conf`, `dkms/prepare-source.sh` and `dkms/patches/` to `/usr/src/radeon-lvds-ssfix-2.0/`, then `dkms add radeon-lvds-ssfix/2.0` and `dkms install radeon-lvds-ssfix/2.0 -k $(uname -r)`. The build downloads the radeon source for your kernel from kernel.org (needs network, 1-2 min) and applies the patches in order. For the display fix only, copy only `patches/01-*.py`.
3. **Scripts**: copy `system/sbin/*.sh` to `/usr/local/sbin/` (mode 755).
4. **Units**: copy `system/systemd/*.service` and the `radeon-after-udev.service.d/` folder to `/etc/systemd/system/`, `systemctl daemon-reload`, then `systemctl enable radeon-after-udev radeon-linkpm-late thermal-guard kbd-backlight-keeper`.
5. **Masks**: `systemctl mask` every unit listed in `system/masks/masks.txt`.
6. **Initramfs**: radeon must not be in it. In `/etc/mkinitcpio.conf`, `MODULES=()` must not list radeon and `HOOKS=` must not contain `kms`; then `mkinitcpio -P`. (The kms hook would also silently drop the DKMS module and load the stock one.)
7. **Kernel cmdline**: put the line from `system/grub/cmdline.txt` in `GRUB_CMDLINE_LINUX_DEFAULT` in `/etc/default/grub`, then `grub-mkconfig -o /boot/grub/grub.cfg`. Each token is explained in that file.
8. **Update guard**: copy `scripts/kernel-update-guard.sh` to `/usr/local/sbin/radeon-lvds-ssfix-guard` and `scripts/95-radeon-lvds-ssfix-guard.hook` to `/etc/pacman.d/hooks/`.

Display manager note: `radeon-linkpm-late.sh` waits for SDDM's "greeter: Connect" message. With another display manager or autologin, change that wait (any "login screen is drawn" event works); it falls back to applying after 90 s.

## C. Checking it worked

After a reboot, at the desktop:

```sh
$ sudo ./scripts/verify.sh
```

It checks the cmdline, that the patched module is loaded with `defer_linkpm=Y` and DPM on, that this boot's sequence happened (touchpad gate released radeon, link PM applied after the login screen), the native backlight, that the uncached RAM strip is unused, the services and masks, the update guard, and that there are no GPU or PCIe errors. Every line should say PASS.

By hand, the key ones: `cat /proc/cmdline`; `dkms status`; `cat /sys/module/radeon/parameters/defer_linkpm` (Y); `journalctl -b -k | grep -E 'wait-touchpad|deferred link'`; `ls /sys/class/backlight` (`radeon_bl0` only).

To measure stability yourself, run the boot-loop harness: [tests/README.md](../tests/README.md#bootloop).
