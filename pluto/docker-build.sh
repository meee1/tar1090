#!/bin/bash
# Build everything in Docker: the tar1090 bundle and a firmware image with it baked in.
# usage: pluto/docker-build.sh [base pluto.frm]
#   no base: ADI's stock ADALM-Pluto firmware ($ADI_FW, default v0.40) is downloaded
#   Pluto+ : pass your Pluto+ pluto.frm
# Output in pluto/build-docker/: tar1090-pluto.tar.gz, pluto-tar1090.frm
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ADI_FW=${ADI_FW:-v0.40}
mounts=()
base=/src/pluto/build-docker/adi-$ADI_FW/pluto.frm
if [[ $# -gt 0 ]]; then
    mounts=(-v "$(realpath "$1"):/base.frm:ro")
    base=/base.frm
fi
mkdir -p "$HERE/build-docker"

docker build -q -t tar1090-pluto-builder "$HERE" > /dev/null
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -e BUILD_DIR=/src/pluto/build-docker \
    -e ADI_FW="$ADI_FW" -e BASE="$base" -v "$HERE/..:/src" "${mounts[@]}" -w /src \
    tar1090-pluto-builder bash -euc '
        if [[ $BASE == */adi-* && ! -f $BASE ]]; then
            d=$(dirname "$BASE"); mkdir -p "$d"
            curl -sfL -o "$d/fw.zip" "https://github.com/analogdevicesinc/plutosdr-fw/releases/download/$ADI_FW/plutosdr-fw-$ADI_FW.zip"
            unzip -o -q "$d/fw.zip" pluto.frm -d "$d" && rm "$d/fw.zip"
        fi
        pluto/build.sh
        pluto/build-frm.sh "$BASE"'
