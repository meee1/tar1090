#!/bin/sh
# Run on the Pluto: sh /tmp/tar1090/start.sh [extra readsb args, e.g. --lat 1.23 --lon 4.56 --gain 60]
# Then browse to http://192.168.2.1:8080/
D=$(cd "$(dirname "$0")" && pwd)
mkdir -p /tmp/readsb
killall readsb busybox 2>/dev/null
"$D/busybox" httpd -p 8080 -h "$D/html"
exec "$D/readsb" --device-type plutosdr --write-json /tmp/readsb --write-json-every 1 --quiet "$@"
