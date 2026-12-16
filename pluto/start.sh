#!/bin/sh
# Run on the Pluto: sh /tmp/tar1090/start.sh [extra readsb args, e.g. --lat 1.23 --lon 4.56 --gain 60]
# Then browse to http://<pluto-ip>:8080/   Stop: sh /tmp/tar1090/start.sh stop
D=$(cd "$(dirname "$0")" && pwd)
PIDS=/tmp/tar1090.pids
[ -f $PIDS ] && kill $(cat $PIDS) 2>/dev/null && rm -f $PIDS
[ "$1" = stop ] && exit 0
mkdir -p /tmp/readsb
"$D/busybox" httpd -f -p 8080 -h "$D/html" & echo $! > $PIDS
"$D/readsb" --device-type plutosdr --write-json /tmp/readsb --write-json-every 1 --quiet "$@" \
    > /tmp/readsb.log 2>&1 & echo $! >> $PIDS
