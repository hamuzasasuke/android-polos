#!/bin/bash
# Gestur tiga jari di Android 17: usapan dari tepi bawah yang mengikuti jari. Di Linux dengan KVM.
set -uo pipefail
cd "$(dirname "$0")/.."; H="$PWD/hasil-uji"; mkdir -p "$H"; sudo chmod 666 /dev/kvm
S="$HOME/sdk"; J=google_apis_playstore; I=system-images/android-37.2/$J; B=https://dl.google.com/android/repository; D="$S/avd/polos.avd"; mkdir -p "$S/platforms" "$S/$I" "$D"
curl -fsSL -o /tmp/e.zip $B/emulator-linux_x64-16970787.zip && unzip -qo /tmp/e.zip -d "$S"; curl -fsSL -o /tmp/p.zip $B/platform-tools_r37.0.3-linux.zip && unzip -qo /tmp/p.zip -d "$S"
curl -fsSL -o /tmp/i.zip $B/sys-img/$J/x86_64-37.2_r08.zip && unzip -qo /tmp/i.zip -d "$S/$I"
printf 'path=%s\ntarget=android-37.2\n' "$D" > "$S/avd/polos.ini"
sed -e 's/@CORE@/4/; s/@RAM@/6144/; s/arm64-v8a/x86_64/; s/=arm64/=x86_64/; s/32G/8G/; s/^hw.lcd.width=.*/hw.lcd.width=1980/; s/1920x1200/1980x1200/' perangkat.ini > "$D/config.ini"
export ANDROID_HOME="$S" ANDROID_SDK_ROOT="$S" ANDROID_AVD_HOME="$S/avd"; A="$S/platform-tools/adb"
"$S/emulator/emulator" -avd polos -no-window -gpu swiftshader_indirect -no-metrics -no-audio -no-snapshot > "$H/emulator.txt" 2>&1 &
for i in $(seq 120); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done; sleep 45
echo "navigasi: $("$A" shell settings get secure navigation_mode)"; "$A" shell cmd overlay list | grep -i navbar; "$A" shell wm size; "$A" shell wm density; "$A" shell dumpsys window | grep -iE "navigationBar|mSystemGestures|taskbar" | head -8
fokus() { sleep ${2:-3}; echo "  $1: $("$A" shell dumpsys window | grep mCurrentFocus | tail -1 | tr -d '\r')  atas=$("$A" shell dumpsys activity activities | grep -m1 topResumedActivity | tr -d '\r' | sed 's/.*u0 //')"; "$A" exec-out screencap -p > "$H/$M-$1.png"; }
garis() { # x0 y0 x1 y1 langkah tahan_ms : satu jari, lalu tahan, lalu lepas
  local c="input motionevent DOWN $1 $2;"; for i in $(seq $5); do c+="input motionevent MOVE $(($1 + ($3 - $1) * i / $5)) $(($2 + ($4 - $2) * i / $5));"; done
  [ $6 -gt 0 ] && c+="sleep $6;"; "$A" shell "$c input motionevent UP $3 $4"; }
aplikasi() { "$A" shell am start -a android.settings.SETTINGS >/dev/null; sleep 4; "$A" shell am start -a android.intent.action.MAIN -c android.intent.category.APP_BROWSER >/dev/null; sleep 4; "$A" shell am start -a android.intent.action.MAIN -c android.intent.category.APP_CALENDAR >/dev/null; sleep 5; }
coba() {
  echo "== mode $M: $("$A" shell settings get secure navigation_mode)"; aplikasi; fokus awal
  garis 990 1199 990 700 8 1; fokus atas-tahan; "$A" shell input keyevent 3; sleep 3
  aplikasi; garis 990 1199 990 950 6 1; fokus atas-pendek-tahan; "$A" shell input keyevent 3; sleep 3
  aplikasi; "$A" shell input swipe 990 1199 990 600 120; fokus atas-cepat
  aplikasi; "$A" shell input swipe 700 1195 1300 1195 200; fokus kanan
  "$A" shell input swipe 1300 1195 700 1195 200; fokus kiri
  aplikasi; garis 700 1199 1400 1199 8 0; fokus kanan-pelan
  "$A" shell input keyevent 3; fokus home; garis 990 1199 990 700 8 1; fokus dari-home; "$A" shell input keyevent 3; sleep 2; }
M=tuntas; aplikasi; fokus awal; garis 990 1198 990 660 6 0.3; fokus atas; "$A" shell input keyevent 3; sleep 3; aplikasi; "$A" shell input swipe 990 1198 1782 1198 220; fokus kanan; "$A" shell input swipe 990 1198 198 1198 220; fokus kiri
aplikasi; garis 990 1198 990 1150 4 0; garis 990 1150 990 1198 1 0; fokus batal
M=tegak; "$A" shell settings put system accelerometer_rotation 0; "$A" shell settings put system user_rotation 1; sleep 6; aplikasi; fokus awal; garis 600 1978 600 1089 6 0.3; fokus atas; "$A" shell input keyevent 3; sleep 3; aplikasi; "$A" shell input swipe 600 1978 1080 1978 220; fokus kanan; "$A" shell input swipe 600 1978 120 1978 220; fokus kiri
"$A" emu kill; sleep 5; exit 0
