#!/bin/bash
# Klik sesudah Android disimpan dalam posisi tegak lalu dilanjutkan, tanpa dan dengan pembetulan ukuran layar.
set -uo pipefail
cd "$(dirname "$0")/.."; export SIAPKAN=1 SNAP=-no-snapshot-load; . uji/nyala.sh 30 google_atd
H="$PWD/hasil-uji"; A="$S/platform-tools/adb"
for i in $(seq 150); do "$A" shell getevent -pl 2>/dev/null | grep -q qwerty2 && break; sleep 5; done; echo "perangkat siap: $("$A" shell getprop ro.build.version.release)"
"$A" shell getevent -lt > "$H/getevent.txt" 2>&1 &
sleep 4
coba() { # nama perintah
  local a=$(wc -l < "$H/getevent.txt"); echo "$1" > "$H/perintah"; sleep "${2:-7}"
  echo "== $1"; tail -n +$((a + 1)) "$H/getevent.txt" | tr -d '\r' | sed 's/^\[ *[0-9.]*\] //; s/\/dev\/input\///' | grep -vE "SYN_REPORT|MT_TOUCH_M|MT_PRESSURE|MT_ORIENT" | awk '{printf "%s%s ", $3, ($4 ~ /^[0-9a-f]+$/ ? ":" strtonum("0x" $4) : ":" $4)} END{print ""}' | cut -c1-900
}
type gawk >/dev/null 2>&1 && awk() { gawk "$@"; }
cek() { echo "#### $1"; coba titik-25-25 5; coba titik-80-90 5; }
cek awal; coba asli-Putarlayar 7; cek tegak; echo ukuran-1 > "$H/perintah"; sleep 3; grep "UJI ukuran" "$H/emulator.txt"; cek tegak-terputar
"$A" emu avd snapshot save coba; "$A" emu avd snapshot list; sleep 3; pkill -9 -f qemu-system; sleep 4
lanjut() { # nama
  rm -f "$HOME/tombol.txt"; DYLD_INSERT_LIBRARIES=/tmp/jendela.dylib:/tmp/tombol.dylib "$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -feature QtRawKeyboardInput -snapshot coba -no-snapshot-save -no-nested-warnings > "$H/emulator-$1.txt" 2>&1 &
  sleep 75; echo ok > "$H/perintah"; sleep 5; grep -iE "snapshot" "$H/emulator-$1.txt" | head -3; "$A" wait-for-device; : > "$H/getevent.txt"; "$A" shell getevent -lt > "$H/getevent.txt" 2>&1 & sleep 6
  cek "$1-tegak"; screencapture -x "$H/$1.png"; coba asli-Putarlayar 7; cek "$1-datar"; coba asli-Putarlayar 7; cek "$1-tegak-lagi"; echo "--- tombol $1"; cat "$HOME/tombol.txt"; pkill -9 -f qemu-system; sleep 4; }
ANDROIDPOLOS_TANPA_UKURAN=1 lanjut tanpa; unset ANDROIDPOLOS_TANPA_UKURAN; lanjut dengan; exit 0
