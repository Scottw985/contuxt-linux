Contuxt Linux
=============

Contuxt is a live desktop based on Arch Linux. It boots into XFCE as the
user "contuxt" (password "contuxt"), who can use sudo without a password.
Nothing is written to your disks unless you do it yourself.

What is different from a plain Arch live ISO

  Memory    Swap is a zstd-compressed block device in RAM (zram), sized at
            half of physical memory up to 8 GiB. Check it with
            "zramctl" and "swapon --show".

  Firewall  Inbound connections are dropped unless they belong to a
            connection this machine started. Loopback, ICMP and DHCP
            replies are allowed. The rules live in /etc/contuxt/firewall.nft
            and are loaded by contuxt-firewall.service.
            "sudo nft list ruleset" shows them.

  Kernel    Kernel pointers and dmesg are hidden from unprivileged users,
            reverse-path filtering and SYN cookies are on, and ICMP
            redirects are ignored. See /etc/sysctl.d/99-contuxt-*.conf.

  Logging   The journal stays in RAM and is capped at 64 MiB.

  Report    contuxt-sysreport prints CPU, memory, zram, firewall, boot mode
            and hypervisor. The copy written at boot is in
            /run/contuxt/boot-report.txt.

Rescue tools

  gparted, testdisk/photorec, ddrescue, fsarchiver, partclone, clonezilla,
  smartmontools, nvme-cli, and the usual filesystem utilities.

Installing

  "sudo archinstall" installs Arch Linux to disk. The installed system is
  plain Arch, not Contuxt.

Source and build instructions:
https://github.com/Scottw985/contuxt-linux
