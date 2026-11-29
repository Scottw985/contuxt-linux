ARG BASE_IMAGE
FROM ${BASE_IMAGE}

ARG ARCHIVE_DATE

# Point pacman at a single archive snapshot. -Syyuu allows downgrades so the
# image ends up with exactly the package set of that date, archiso included.
RUN echo "Server = https://archive.archlinux.org/repos/${ARCHIVE_DATE}/\$repo/os/\$arch" \
        > /etc/pacman.d/mirrorlist \
    && pacman -Syyuu --noconfirm \
        archiso \
        diffutils \
        edk2-ovmf \
        git \
        imagemagick \
        libisoburn \
        librsvg \
        make \
        mtools \
        perl-image-exiftool \
        qemu-base \
        qemu-hw-display-virtio-gpu \
        qemu-hw-display-virtio-vga \
        socat \
        squashfs-tools \
    && pacman -Scc --noconfirm

# Untouched copy of the releng profile shipped with the pinned archiso, used by
# scripts/diff-upstream.sh.
RUN cp -a /usr/share/archiso/configs/releng /opt/releng-upstream \
    && pacman -Q archiso > /opt/releng-upstream.version

WORKDIR /src
