#!/bin/bash
# Uji tombol jendela di Mac Intel dengan emulator Google asli (versi yang sama) dan Android x86_64.
set -uo pipefail
cd "$(dirname "$0")/.."
H="$PWD/hasil-uji"; mkdir -p "$H"; export UJI_HASIL="$H" ANDROID_EMULATOR_WAIT_TIME_BEFORE_KILL=90
S="$HOME/uji-sdk"; I=system-images/android-36/google_apis; B=https://dl.google.com/android/repository
mkdir -p "$S/platforms" "$S/platform-tools" "$S/$I" "$S/avd/polos.avd"
curl -fsSL -o /tmp/e.zip $B/emulator-darwin_x64-16970787.zip && ditto -x -k /tmp/e.zip "$S"
curl -fsSL -o /tmp/i.zip $B/sys-img/google_apis/x86_64-36_r07.zip && ditto -x -k /tmp/i.zip "$S/$I"
curl -fsSL -o /tmp/p.zip $B/platform-tools_r37.0.3-darwin.zip && ditto -x -k /tmp/p.zip "$S"
printf 'path=%s\ntarget=android-36\n' "$S/avd/polos.avd" > "$S/avd/polos.ini"
sed -e 's/@CORE@/4/; s/@RAM@/3072/; s/android-37.2/android-36/g; s/arm64-v8a/x86_64/; s/=arm64/=x86_64/; s/google_apis_playstore/google_apis/; s/PlayStore.enabled=true/PlayStore.enabled=false/' perangkat.ini > "$S/avd/polos.avd/config.ini"
clang -dynamiclib -fobjc-arc -framework AppKit -o /tmp/jendela.dylib jendela.m masukan.m
clang -dynamiclib -fobjc-arc -framework AppKit -framework Carbon -o /tmp/tombol.dylib uji/tombol.m
cp ikon.icns "$HOME/ikon.icns"
export ANDROID_HOME="$S" ANDROID_SDK_ROOT="$S" ANDROID_AVD_HOME="$S/avd"
# Driver OpenGL di mesin virtual GitHub jatuh setiap jendela berubah ukuran, jadi uji ini memakai swiftshader.
skenario() {  # nama, lalu urutan perintah
  N=$1; shift; echo "=== $N: $*"; L="$H/emulator-$N.txt"; rm -f "$H/perintah"
  DYLD_INSERT_LIBRARIES=/tmp/jendela.dylib:/tmp/tombol.dylib "$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -feature QtRawKeyboardInput -no-snapshot > "$L" 2>&1 &
  E=$!; sleep 40
  if [ -n "${TUNGGU:-}" ]; then for i in $(seq 50); do [ "$("$S/platform-tools/adb" shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = 1 ] && { echo "Android menyala"; sleep 15; break; }; sleep 5; done; fi
  for p in ok "$@"; do echo "$p" > "$H/perintah"; sleep 9; K=$((${K:-0} + 1)); screencapture -x "$H/$N-$K-$p.png"; kill -0 $E 2>/dev/null || break; done
  for i in $(seq 15); do kill -0 $E 2>/dev/null || break; [ "$p" = merah ] && sleep 4; done
  if kill -0 $E 2>/dev/null; then X="masih hidup"; pkill -9 -f qemu-system; else wait $E; X="berhenti dengan kode $?"; fi
  grep -A45 '^UJI' "$L" | grep -vE 'INFO|WARNING'
  case "$p:$X" in merah:"berhenti dengan kode 0"|[!m]*:"masih hidup") echo "LULUS  $N: $X";; *) echo "GAGAL  $N: $X setelah $p"; G=1;; esac
  find /tmp/android-runner -name "*.dmp" 2>/dev/null | sed "s/^/  DUMP setelah $N: /"; find /tmp/android-runner -name "*.dmp" -exec cp {} "$H/" \;; ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i qemu | sed "s/^/  LAPORAN $N: /"
  sleep 4
}
G=0
# layar uji 1920x1080: ruang isi jendela yang diperbesar 1920x942, sama seperti hitungan di main.swift
sed -i '' -e 's/^hw.lcd.width=.*/hw.lcd.width=2446/; s/^skin.name=.*/skin.name=2446x1200/' "$S/avd/polos.avd/config.ini"
skenario penuh zoom hijau hijau
L=$(grep "setelah zoom: 'Android Polos'" "$H/emulator-penuh.txt"); echo "$L" | grep -qE '\{19(1[6-9]|2[0-2]), 970\}' && echo "LULUS  jendela diperbesar tanpa celah" || { echo "GAGAL  masih ada celah: $L"; G=1; }
skenario semua kuning kembali hijau hijau zoom merah
skenario klik asli-Putarlayar asli-Kembali asli-Lainnya
exit $G
