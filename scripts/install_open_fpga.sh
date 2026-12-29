#!/bin/bash
# Installs the open-source FPGA tools of `make route` under ~/tools: Yosys, sv2v,
# nextpnr for 7-series, and the Project X-Ray device data and bitstream tools.
# Takes about 10 minutes, because nextpnr is built from source. Linux on x86-64 only.
#
# Needs: sudo apt-get install cmake g++ libboost-all-dev libeigen3-dev python3-venv unzip
set -euo pipefail
cd "$(dirname "$0")/.."
. ./versions.env
. scripts/lib.sh

if [ "$(uname -s)-$(uname -m)" != Linux-x86_64 ]; then
  echo "This flow is set up for Linux on x86-64 only" >&2
  exit 1
fi

dest=$HOME/tools/open-fpga
pins=$(grep -E '^(OSS_CAD|SV2V|NEXTPNR|PRJXRAY)' versions.env)
if [ -e "$dest/complete" ] && [ "$(cat "$dest/complete")" = "$pins" ]; then
  echo "Already installed: $dest"
  exit 0
fi
rm -rf "$dest"
mkdir -p "$dest/bin"
jobs=$(nproc)

# checkout REPOSITORY COMMIT FOLDER
checkout() {
  git init -q "$3"
  git -C "$3" fetch -q --depth 1 "https://github.com/$1" "$2"
  git -C "$3" -c advice.detachedHead=false checkout -q FETCH_HEAD
}

echo "Yosys (OSS CAD Suite $OSS_CAD_VERSION)"
url=https://github.com/YosysHQ/oss-cad-suite-build/releases/download/$OSS_CAD_VERSION
download_verified "$url/oss-cad-suite-linux-x64-${OSS_CAD_VERSION//-/}.tgz" \
  "$OSS_CAD_SHA256_LINUX_X64" "$dest/suite.tgz"
tar xzf "$dest/suite.tgz" -C "$dest"
# A wrapper instead of a link, because yosys finds its libraries relative to its own path.
printf '#!/bin/sh\nexec "%s" "$@"\n' "$dest/oss-cad-suite/bin/yosys" > "$dest/bin/yosys"
chmod +x "$dest/bin/yosys"

echo "sv2v $SV2V_VERSION"
download_verified "https://github.com/zachjs/sv2v/releases/download/v$SV2V_VERSION/sv2v-Linux.zip" \
  "$SV2V_SHA256_LINUX_X64" "$dest/sv2v.zip"
unzip -qoj "$dest/sv2v.zip" sv2v-Linux/sv2v -d "$dest/bin"

echo "Project X-Ray device data"
checkout openXC7/prjxray-db "$PRJXRAY_DB_COMMIT" "$dest/prjxray-db"

echo "nextpnr"
checkout openXC7/nextpnr "$NEXTPNR_COMMIT" "$dest/nextpnr"
git -C "$dest/nextpnr" submodule --quiet update --init --recursive --depth 1
cmake -S "$dest/nextpnr" -B "$dest/nextpnr-build" -DARCH=himbaechel -DHIMBAECHEL_UARCH=xilinx \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_GUI=OFF -DBUILD_PYTHON=OFF -DBUILD_TESTS=OFF \
  -DHIMBAECHEL_PRJXRAY_DB="$dest/prjxray-db" -DHIMBAECHEL_XILINX_DEVICES=xc7a50t \
  > "$dest/nextpnr.log"
cmake --build "$dest/nextpnr-build" --target nextpnr-himbaechel -j "$jobs" \
  >> "$dest/nextpnr.log" 2>&1
ln -s ../nextpnr-build/nextpnr-himbaechel "$dest/bin/nextpnr-himbaechel"

# The XC7A35T is an XC7A50T die. This file scales its delays to the slow corner that
# Vivado uses for speed grade -1; see gen/timing-cal/README.md in nextpnr.
echo "Chip database with calibrated delays"
gen=$dest/nextpnr/himbaechel/uarch/xilinx/gen
PYTHONPATH=$dest/nextpnr/himbaechel python3 "$gen/xilinx_gen.py" \
  --xray "$dest/prjxray-db/artix7" --device xc7a50t \
  --timing-cal "$gen/timing-cal/xc7a50t-1.slow.cal.json" --bba "$dest/chipdb.bba" > "$dest/chipdb.log"
"$dest/nextpnr-build/bba/bbasm" --l "$dest/chipdb.bba" "$dest/chipdb-xc7a50t.bin"

echo "Bitstream tools"
checkout openXC7/prjxray "$PRJXRAY_COMMIT" "$dest/prjxray"
git -C "$dest/prjxray" submodule --quiet update --init --depth 1 third_party/abseil-cpp \
  third_party/fasm third_party/gflags third_party/googletest third_party/sanitizers-cmake \
  third_party/yaml-cpp
cmake -S "$dest/prjxray" -B "$dest/prjxray/build" -DCMAKE_BUILD_TYPE=Release > "$dest/prjxray.log" 2>&1
cmake --build "$dest/prjxray/build" --target xc7frames2bit -j "$jobs" >> "$dest/prjxray.log" 2>&1
python3 -m venv "$dest/venv"
"$dest/venv/bin/pip" install -q intervaltree numpy pyjson5 pyyaml simplejson textx \
  "$dest/prjxray/third_party/fasm"

rm "$dest/suite.tgz" "$dest/sv2v.zip" "$dest/chipdb.bba"
echo "$pins" > "$dest/complete"
echo "Installed: $dest"
