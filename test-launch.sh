#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Exercise the actual launcher in an isolated fixture, with no installed files or real input devices.
set -eu
d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT
p="$d/test ports"
mkdir -p "$p/ra2pm" "$p/PortMaster" "$d/bin"
sed -e 's@^for controlfolder in .*; do@for controlfolder in "$here/PortMaster"; do@' "$1/Red Alert 2.sh" >"$p/Red Alert 2.sh"
cp "$1/ra2pm/controls.gptk" "$p/ra2pm/"
cat > "$p/PortMaster/control.txt" <<'TXT'
get_controls() { GPTOKEYB=/bin/true; }
pm_finish() { echo done > "$GAMEDIR/finished"; }
TXT
cd "$p/ra2pm"
printf '#!/bin/bash\necho aarch64\n' >"$d/bin/uname"
printf '#!/bin/bash\necho "glibc 2.35"\n' >"$d/bin/getconf"
printf '#!/bin/bash\necho "$0|$PM_RA2_SIZE|$*" >called\n' >ra2-native
cp ra2-native yr-native
printf '#!/bin/bash\nexit "${MENU_CODE:-0}"\n' >ra2-menu
chmod +x "$d/bin/"* ra2-menu ra2-native yr-native
export PATH="$d/bin:$PATH"
for game in 0 1; do
 for size in 0 1 2; do
  mode=(640x480 800x600 1024x768)
  engines=(ra2-native yr-native)
  echo "$game $size $size $game" > profile.txt
  bash "../Red Alert 2.sh" >/dev/null
  grep -Fqx "./${engines[game]}|${mode[size]}|--app --data-dir $p/ra2pm/gamedata" called
  button=(left right)
  grep -qx "a = mouse_${button[game]}" active.gptk
  grep -qx done finished
  rm called finished
 done
done
MENU_CODE=2 bash "../Red Alert 2.sh" >/dev/null
[[ ! -f called && -f finished ]]
echo "Launcher smoke tests passed"
