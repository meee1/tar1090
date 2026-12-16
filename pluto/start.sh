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

if [ -n "$GW" ]; then
    ip route add default via "$GW" 2>/dev/null
    echo "nameserver $DNS" > /etc/resolv.conf
    "$D/busybox" ntpd -n -q -p pool.ntp.org || echo "ntp sync failed, check GW $GW"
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

if [ -n "$GW" ] && [ -n "$FR24KEY" ]; then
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
    "$D/fr24feed" --config-file=/tmp/fr24feed.ini > /tmp/fr24feed.out 2>&1 & echo $! >> $PIDS
fi
