#!/bin/bash
# Klik di Mac sesudah jendela diputar, diperbesar, dan dibuat layar penuh.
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
cek() { echo "#### $1"; coba titik-25-25 4; coba titik-80-90 4; screencapture -x "$H/putar-$1.png"; }
cek awal; coba asli-Putarlayar 6; cek tegak; coba gulir-jauh 8; coba jari-bawah; coba jari-cepat; coba jari-tahan; cek tegak-gulir; coba zoom 5; cek tegak-zoom; coba zoom 5; cek tegak-zoom2
coba asli-Putarlayar 6; cek datar; coba zoom 5; cek datar-zoom; coba asli-Putarlayar 6; cek datar-zoom-tegak; coba gulir; coba jari-bawah; cek sesudah-gulir; coba cubit; cek sesudah-cubit; coba tiga-atas; coba tiga-kanan; cek sesudah-tiga
coba hijau 8; cek penuh-tegak; coba hijau 8; cek kembali-tegak; coba asli-Putarlayar 6; coba hijau 8; cek penuh-datar; "$A" shell true; "$A" emu rotate; sleep 6; cek penuh-datar-putar
echo "--- turun=$(grep -c "ABS_MT_TRACKING_ID *0000" "$H/getevent.txt") naik=$(grep -c "ABS_MT_TRACKING_ID *ffff" "$H/getevent.txt")"; cat "$HOME/tombol.txt"; echo "--- rincian"; grep -E "UJI (titik|  anak)|UJI setelah.*Android Polos" "$H/emulator.txt"; pkill -9 -f qemu-system; exit 0
