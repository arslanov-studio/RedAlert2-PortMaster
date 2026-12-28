#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd -P)
cd "${BASE:?Build directory is missing}"
bash "$ROOT/compat.sh"
mkdir -p dist
stage=$(mktemp -d "$BASE/stage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cp -a "$ROOT/ports/." "$stage/"
dst="$stage/ra2pm"
chmod +x "$stage/Red Alert 2.sh"
bash -n "$stage/Red Alert 2.sh"
python3 -m json.tool "$dst/port.json" >/dev/null
if [[ -n $(find "$dst/gamedata" -mindepth 1 ! -name README.txt -print -quit) ]]; then
  echo "Never package the player's data" >&2
  exit 2
fi
llvm-strip -o "$dst/ra2-menu" compat/ra2-menu
llvm-strip -o "$dst/ra2-native" compat/ra2-native
llvm-strip -o "$dst/yr-native" compat/yr-native
chmod +x "$dst"/{ra2-menu,ra2-native,yr-native}
cp ra/vendor/launcher-assets/IBMPlexSans-Regular.ttf "$dst/font.ttf"
cp "$ROOT/README.md" "$dst/README-RU.txt"
sh ra/packaging/notices.sh "$dst/licenses" SDL3-3.4.2/LICENSE.txt
cp arm/usr/share/doc/libc++-19-dev/copyright "$dst/licenses/llvm.txt"
cp /usr/share/common-licenses/Apache-2.0 "$dst/licenses/Apache-2.0.txt"
cat > "$dst/licenses/SOURCE.txt" <<'TXT'
RedAlert2-PortMaster 0.1.0. Handheld adaptation, 2026-12-28. GPL-3.0-or-later.
Sources and build scripts: https://github.com/arslanov-studio/RedAlert2-PortMaster
The source companion includes build.sh, arm64.patch and launcher.cpp.
Upstream commit https://github.com/meastes/redalert2-modern/tree/90a431a750f8513a90d450020ec0f855d5545182
SDL 3.4.2 is statically linked. https://www.libsdl.org/release/SDL3-3.4.2.tar.gz
See THIRD_PARTY.md for the upstream notices. No original installation data included.
TXT
(
 cd "$dst"
 export SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy SDL_RENDER_DRIVER=software
 for f in ra2-menu ra2-native yr-native; do
   file "$f" | grep 'ARM aarch64'
   glibc=$(readelf --version-info "$f" | grep -oE 'GLIBC_2\.[0-9]+' | sort -uV | tail -1)
   echo "$f requires $glibc"
   [[ ${glibc#GLIBC_2.} -le 31 ]]
 done
 for abi in old arm; do
 for model in cortex-a35 cortex-a55; do
   for f in ra2-native yr-native; do
     echo "Smoke $model $f"
     timeout 30 qemu-aarch64 -cpu "$model" -L "$BASE/$abi" "./$f" --smoke-test
   done
   timeout 30 qemu-aarch64 -cpu "$model" -L "$BASE/$abi" ./ra2-menu --preview
   test -s preview.bmp
   mv preview.bmp "$BASE/dist/$model.bmp"
 done
 done
)
bash "$ROOT/test-launch.sh" "$stage"
archive="$BASE/dist/RedAlert2-PortMaster-0.1.0-arm64.zip"
(cd "$stage"; zip -q -X -r "$stage/release.zip" "Red Alert 2.sh" ra2pm)
mv "$stage/release.zip" "$archive"
unzip -tq "$archive"
(cd dist && sha256sum *.zip >SHA256SUMS)
