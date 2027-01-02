#!/bin/bash
# Menguji tombol baris judul terhadap Android yang benar-benar menyala: bash uji/nyala.sh <api> <jenis citra>
set -uo pipefail
cd "$(dirname "$0")/.."
H="$PWD/hasil-uji"; mkdir -p "$H"; export UJI_HASIL="$H" ANDROID_EMULATOR_WAIT_TIME_BEFORE_KILL=30 ANDROID_I_WANT_MY_TCG=yes
if [ "$(uname -m)" = arm64 ]; then X=arm64-v8a; C=arm64; M=aarch64; else X=x86_64; C=x86_64; M=x64; fi
S="$HOME/uji-sdk"; I=system-images/android-$1/$2; B=https://dl.google.com/android/repository
mkdir -p "$S/platforms" "$S/$I" "$S/avd/polos.avd"
curl -fsS -o /tmp/s.xml "$B/sys-img/$2/sys-img2-3.xml"
Z=$(xmllint --xpath "string(//remotePackage[@path='system-images;android-$1;$2;$X']//url)" /tmp/s.xml); [ "$1" = 37.2 ] && Z=$X-37.2_r08.zip; sw_vers; echo "citra $Z"
curl -fsSL -o /tmp/e.zip $B/emulator-darwin_$M-16970787.zip && ditto -x -k /tmp/e.zip "$S"
curl -fsSL -o /tmp/i.zip "$B/sys-img/$2/$Z" && ditto -x -k /tmp/i.zip "$S/$I"
curl -fsSL -o /tmp/p.zip $B/platform-tools_r37.0.3-darwin.zip && ditto -x -k /tmp/p.zip "$S"
printf 'path=%s\ntarget=android-%s\n' "$S/avd/polos.avd" "$1" > "$S/avd/polos.ini"
sed -e "s/@CORE@/4/; s/@RAM@/4096/; s/arm64-v8a/$X/; s/=arm64/=$C/; s/google_apis_playstore/$2/; s/android-37.2/android-$1/g; s/PlayStore.enabled=true/PlayStore.enabled=false/" perangkat.ini > "$S/avd/polos.avd/config.ini"
clang -dynamiclib -fobjc-arc -framework AppKit -o /tmp/jendela.dylib jendela.m masukan.m
clang -dynamiclib -fobjc-arc -framework AppKit -framework Carbon -o /tmp/tombol.dylib uji/tombol.m
export ANDROID_HOME="$S" ANDROID_SDK_ROOT="$S" ANDROID_AVD_HOME="$S/avd"; A="$S/platform-tools/adb"; L="$H/emulator.txt"; "$A" start-server > /dev/null 2>&1; sleep 2
if [ -n "${REKAM:-}" ]; then
  for v in tanpa jendela tombol; do
    case $v in tanpa) D=;; jendela) D=/tmp/jendela.dylib;; tombol) D=/tmp/tombol.dylib;; esac
    DYLD_INSERT_LIBRARIES=$D "$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -feature QtRawKeyboardInput -no-snapshot -no-nested-warnings ${ARG:-} > "$H/rekam-$v.txt" 2>&1 &
    E=$!; for t in 12 30; do sleep 14; sample $E 2 -file "$H/rekam-$v-$t.sample" > /dev/null 2>&1; screencapture -x "$H/rekam-$v-$t.png"; done
    sleep 15; kill -0 $E 2>/dev/null && echo "$v: hidup" || echo "$v: mati"; grep hanging "$H/rekam-$v.txt" | head -2; pkill -9 -f qemu-system; sleep 4
  done; exit 0
fi
DYLD_INSERT_LIBRARIES=/tmp/jendela.dylib:/tmp/tombol.dylib "$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -feature QtRawKeyboardInput ${SNAP:--no-snapshot} -no-nested-warnings ${ARG:-} > "$L" 2>&1 &
E=$!; sleep 12; [ -n "${HANYA_JENDELA:-}" ] && { sample $E 2 -file "$H/awal.sample" > /dev/null 2>&1; screencapture -x "$H/awal.png"; }; sleep 24; echo ok > "$H/perintah"
if [ -n "${SIAPKAN:-}" ]; then return 0; fi
if [ -n "${HANYA_JENDELA:-}" ]; then  # tanpa menunggu Android menyala: cukup melihat reaksi jendela
  sleep 8
  for p in asli-Putarlayar mouse-Putarlayar klik-Putarlayar asli-Lainnya; do kill -0 $E 2>/dev/null || break; echo "$p" > "$H/perintah"; sleep 15; screencapture -x "$H/$p.png"; done
  kill -0 $E 2>/dev/null && echo "emulator hidup" || echo "emulator mati"
  grep -A40 -E '^UJI' "$L" | grep -vE "INFO|WARNING|adb command"
  find "$HOME/Library/Logs/DiagnosticReports" -name 'qemu*' -exec cp {} "$H/" ';'
  pkill -9 -f qemu-system; exit 0
fi
T0=$(date +%s); for i in $(seq ${BATAS:-120}); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 6; done
echo "menyala=$("$A" shell getprop sys.boot_completed 2>/dev/null) setelah $(( $(date +%s) - T0 )) detik"; sleep 30
fokus() { "$A" shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r'; }
tekan() { echo "$1" > "$H/perintah"; sleep 8; screencapture -x "$H/$1.png"; }
suara() { "$A" shell dumpsys audio 2>/dev/null | tr -d '\r' | grep -A12 'STREAM_MUSIC:' | grep -m1 -iE 'streamVolume|Current'; }
layar() { "$A" shell dumpsys power 2>/dev/null | tr -d '\r' | grep -m1 mWakefulness=; }
echo asli-Tangkapanlayar > "$H/perintah"; for i in $(seq 35); do ls "$HOME/Pictures/Android Polos"/*.png >/dev/null 2>&1 && grep -q "Tangkapan layar" "$HOME/tombol.txt" && break; sleep 2; done; screencapture -x "$H/kabar.png"; ls -l "$HOME/Pictures/Android Polos"; cp "$HOME/Pictures/Android Polos/"*.png "$H/"; grep Tangkapan "$HOME/tombol.txt"
echo "suara awal: $(suara)"; tekan asli-Besarkansuara; tekan asli-Besarkansuara; echo "suara naik: $(suara)"; tekan asli-Kecilkansuara; echo "suara turun: $(suara)"
echo "daya awal: $(layar)"; tekan asli-Tomboldaya; echo "daya mati: $(layar)"; tekan asli-Tomboldaya; echo "daya nyala: $(layar)"
tekan asli-Kembali; tekan asli-Beranda; tekan asli-Aplikasiterakhir; tekan asli-Putarlayar; tekan asli-Lainnya
echo "--- tombol.txt"; cat "$HOME/tombol.txt"; : > "$H/getevent.txt"
grep -E '^UJI' "$L" | grep -vE "gaya=14|tombol ada"; echo "--- peristiwa di Android"; grep KEY_ "$H/getevent.txt" | tail -40
pkill -9 -f qemu-system; exit 0
