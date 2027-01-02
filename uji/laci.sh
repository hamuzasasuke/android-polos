#!/bin/bash
# Laci aplikasi di layar tegak saat jari masih menempel, dibanding sesudah diangkat. Android 17, Linux dengan KVM.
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

"$A" shell settings put system accelerometer_rotation 0; "$A" shell settings put system user_rotation 1; sleep 6; "$A" shell input keyevent 3; sleep 3
foto() { "$A" exec-out screencap -p > "$H/$1.png"; echo "== $1: $("$A" shell dumpsys window | grep mCurrentFocus | tail -1 | tr -d '\r')"; }
foto depan
"$A" shell 'input motionevent DOWN 1000 1500; for y in 1450 1400 1300 1200 1100 1000 900 800 700 600 500 400 300 200 100 60; do input motionevent MOVE 1000 $y; done'; sleep 2; foto laci-jari-menempel
"$A" shell input motionevent UP 1000 60; sleep 3; foto laci-jari-diangkat
"$A" shell input tap 150 600; sleep 5; foto sesudah-ketuk
"$A" shell input keyevent 3; sleep 3; "$A" shell input swipe 1000 1500 1000 700 900; sleep 3; foto laci-usap-pelan; "$A" shell input tap 150 600; sleep 5; foto sesudah-ketuk-2
"$A" emu kill; sleep 5; exit 0
