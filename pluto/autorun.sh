#!/bin/sh
# Copy to /mnt/jffs2/autorun.sh: at boot, unpack tar1090-pluto.tar.gz from the
# SD card (Pluto+) or a USB stick into /tmp and start it. Upgrade = replace the file.
# Sourced by the firmware's S98autostart, so everything runs in a background subshell.
(
    [ -b /dev/mmcblk0p1 ] && mkdir -p /media/sd && mount -o ro /dev/mmcblk0p1 /media/sd
    for i in $(seq 20); do  # USB sticks are automounted at /media/sdXN a little later
        F=$(ls /media/*/tar1090-pluto.tar.gz 2>/dev/null | head -n 1)
        [ -n "$F" ] && break
        sleep 1
    done
    [ -n "$F" ] || { echo "no tar1090-pluto.tar.gz on SD/USB"; exit 0; }
    rm -rf /tmp/tar1090 && gunzip -c "$F" | tar xf - -C /tmp && sh /tmp/tar1090/start.sh
) > /tmp/autorun.log 2>&1 &
