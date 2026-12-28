#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# PortMaster. The package and the data directory may have spaces in their paths.
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P) || exit 1
XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
for controlfolder in /opt/system/Tools/PortMaster /opt/tools/PortMaster "$XDG_DATA_HOME/PortMaster" "$here/PortMaster" /roms/ports/PortMaster; do
  [[ -f "$controlfolder/control.txt" ]] && break
done
GAMEDIR="$here/ra2pm"
[[ -d "$GAMEDIR" ]] || exit 1
cd "$GAMEDIR" || exit 1
[[ ! -f log.txt ]] || mv -f log.txt log.previous.txt
exec > >(tee "$GAMEDIR/log.txt") 2>&1
printf 'RA2 PortMaster 0.1.0  %s\n' "$(date)"
uname -smr
getconf GNU_LIBC_VERSION 2>/dev/null
grep -E 'MemTotal|MemAvailable' /proc/meminfo
if [[ -r /proc/device-tree/model ]]; then tr -d '\0' </proc/device-tree/model; echo; fi
fail() { echo "$1"; if type pm_message >/dev/null 2>&1; then pm_message "$1"; fi; sleep 6; exit 1; }
[[ -r "$controlfolder/control.txt" ]] || fail "Установите PortMaster / Install PortMaster"
source "$controlfolder/control.txt"
[[ ! -f "$controlfolder/mod_${CFW_NAME}.txt" ]] || source "$controlfolder/mod_${CFW_NAME}.txt"
get_controls
GAMEDIR="$here/ra2pm"
cd "$GAMEDIR" || exit 1
cleanup_ra2() {
  if [[ -n "$mapper_pid" ]]; then kill "$mapper_pid" 2>/dev/null; wait "$mapper_pid" 2>/dev/null; fi
  if type pm_finish >/dev/null 2>&1; then pm_finish; fi
}
trap cleanup_ra2 EXIT
trap 'exit 130' INT TERM
[[ $(uname -m) == aarch64 || $(uname -m) == arm64 ]] || fail "Требуется 64-битная прошивка ARM64"
if type getconf >/dev/null 2>&1; then
  version=$(getconf GNU_LIBC_VERSION 2>/dev/null)
  if [[ $version =~ ^glibc\ 2\.([0-9]+) && ${BASH_REMATCH[1]} -lt 31 ]]; then
    fail "Требуется glibc 2.31 или новее / Found $version"
  fi
fi
export SDL_GAMECONTROLLERCONFIG="${sdl_controllerconfig:-$SDL_GAMECONTROLLERCONFIG}"
export RA2_NATIVE_TOUCH_UI=0 RA2_NATIVE_IGNORE_FOCUS=1 RA2_NATIVE_FOCUS_PAUSE=0 RA2_NATIVE_LOG_STDERR=1
export XDG_CONFIG_HOME="$GAMEDIR/user/config" XDG_DATA_HOME="$GAMEDIR/user/data" XDG_STATE_HOME="$GAMEDIR/user/state"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" gamedata || fail "Проверьте карту памяти"
[[ -z $WAYLAND_DISPLAY ]] || echo "Wayland $WAYLAND_DISPLAY"
for binary in ra2-menu ra2-native yr-native; do
  [[ -x "./$binary" ]] || chmod +x "./$binary" || fail "Нет доступа к $binary"
done
if type pm_platform_helper >/dev/null 2>&1; then pm_platform_helper "$GAMEDIR/ra2-menu" >/dev/null; fi
./ra2-menu
menu_status=$?
[[ $menu_status != 2 ]] || exit 0
[[ $menu_status == 0 ]] || fail "Ошибка меню / See ra2pm/log.txt ($menu_status)"
read -r game size speed swap <profile.txt || fail "Ошибка чтения profile.txt"
case "$game" in 0) engine=ra2-native;; 1) engine=yr-native;; *) exit 1;; esac
case "$size" in 0) export PM_RA2_SIZE=640x480;; 1) export PM_RA2_SIZE=800x600;; 2) export PM_RA2_SIZE=1024x768;; *) exit 1;; esac
case "$speed" in 0) scale=6;; 1) scale=10;; 2) scale=15;; *) exit 1;; esac
case "$swap" in 0) a=left; b=right;; 1) a=right; b=left;; *) exit 1;; esac
{
  printf 'a = mouse_%s\nb = mouse_%s\ndeadzone_scale = %s\n' "$a" "$b" "$scale"
  cat controls.gptk
} > active.gptk || fail "Ошибка записи раскладки"
[[ -n $GPTOKEYB ]] || fail "Не найден gptokeyb / Update PortMaster"
# PortMaster defines GPTOKEYB as a command with optional arguments.
$GPTOKEYB "$engine" -c "$GAMEDIR/active.gptk" &
mapper_pid=$!
if type pm_platform_helper >/dev/null 2>&1; then pm_platform_helper "$GAMEDIR/$engine" >/dev/null; fi
echo "Starting $engine  $PM_RA2_SIZE  speed=$scale  swap=$swap"
"./$engine" --app --data-dir "$GAMEDIR/gamedata"
rc=$?
echo "Exit $rc"
if [[ $rc != 0 ]]; then echo "Сохраните ra2pm/log.txt"; sleep 4; fi
exit "$rc"
