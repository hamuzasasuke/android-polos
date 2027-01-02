#!/bin/bash
# Kamera, rotasi, dan lokasi di Android 17, di Linux dengan KVM. Webcam ditiru dengan v4l2loopback.
set -uo pipefail
cd "$(dirname "$0")/.."; H="$PWD/hasil-uji"; mkdir -p "$H"; sudo chmod 666 /dev/kvm
(sudo apt-get update -qq; sudo apt-get install -y -qq v4l2loopback-dkms ffmpeg linux-modules-extra-$(uname -r)) > "$H/apt.txt" 2>&1
sudo modprobe v4l2loopback devices=1 video_nr=0 card_label=Uji exclusive_caps=1 && sudo chmod 666 /dev/video0 && (ffmpeg -loglevel error -re -f lavfi -i testsrc=size=640x480:rate=30 -pix_fmt yuyv422 -f v4l2 /dev/video0 &) ; sleep 3; ls -l /dev/video*
S="$HOME/sdk"; J=google_apis_playstore; I=system-images/android-37.2/$J; B=https://dl.google.com/android/repository; D="$S/avd/polos.avd"; mkdir -p "$S/platforms" "$S/$I" "$D"
curl -fsSL -o /tmp/e.zip $B/emulator-linux_x64-16970787.zip && unzip -qo /tmp/e.zip -d "$S"; curl -fsSL -o /tmp/p.zip $B/platform-tools_r37.0.3-linux.zip && unzip -qo /tmp/p.zip -d "$S"
curl -fsSL -o /tmp/i.zip $B/sys-img/$J/x86_64-37.2_r08.zip && unzip -qo /tmp/i.zip -d "$S/$I"
printf 'path=%s\ntarget=android-37.2\n' "$D" > "$S/avd/polos.ini"
sed -e 's/@CORE@/4/; s/@RAM@/6144/; s/arm64-v8a/x86_64/; s/=arm64/=x86_64/; s/32G/8G/; s/^hw.lcd.width=.*/hw.lcd.width=1980/; s/1920x1200/1980x1200/' perangkat.ini > "$D/config.ini"
export ANDROID_HOME="$S" ANDROID_SDK_ROOT="$S" ANDROID_AVD_HOME="$S/avd"; A="$S/platform-tools/adb"
"$S/emulator/emulator" -webcam-list
nyala() { "$S/emulator/emulator" -avd polos -no-window -gpu swiftshader_indirect -no-metrics -no-audio -no-snapshot -camera-back $1 -camera-front $2 > "$H/emulator-$1-$2.txt" 2>&1 & E=$!
  for i in $(seq 120); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done; sleep 35; }
mati() { "$A" shell sync; "$A" emu kill; for i in $(seq 40); do kill -0 $E 2>/dev/null || break; sleep 1; done; sleep 2; }
kamera() { # belakang depan
  nyala $1 $2; "$A" logcat -c; echo "== belakang=$1 depan=$2: $("$A" shell dumpsys media.camera | grep -m1 'Number of camera devices')"
  P=$("$A" shell cmd package resolve-activity --brief -a android.media.action.STILL_IMAGE_CAMERA | tail -1 | tr -d '\r'); echo "  aplikasi: $P"
  for p in CAMERA RECORD_AUDIO ACCESS_FINE_LOCATION; do "$A" shell pm grant ${P%%/*} android.permission.$p 2>/dev/null; done
  "$A" shell am start -a android.media.action.STILL_IMAGE_CAMERA > /dev/null; sleep 12; "$A" exec-out screencap -p > "$H/kamera-$1-$2-belakang.png"
  echo "  depan layar: $("$A" shell dumpsys window | grep mCurrentFocus | tail -1)"; echo "  crash: $("$A" logcat -d | grep -cE 'FATAL EXCEPTION')"; "$A" logcat -d | grep -A4 'FATAL EXCEPTION' | head -6
  "$A" shell am force-stop ${P%%/*}; "$A" shell am start -a android.media.action.STILL_IMAGE_CAMERA --ei android.intent.extras.CAMERA_FACING 1 --ez android.intent.extra.USE_FRONT_CAMERA true > /dev/null; sleep 10; "$A" exec-out screencap -p > "$H/kamera-$1-$2-depan.png"; "$A" shell dumpsys media.camera | grep -E "Camera ID: |client" | head -4; }
kamera emulated emulated
echo "== rotasi"; rot() { "$A" shell "dumpsys window displays | grep -m1 -oE 'mCurrentRotation=[A-Z_0-9]*|rotation=[0-9]'; settings get system accelerometer_rotation; settings get system user_rotation" | tr -d '\r' | tr '\n' ' '; echo; }
"$A" shell input keyevent 3; sleep 2; echo "awal $(rot)"; "$A" shell am start -a android.settings.SETTINGS >/dev/null; sleep 3
for i in 1 2 3 4; do "$A" emu rotate; sleep 4; echo "putar $i: $(rot)"; done
"$A" shell settings put system accelerometer_rotation 1; for i in 1 2 3 4; do "$A" emu rotate; sleep 4; echo "putar otomatis $i: $(rot)"; done
echo "== lokasi"; L() { "$A" shell "dumpsys location | grep -iE 'last location=|last mock|^ *(gps|network|fused|passive) provider' | head -12"; }
"$A" shell cmd location is-location-enabled; L; "$A" emu geo fix 106.8272 -6.1754 20 8; sleep 5; echo "setelah geo fix Jakarta"; L
"$A" shell "am start -a android.intent.action.VIEW -d geo:0,0 >/dev/null"; sleep 15; "$A" exec-out screencap -p > "$H/peta.png"; L; "$A" emu geo fix 139.7006 35.6595 30 8; sleep 15; echo "setelah Tokyo"; L
mati
kamera webcam0 webcam0; mati; kamera emulated webcam0; mati
grep -hiE "webcam|camera" "$H"/emulator-*.txt | sort | uniq -c | head -20; exit 0
