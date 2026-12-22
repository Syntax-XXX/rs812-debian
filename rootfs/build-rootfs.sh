#!/bin/bash
# Build the Debian 12 (armel) root filesystem for the RS812.
#   apt install debootstrap qemu-user-static binfmt-support
#   ./build-rootfs.sh /srv/rs812-root /path/to/out-flash/modules/lib/modules
# Asks for the root/admin password; SSH keys from ~/.ssh/*.pub are copied.
set -euo pipefail
R=${1:?Zielordner}; MODS=${2:?Modulordner (…/lib/modules)}; HERE=$(cd "$(dirname "$0")" && pwd)
read -rsp "Password for root and admin: " PW; echo
debootstrap --arch=armel --foreign --variant=minbase --include=systemd-sysv,udev,openssh-server,mdadm,nfs-kernel-server,smartmontools,hdparm,ifupdown,iproute2,iputils-ping,sudo,curl,rsync,htop,ca-certificates,systemd-timesyncd,kmod,procps,less,nano,cron,e2fsprogs,dbus,lm-sensors,net-tools,mtd-utils,ethtool bookworm "$R" http://deb.debian.org/debian
cp /usr/bin/qemu-arm-static "$R/usr/bin/"
chroot "$R" /debootstrap/debootstrap --second-stage
# modules into usr/lib (Debian 12: /lib is a symlink to usr/lib – don't overwrite it!)
mkdir -p "$R/usr/lib/modules" && cp -a --no-preserve=ownership "$MODS"/. "$R/usr/lib/modules/"
# root owns the files, not whoever cloned this repository (uid 1000 would be "admin" on the NAS, even for /etc itself)
cp -a --no-preserve=ownership "$HERE/files/." "$R/"
mv "$R/etc/mdadm/mdadm.conf.example" "$R/etc/mdadm/mdadm.conf"
mkdir -p "$R/volume1" "$R/volume2" "$R/volume3"
echo rackstation > "$R/etc/hostname"; printf '127.0.0.1 localhost\n127.0.1.1 rackstation\n' > "$R/etc/hosts"
chroot "$R" /bin/bash -c "ln -sf /usr/share/zoneinfo/Europe/Berlin /etc/localtime; useradd -m -s /bin/bash -G sudo admin; systemctl enable ssh serial-getty@ttyS0 systemd-timesyncd nfs-server rs812-fan; depmod -a \$(ls /usr/lib/modules | head -1)"
printf 'root:%s\nadmin:%s\n' "$PW" "$PW" | chroot "$R" chpasswd
for d in "$R/root/.ssh" "$R/home/admin/.ssh"; do mkdir -p "$d"; cat ~/.ssh/*.pub > "$d/authorized_keys" 2>/dev/null || true; done
chroot "$R" chown -R admin:admin /home/admin/.ssh
rm -f "$R/usr/bin/qemu-arm-static"
echo "Done: $R  (before copying adapt etc/network/interfaces, etc/fstab, etc/mdadm/mdadm.conf, etc/exports)"
