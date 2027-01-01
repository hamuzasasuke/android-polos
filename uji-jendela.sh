#!/bin/bash
# Uji tombol jendela dengan Android Emulator sungguhan di Mac Intel (versi emulator sama, Android x86_64).
set -uo pipefail
cd "$(dirname "$0")"
U="$PWD/hasil-jendela"; S="$HOME/uji-sdk"; G="https://dl.google.com/android/repository"; I="system-images/android-36/google_apis_playstore"
mkdir -p "$U" "$S/platforms" "$S/$I" "$HOME/uji-avd/polos.avd"
for a in arm64 x86_64; do clang -O2 -fobjc-arc -dynamiclib -target $a-apple-macos12.0 -framework AppKit -o "/tmp/j-$a" jendela.m || exit 1; done
lipo -create /tmp/j-arm64 /tmp/j-x86_64 -output /tmp/jendela.dylib; codesign -f -s - /tmp/jendela.dylib
curl -fsS "$G/sys-img/google_apis_playstore/sys-img2-3.xml" -o /tmp/s.xml
Z=$(xmllint --xpath "string(//remotePackage[@path='system-images;android-36;google_apis_playstore;x86_64']//url)" /tmp/s.xml); echo "$Z"
curl -fsSL -o /tmp/e.zip "$G/emulator-darwin_x64-16970787.zip"; ditto -xk /tmp/e.zip "$S"
curl -fsSL -o /tmp/p.zip "$G/platform-tools_r37.0.3-darwin.zip"; ditto -xk /tmp/p.zip "$S"
curl -fsSL -o /tmp/i.zip "$G/sys-img/google_apis_playstore/$Z"; ditto -xk /tmp/i.zip "$S/$I"
printf 'avd.ini.encoding=UTF-8\npath=%s\ntarget=android-36\n' "$HOME/uji-avd/polos.avd" > "$HOME/uji-avd/polos.ini"
sed -e 's/@CORE@/4/; s/@RAM@/4096/; s/arm64-v8a/x86_64/g; s/hw.cpu.arch=arm64/hw.cpu.arch=x86_64/' perangkat.ini > "$HOME/uji-avd/polos.avd/config.ini"
export ANDROID_HOME="$S" ANDROID_SDK_ROOT="$S" ANDROID_AVD_HOME="$HOME/uji-avd" ANDROIDPOLOS_UJI="$U" ANDROIDPOLOS_JENDELA=/tmp/jendela.dylib PATH="$S/platform-tools:$PATH"
nyala() { DYLD_INSERT_LIBRARIES=/tmp/jendela.dylib "$S/emulator/emulator" -avd polos -gpu host -no-metrics > "$U/log-$1.txt" 2>&1 & E=$!; }
perintah() { echo "$1" > "$U/perintah"; sleep 7; cat "$U/jawaban"; echo; screencapture -x "$U/$2.png"; }
nyala 1
sleep 60; screencapture -x "$U/1-awal.png"
perintah ok 2-ok; perintah kuning 3-kuning; perintah kembali 4-kembali; perintah hijau 5-hijau; perintah hijau 6-hijau-lagi; perintah hijau 7-hijau-tiga
if kill -0 $E 2>/dev/null; then echo "LULUS  emulator tetap hidup setelah semua tombol"; else echo "GAGAL  emulator mati"; fi
perintah merah 8-merah
for i in $(seq 30); do kill -0 $E 2>/dev/null || break; sleep 2; done
if kill -0 $E 2>/dev/null; then echo "GAGAL  merah: masih berjalan"; kill $E; else wait $E; echo "merah: berhenti dengan kode $?"; fi
find "$HOME/Library/Logs/DiagnosticReports" -name 'qemu*' -exec cp {} "$U/" ';'
