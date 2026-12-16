# tar1090 on a stock ADALM-Pluto

readsb (with its built-in PlutoSDR backend) decodes on the Pluto itself, and busybox httpd serves tar1090.
Everything is statically linked, so no firmware changes are needed. It runs from RAM, so reload it after each reboot.

Build (Ubuntu/Debian host: `gcc-arm-linux-gnueabihf cmake git make`):

    pluto/build.sh

Load and run (default password `analog`):

    ssh root@192.168.2.1 'tar xzf - -C /tmp' < pluto/build/tar1090-pluto.tar.gz
    ssh root@192.168.2.1 'sh /tmp/tar1090/start.sh --lat 1.23 --lon 4.56'

Then open http://192.168.2.1:8080/. Extra readsb args (e.g. `--gain`) go after `start.sh`.
Not included: aircraft type/operator DB (wiedehopf/tar1090-db) and tar1090.sh history chunks.
