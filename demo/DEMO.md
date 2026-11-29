# Contuxt Linux demo

Built from a clean copy of the repository and run in QEMU with KVM (4 GB RAM,
2 CPUs, virtio-vga, 1920x1080), booting through the ISO's own boot menus.
Full logs are in [logs/](logs/).

## 1. Build and boot test

![Build finished](screenshots/01-build-success.png)
![Boot test passed](screenshots/02-boot-test.png)

## 2. Boot menus

BIOS (SeaBIOS) and UEFI (OVMF):

![BIOS boot menu](screenshots/03-boot-menu-bios.png)
![UEFI boot menu](screenshots/04-boot-menu-uefi.png)

## 3. Desktop

Autologin to XFCE with the Contuxt theme, wallpaper and welcome window, and
the application menu:

![Desktop](screenshots/05-desktop-welcome.png)
![Application menu](screenshots/06-app-menu.png)

## 4. Branding

![Branding](screenshots/07-branding.png)

## 5. Added software

![Installed packages](screenshots/08-packages.png)
![Applications running](screenshots/09-apps.png)

## 6. zram swap

![zram](screenshots/10-zram.png)

## 7. Firewall

![Firewall](screenshots/11-firewall.png)

## 8. Hardening and journal

![Hardening](screenshots/12-hardening.png)

## 9. System report

![System report](screenshots/13-sysreport.png)

## 10. Networking

![Networking](screenshots/14-network.png)
