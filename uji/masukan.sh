#!/bin/bash
# Keyboard dan trackpad di Mac: memeriksa peristiwa yang benar-benar sampai ke perangkat masukan Android.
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
coba klik-layar; coba klik-kanan; coba kunci-53; coba kunci-2-c; coba kunci-51-c; coba kunci-48-o; coba kunci-8-t; coba kunci-0-s; coba kunci-123; coba kunci-16-t; coba kunci-49; coba kunci-36; coba kunci-18; coba kunci-116; coba kunci-cmd; coba kunci-11-c; coba kunci-123-c
coba tiga-atas; coba tiga-bawah; coba tiga-kanan; coba tiga-kiri; coba tiga-ketuk; sleep 8; coba gulir; coba gulir-jauh 9; coba jari-bawah; coba jari-cepat; coba jari-tahan; coba cubit; coba asli-Kembali; coba asli-Besarkansuara
coba asli-Putarlayar 10; coba klik-layar; coba gulir
echo "== tombol emulator dengan panel disembunyikan"; echo sembunyikan-panel > "$H/perintah"; sleep 4
for t in Putarlayar Putarlayar Tangkapanlayar Lainnya; do echo "asli-$t" > "$H/perintah"; sleep 25; screencapture -x "$H/tombol-$t.png"; done; ls -la "$HOME/Pictures/Android Polos"
echo "sesi adb: $(pgrep -fl "emulator-5554 shell" | head -3)"; echo "--- tombol.txt"; cat "$HOME/tombol.txt"; grep -A30 "UJI CRASH" "$H/emulator.txt"; pkill -9 -f qemu-system; exit 0
