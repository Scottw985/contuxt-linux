# Contuxt Linux

A live XFCE desktop and rescue system built on Arch Linux with archiso. It
boots on BIOS and UEFI, uses compressed swap in RAM, blocks inbound network
traffic by default, and builds reproducibly in Docker from a pinned package
snapshot.

![Contuxt desktop](demo/screenshots/05-desktop-welcome.png)

## Distro details

| | |
|---|---|
| Base | Arch Linux, archiso `releng` profile (archiso 92) |
| Kernel | `linux`, x86_64 |
| Boot | BIOS and UEFI |
| Desktop | XFCE 4.20, LightDM autologin, Materia-dark, Papirus-Dark |
| Live user | `contuxt` / `contuxt` |
| ISO | `contuxt-YYYY.MM.DD-x86_64.iso`, about 1.8 GB |
| Licence | GPL-3.0-or-later |

## Motivation

Stock Arch media boots to a root shell and is meant only for installing Arch.
Contuxt is a live desktop you can work in for rescue jobs, hardware testing or
untrusted machines, and it runs well in a VM with 2 to 4 GB of RAM.

- **archiso:** the official, maintained tool Arch uses for its own ISOs. A
  profile is plain files, so every change shows up in a diff.
- **XFCE:** a full desktop that stays light on memory.
- **zram swap:** a live system keeps its root filesystem in RAM and has no disk
  to swap to. Compressed swap lets more programs run before memory runs out.
- **Firewall:** live USBs end up on networks you don't control, and nothing in
  the live system needs inbound connections.
- **NetworkManager:** gives the desktop a Wi-Fi applet. releng's console
  network stack is disabled so the two don't conflict.
- **Pinned builds:** Arch is a rolling release. Pinning to an archive date makes
  the same commit build the same package set.

## Configuration changes from releng

The full diff is in [source/upstream-diff.txt](source/upstream-diff.txt).

**Branding:** ISO name and label, os-release, boot menu names, colours and
splash, `/etc/issue`, motd, hostname, bash prompt, fastfetch logo, wallpaper,
XFCE theme and panel, LightDM theme, and a first-login welcome window.

**Added software:** Firefox, btop, Neovim, git, fastfetch, GParted, KeePassXC,
Flameshot, NetworkManager, PipeWire and yad.

**System changes:**

| Change | File |
|---|---|
| zram swap, zstd, half of RAM up to 8 GiB | `/etc/systemd/zram-generator.conf` |
| zram VM tuning (`vm.swappiness=180`, `vm.page-cluster=0`) | `/etc/sysctl.d/99-contuxt-zram.conf` |
| Default-deny inbound nftables firewall | `/etc/contuxt/firewall.nft`, `contuxt-firewall.service` |
| Kernel and network hardening sysctls | `/etc/sysctl.d/99-contuxt-hardening.conf` |
| `contuxt-sysreport` tool and boot service | `/usr/local/bin/contuxt-sysreport` |
| Volatile journal capped at 64 MB | `/etc/systemd/journald.conf.d/contuxt.conf` |
| NetworkManager replaces networkd, resolved and iwd | `airootfs/etc/systemd/system/` |
| Live user gets admin rights without a password (sudo and polkit) | `/etc/sudoers.d/10-contuxt-live`, `/etc/polkit-1/rules.d/49-contuxt-live.rules` |
| Live user's home filled from `/etc/skel` at boot | `/etc/tmpfiles.d/contuxt-live-home.conf` |

## Building

Needs Linux (or WSL2) with Docker and `make`, and about 20 GB of free disk.

```sh
git clone https://github.com/Scottw985/contuxt-linux.git
cd contuxt-linux/source
make build
```

The ISO and its checksum are written to `source/out/`. The first build
downloads about 1.6 GB of packages. Later builds take about 20 to 25 minutes.

Pinned inputs, all in `source/`:

- `build.env`: `BASE_IMAGE` (Docker image digest) and `ARCHIVE_DATE` (Arch
  Linux Archive snapshot, which also fixes the archiso version)
- `profile/pacman.conf`: the same snapshot for the ISO's packages

To update, change `ARCHIVE_DATE` and the `Server` lines together, then run
`make build test diff`. The same commit gives the same packages and
configuration, though the ISO isn't guaranteed to be bit-for-bit identical.

On an Arch host without Docker: `sudo pacman -S archiso`, then
`sudo mkarchiso -v -w /tmp/work -o out profile` from `source/`.

## Running and testing

From `source/`:

```sh
make run          # boot in QEMU (BIOS); make run-uefi for UEFI
make verify       # check the ISO's contents
make test         # headless boot test, passes on CONTUXT_BOOT_OK
```

In VirtualBox: type Linux / Arch Linux (64-bit), 4 GB RAM, 2 CPUs, VMSVGA
graphics, attach the ISO and boot.

## Demo

[demo/DEMO.md](demo/DEMO.md) walks through the build and a running session with
screenshots. Build, verification and boot test logs are in `demo/logs/`.

## Repository layout

```
source/      build files: Dockerfile, Makefile, build.env, profile/, assets/, scripts/
demo/        DEMO.md, screenshots/, logs/
README.md
```

## Licence

Built from Arch Linux's archiso `releng` profile. Not affiliated with Arch
Linux. GPL-3.0-or-later, see [LICENSE](LICENSE).

Copyright (C) 2026 Scottw985 <scottnwilliams985@gmail.com>
