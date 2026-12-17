#!/bin/sh
# Run on the Pluto: sh /tmp/tar1090/start.sh [extra readsb args]   Stop: sh /tmp/tar1090/start.sh stop
# Settings: /mnt/jffs2/tar1090.conf (see tar1090.conf.example). Web UI: http://<pluto-ip>:8080/
D=$(cd "$(dirname "$0")" && pwd)
PIDS=/tmp/tar1090.pids
[ -f $PIDS ] && kill $(cat $PIDS) 2>/dev/null; rm -f $PIDS; killall fr24feed 2>/dev/null
[ "$1" = stop ] && exit 0

GAIN=slow ADSBLOL=yes DNS=1.1.1.1
[ -f /mnt/jffs2/tar1090.conf ] && . /mnt/jffs2/tar1090.conf
[ "$GAIN" = slow ] && GAIN=-10  # readsb: gain -10 = MODES_AUTO_GAIN = AD9361 slow_attack AGC
set -- ${GAIN:+--gain $GAIN} ${LAT:+--lat $LAT} ${LON:+--lon $LON} "$@"

# Internet: GW for USB-only Pluto (PC routes for it), or DHCP on eth0 (Pluto+ native ethernet)
if [ -n "$GW" ]; then
    ip route add default via "$GW" 2>/dev/null
    echo "nameserver $DNS" > /etc/resolv.conf
fi
online() { ip route | grep -q ^default; }
if [ -d /sys/class/net/eth0 ]; then  # at boot DHCP may still be running
    for i in $(seq 30); do online && break; sleep 1; done
fi
if online; then
    ONLINE=1
    "$D/busybox" ntpd -n -q -p pool.ntp.org || echo "ntp sync failed"
    if [ "$ADSBLOL" = yes ]; then
        U=/mnt/jffs2/adsblol-uuid
        [ -s $U ] || cat /proc/sys/kernel/random/uuid > $U
        set -- "$@" --net-connector "feed.adsb.lol,30004,beast_reduce_plus_out,uuid=$(cat $U)"
    fi
fi

mkdir -p /tmp/readsb
"$D/busybox" httpd -f -p 8080 -h "$D/html" & echo $! > $PIDS
"$D/readsb" --device-type plutosdr --net --net-bo-port 30005 --write-json /tmp/readsb \
    --write-json-every 1 --quiet "$@" > /tmp/readsb.log 2>&1 & echo $! >> $PIDS

# fr24feed (14MB closed binary) is too big for the firmware image: fetch it into RAM, pinned by sha256
FR24=fr24feed_1.0.57-1_armhf.tgz FR24SHA=51c21f4a6c879a7b3f81428ed1035d108d28805fb894c72f71c5f6e5610fa59e
if [ -n "$ONLINE" ] && [ -n "$FR24KEY" ] && [ ! -x /tmp/fr24feed ]; then
    wget -q -O /tmp/$FR24 http://repo-feed.flightradar24.com/rpi_binaries/$FR24 \
        && echo "$FR24SHA  /tmp/$FR24" | sha256sum -c -s \
        && gunzip -c /tmp/$FR24 | tar xf - -O fr24feed_armhf/fr24feed > /tmp/fr24feed.new \
        && chmod +x /tmp/fr24feed.new && mv /tmp/fr24feed.new /tmp/fr24feed \
        || echo "fr24feed download failed"
    rm -f /tmp/$FR24 /tmp/fr24feed.new
fi
if [ -n "$ONLINE" ] && [ -n "$FR24KEY" ] && [ -x /tmp/fr24feed ]; then
    # fr24feed fork/execs /bin/bash (hangs in the child if missing) and verifies TLS against the system CA bundle
    [ -e /bin/bash ] || { printf '#!/bin/sh\nexec /bin/sh "$@"\n' > /bin/bash && chmod +x /bin/bash; }
    [ -e /etc/ssl/certs/ca-certificates.crt ] || { mkdir -p /etc/ssl/certs && ln -s "$D/ca-certificates.crt" /etc/ssl/certs/; }
    cat > /tmp/fr24feed.ini <<EOF
receiver="beast-tcp"
host="127.0.0.1:30005"
fr24key="$FR24KEY"
bs="no"
raw="no"
mlat="no"
mlat-without-gps="no"
logmode="1"
logpath="/tmp"
EOF
    /tmp/fr24feed --config-file=/tmp/fr24feed.ini > /tmp/fr24feed.out 2>&1 & echo $! >> $PIDS
fi
