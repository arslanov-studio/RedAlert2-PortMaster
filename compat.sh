#!/bin/bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd -P)
cd "$BASE"
mkdir -p old compat
while read -r sha url; do
  file="cache/focal-${url##*/}"
  if [[ ! -s $file ]]; then
    curl -fsSL --retry 4 --max-time 300 "$url" -o "$file.tmp"
    mv "$file.tmp" "$file"
  fi
  echo "$sha  $file" | sha256sum -c -
  dpkg-deb -x "$file" old
done < "$ROOT/compat.lock"
python3 - <<'PY'
from pathlib import Path
import os
root=Path("old").resolve()
for p in root.rglob("*"):
    if p.is_symlink() and os.readlink(p).startswith("/"):
        dest=root/os.readlink(p).lstrip("/")
        p.unlink()
        p.symlink_to(os.path.relpath(dest,p.parent))
PY
python3 "$ROOT/compat.py"
armc++ -std=c++17 -Wall -O2 -stdlib=libc++ -Ira/port/include -Ira/vendor/launcher-assets \
 -Ira/platform/sdl -ISDL3-3.4.2/include -c "$ROOT/launcher.cpp" -o menu.o
bash "$ROOT/link-compat" -nostdlib++ menu.o build/sdl3/libSDL3.a arm/usr/lib/llvm-19/lib/{libc++.a,libc++abi.a} -lm -o compat/ra2-menu
