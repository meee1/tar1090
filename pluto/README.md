# tar1090 on ADALM-Pluto / Pluto+

readsb (with its built-in PlutoSDR backend) decodes on the Pluto itself, and busybox httpd serves tar1090.
Everything is statically linked, so no firmware changes are needed; the same bundle runs on a stock Pluto and on a Pluto+. It runs from RAM, so reload it after each reboot.

Build (Ubuntu/Debian host: `gcc-arm-linux-gnueabihf cmake git make`):

    pluto/build.sh

Load and run (default password `analog`):

    gunzip -c pluto/build/tar1090-pluto.tar.gz | ssh root@192.168.2.1 'tar xf - -C /tmp'
    ssh root@192.168.2.1 'sh /tmp/tar1090/start.sh --lat 1.23 --lon 4.56'

Then open http://192.168.2.1:8080/ (use your Pluto's IP). Extra readsb args go after `start.sh`.

Gain defaults to the AD9361's slow_attack AGC (`GAIN=slow`, which passes readsb `--gain -10`).
Set a fixed gain in dB (0..77) with `GAIN=` in the config file below.

Stop with `sh /tmp/tar1090/start.sh stop`; readsb logs to `/tmp/readsb.log`.

## Pluto+ (native ethernet, SD card)

Pluto+ firmware brings eth0 up with DHCP, so it has internet without a PC: leave `GW` empty.
To start on every boot, put `tar1090-pluto.tar.gz` on the SD card (first partition, FAT) or a USB stick, then once:

    cp /tmp/tar1090/autorun.sh /mnt/jffs2/autorun.sh

At boot it mounts the SD card, unpacks the bundle into /tmp and runs `start.sh` (log: `/tmp/autorun.log`).
Upgrade by replacing the file on the card. The web UI is then at http://<pluto+ eth0 IP>:8080/.

## Feeding adsb.lol and Flightradar24

Pluto+ on ethernet: skip the Windows step. A USB-only Pluto has just the USB network to its PC, so the PC must route for it.
On Windows (admin PowerShell; adapter is the one holding 192.168.4.10):

    Set-NetIPInterface -InterfaceAlias "Ethernet 7" -Forwarding Enabled
    New-NetNat -Name pluto -InternalIPInterfaceAddressPrefix 192.168.4.0/24

Then on the Pluto, `cp /tmp/tar1090/tar1090.conf.example /mnt/jffs2/tar1090.conf`, set `GW=192.168.4.10` (USB-only Pluto),
`LAT`/`LON`, and for FR24 run `/tmp/tar1090/fr24feed --signup` once and put the `fr24key` from
`/etc/fr24feed.ini` into `FR24KEY`. Re-run `start.sh`. Logs: `/tmp/readsb.log`, `/tmp/fr24feed.out`.
No MLAT (no Python on the Pluto).

Not included: aircraft type/operator DB (wiedehopf/tar1090-db) and tar1090.sh history chunks.
