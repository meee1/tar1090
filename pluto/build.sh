#!/bin/bash
# Cross-build a self-contained tar1090 + readsb bundle for a stock ADALM-Pluto.
# Output: pluto/build/tar1090-pluto.tar.gz (or $BUILD_DIR)  (copy to the Pluto, see pluto/README.md)
# Needs: arm-linux-gnueabihf-gcc (with static libc), cmake, git, make
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
B=${BUILD_DIR:-$HERE/build}
P=$B/sysroot
STAGE=$B/stage
export CC=arm-linux-gnueabihf-gcc AR=arm-linux-gnueabihf-ar
ARCH="-mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard"
J=$(nproc)
mkdir -p "$B/src" "$P"
cd "$B/src"

get() { [[ -d $2 ]] || git clone -q --depth 1 --branch "$3" "$1" "$2"; }
get https://github.com/madler/zlib zlib v1.3.1
get https://github.com/facebook/zstd zstd v1.5.6
get https://github.com/analogdevicesinc/libiio libiio v0.25
get https://github.com/analogdevicesinc/libad9361-iio libad9361 v0.3
get https://github.com/wiedehopf/readsb readsb dev
get https://git.busybox.net/busybox busybox 1_36_1

(cd zlib && CFLAGS="$ARCH -O2" ./configure --static --prefix="$P" >/dev/null && make -s -j$J install)
make -s -C zstd/lib -j$J CFLAGS="$ARCH -O2" PREFIX="$P" install-static install-includes install-pc

CM=(-DCMAKE_SYSTEM_NAME=Linux -DCMAKE_C_COMPILER=$CC -DCMAKE_C_FLAGS="$ARCH -O2"
    -DCMAKE_INSTALL_PREFIX="$P" -DCMAKE_FIND_ROOT_PATH="$P" -DBUILD_SHARED_LIBS=OFF
    -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY)
# ponytail: local backend only, readsb runs on the Pluto itself
cmake -S libiio -B libiio/b "${CM[@]}" -DWITH_USB_BACKEND=OFF -DWITH_NETWORK_BACKEND=OFF \
    -DWITH_XML_BACKEND=OFF -DWITH_SERIAL_BACKEND=OFF -DWITH_IIOD=OFF -DWITH_TESTS=OFF \
    -DWITH_LOCAL_CONFIG=OFF -DWITH_ZSTD=OFF -DHAVE_DNS_SD=OFF -DPYTHON_BINDINGS=OFF \
    -DCPP_BINDINGS=OFF -DWITH_DOC=OFF -DWITH_MAN=OFF >/dev/null
cmake --build libiio/b -j$J >/dev/null
cmake --install libiio/b >/dev/null
cmake -S libad9361 -B libad9361/b "${CM[@]}" -DPYTHON_BINDINGS=OFF -DWITH_DOC=OFF >/dev/null
cmake --build libad9361/b -j$J --target ad9361 >/dev/null  # its test binary does not link static
cmake --install libad9361/b >/dev/null

# Pluto input path: table converter instead of per-sample float sqrt, no extra IQ copy
git -C readsb checkout -q -- . && git -C readsb apply --whitespace=nowarn "$HERE/readsb-pluto.patch"
make -s -C readsb clean
PKG_CONFIG_LIBDIR=$P/lib/pkgconfig:$P/share/pkgconfig PKG_CONFIG_SYSROOT_DIR= \
make -s -C readsb -j$J readsb PLUTOSDR=yes ZLIB_STATIC=yes DISABLE_INTERACTIVE=yes \
    OPTIMIZE="$ARCH -I$P/include -DSC16Q11_TABLE_BITS=8" LDFLAGS="-static -L$P/lib" \
    LIBS_SDR="-lad9361 -liio"

# busybox with only httpd + ntpd: Pluto firmware ships without them (fr24feed needs real time)
(cd busybox && make -s allnoconfig >/dev/null && \
 sed -i -e 's/# CONFIG_STATIC is not set/CONFIG_STATIC=y/' -e 's/# CONFIG_HTTPD is not set/CONFIG_HTTPD=y/' -e 's/# CONFIG_LFS is not set/CONFIG_LFS=y/' \
        -e 's/# CONFIG_NTPD is not set/CONFIG_NTPD=y/' \
        -e 's/# CONFIG_FEATURE_HTTPD_GZIP is not set/CONFIG_FEATURE_HTTPD_GZIP=y/' .config && \
 { yes "" || true; } | make -s oldconfig >/dev/null && make -s -j$J CROSS_COMPILE=arm-linux-gnueabihf-)

rm -rf "$STAGE" && mkdir -p "$STAGE/tar1090/html"
cp readsb/readsb busybox/busybox "$STAGE/tar1090/"
arm-linux-gnueabihf-strip "$STAGE/tar1090/readsb" "$STAGE/tar1090/busybox"
cp -r "$HERE/../html/." "$STAGE/tar1090/html/"
ln -s /tmp/readsb "$STAGE/tar1090/html/data"
cp "$HERE/start.sh" "$HERE/autorun.sh" "$HERE/tar1090.conf.example" "$STAGE/tar1090/"
cp /etc/ssl/certs/ca-certificates.crt "$STAGE/tar1090/"  # Pluto has no CA bundle; fr24feed needs one
# ponytail: no aircraft type DB (adds ~40MB of git clone); map + tracks work without it
tar -C "$STAGE" -czf "$B/tar1090-pluto.tar.gz" tar1090
ls -lh "$B/tar1090-pluto.tar.gz"
