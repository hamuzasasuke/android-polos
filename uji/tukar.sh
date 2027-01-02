#!/bin/bash
# Klik saat ukuran layar yang disimpan emulator tertukar, tanpa dan dengan pembetulan.
set -uo pipefail
cd "$(dirname "$0")/.."; export SIAPKAN=1; . uji/nyala.sh 30 google_atd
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
tukar() { echo ukuran-tukar > "$H/perintah"; sleep 3; grep "UJI ukuran" "$L" | tail -1; }
babak() { cek "$1-datar"; coba asli-Putarlayar 7; cek "$1-tegak"; tukar; cek "$1-tegak-ditukar"; coba titik-50-30 5; coba titik-30-60 5; coba gulir; coba asli-Putarlayar 7; cek "$1-datar-sesudahnya"; echo "--- tombol $1"; cat "$HOME/tombol.txt"; rm -f "$HOME/tombol.txt"; }
babak "${NAMA:-dengan}"; echo klik-Menu > "$H/perintah"; sleep 4; screencapture -x "$H/menu.png"; pkill -9 -f qemu-system; exit 0
