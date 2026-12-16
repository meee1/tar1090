#!/bin/bash
# Bake the tar1090 bundle into a Pluto / Pluto+ firmware image.
# Everything then runs from the RAM rootfs: no SD card, and the only flash writes are
# /mnt/jffs2/tar1090.conf (yours) and the one-time adsb.lol uuid.
#
# usage: pluto/build-frm.sh <input pluto.frm> [output.frm]
# Needs: u-boot-tools (mkimage), device-tree-compiler (dtc), cpio, gzip.
# The input is any firmware for your board (stock ADI release, Pluto+ build, ...);
# kernel, FPGA bitstream and device trees are kept as they are.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
IN=$(realpath "$1")
B=${BUILD_DIR:-$HERE/build}
OUT=$(realpath -m "${2:-$B/pluto-tar1090.frm}")
BUNDLE=$B/tar1090-pluto.tar.gz
[[ -f $BUNDLE ]] || "$HERE/build.sh"
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
cd "$W"

# .frm = FIT image + its md5 in hex; the FIT (an FDT) has its big-endian size at offset 4
size=$(od -An -tu4 --endian=big -j4 -N4 "$IN" | tr -d ' ')
head -c "$size" "$IN" > in.itb
[[ $(md5sum < in.itb | cut -c1-32) == $(tail -c +$((size + 1)) "$IN" | head -c 32) ]] \
    || { echo "$IN: not a pluto.frm (md5 trailer mismatch)"; exit 1; }

# Overlay archive: /opt/tar1090 + an init script. The kernel unpacks concatenated
# initramfs archives in order, so the original rootfs is appended to, never unpacked.
mkdir -p ov/opt ov/etc/init.d
tar -xzf "$BUNDLE" -C ov/opt
cat > ov/etc/init.d/S99tar1090 <<'EOF'
#!/bin/sh
case "$1" in
    start) sh /opt/tar1090/start.sh > /tmp/tar1090-boot.log 2>&1 & ;;
    stop) sh /opt/tar1090/start.sh stop ;;
esac
EOF
chmod 755 ov/etc/init.d/S99tar1090
(cd ov && { echo opt; find opt/tar1090; echo etc/init.d/S99tar1090; } \
    | cpio -o -H newc -R 0:0 --quiet | gzip -9) > overlay.cpio.gz

dumpimage -T flat_dt -p "$(dumpimage -l in.itb 2>/dev/null | awk '/^ Image [0-9]+ \(ramdisk/ {print $2; exit}')" \
    -o ramdisk.gz in.itb > /dev/null 2>&1
cat overlay.cpio.gz >> ramdisk.gz

# Rebuild the FIT with only the ramdisk data swapped; mkimage recomputes the hashes
dtc -q -I dtb -O dts in.itb 2>/dev/null \
    | awk '/^\t*ramdisk[@a-z0-9_-]* \{/ {r=1}
           r && /^\t*data = / {print "\t\t\tdata = /incbin/(\"ramdisk.gz\");"; r=0; next} {print}' > out.its
grep -q 'incbin/("ramdisk.gz")' out.its || { echo "no ramdisk node found in $IN"; exit 1; }
mkimage -f out.its out.itb > mkimage.log 2>&1 || { cat mkimage.log; exit 1; }
max=$((0x1E00000))  # qspi-linux partition, 30 MiB
(( $(stat -c %s out.itb) <= max )) || { echo "image $(stat -c %s out.itb) bytes > $max qspi-linux"; exit 1; }

md5sum out.itb | cut -d' ' -f1 | cat out.itb - > "$OUT"
ls -lh "$OUT"
