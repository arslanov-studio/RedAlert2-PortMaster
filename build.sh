#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Cross compilation on Linux x86_64. No installation files are used.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd -P)
export BASE=${WORK_DIR:-"$ROOT/out"}
mkdir -p "$BASE"/{cache,bin,arm}
cd "$BASE"
export PATH="$BASE/bin:/usr/lib/llvm-19/bin:$PATH"
export PKG_CONFIG_LIBDIR="$BASE/arm/usr/lib/aarch64-linux-gnu/pkgconfig:$BASE/arm/usr/share/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$BASE/arm"
export RA2_NM="$(command -v llvm-nm)" RA2_CXXFILT="$(command -v llvm-cxxfilt)"
export RA2_LLVM_MINGW="$BASE/llvm-mingw-20261020-ucrt-ubuntu-22.04-x86_64"
pin=90a431a750f8513a90d450020ec0f855d5545182
fetch(){
  local sha=$1 url=$2 target=$3
  if [[ ! -s $target ]]; then
    curl -fsSL --retry 4 --connect-timeout 25 --max-time 420 "$url" -o "$target.tmp"
    mv "$target.tmp" "$target"
  fi
  echo "$sha  $target" | sha256sum -c -
}
fetch d5d7d85074eac79b7c4d0b1b47571a27cf6ccd4e2a01e78e2735a10a02b1614d "https://codeload.github.com/meastes/redalert2-modern/tar.gz/$pin" cache/ra.tgz
fetch ef39a2e3f9a8a78296c40da701967dd1b0d0d6e267e483863ce70f8a03b4050c https://www.libsdl.org/release/SDL3-3.4.2.tar.gz cache/sdl.tgz
fetch 55064b60b991a1e1e8090b8c2f84e82b22cfe5903d12c159d65064cf5e8ae335 "https://github.com/mstorsjo/llvm-mingw/releases/download/20261020/$(basename "$RA2_LLVM_MINGW").tar.xz" cache/mingw.tar.xz
while read -r sha url; do
  file="cache/${url##*/}"
  fetch "$sha" "$url" "$file"
  dpkg-deb -x "$file" arm
done < "$ROOT/arm64.lock"
python3 - <<'PY'
from pathlib import Path
import os
root=Path('arm').resolve()
for p in root.rglob('*'):
    if p.is_symlink() and os.readlink(p).startswith('/'):
        dest=root/os.readlink(p).lstrip('/')
        p.unlink()
        p.symlink_to(os.path.relpath(dest,p.parent))
PY
ln -sf ../llvm-19/lib/libc++abi.a arm/usr/lib/aarch64-linux-gnu/libc++abi.a
cp "$ROOT/armcc" bin/armcc
chmod +x bin/armcc
ln -sf armcc bin/armc++
tar xf cache/mingw.tar.xz
tar xf cache/sdl.tgz
mkdir -p ra
tar xzf cache/ra.tgz --strip-components=1 -C ra
patch --batch -d ra -p1 < "$ROOT/arm64.patch"
cmake -S ra -B build -G Ninja -DCMAKE_TOOLCHAIN_FILE="$ROOT/toolchain.cmake" -DRA2_NATIVE_YR=ON \
 -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS="-stdlib=libc++" -DCMAKE_EXE_LINKER_FLAGS="-stdlib=libc++ -fuse-ld=lld" \
 -DRA2_LINUX_STATIC_LIBCXX=ON -DRA2_SDL_SOURCE="$BASE/SDL3-3.4.2" -DSDL_X11=OFF -DSDL_KMSDRM=ON \
 -DSDL_WAYLAND=ON -DSDL_OPENGL=OFF -DSDL_OPENGLES=ON -DSDL_VULKAN=OFF -DSDL_HIDAPI=OFF \
 -DSDL_LIBUDEV=ON -DSDL_WAYLAND_LIBDECOR=OFF -DSDL_ALSA=ON -DSDL_PULSEAUDIO=ON \
 -DCMAKE_NM="$RA2_NM" -DCMAKE_AR="$(command -v llvm-ar)" -DCMAKE_RANLIB="$(command -v llvm-ranlib)"
for name in VIDEO_DRIVER_KMSDRM VIDEO_DRIVER_WAYLAND VIDEO_RENDER_OGL_ES2 AUDIO_DRIVER_ALSA; do
  grep -Eq "^#define SDL_$name +1" build/sdl3/include-config-release/build_config/SDL_build_config.h
done
ninja -C build -j"${JOBS:-4}" ra2-native yr-native
bash "$ROOT/package.sh"
