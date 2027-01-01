#!/bin/bash
# Mencatat reaksi Android 16 (tablet, sama seperti di aplikasi) terhadap tombol keyboard fisik, di Linux dengan KVM.
set -uo pipefail
cd "$(dirname "$0")/.."; H="$PWD/hasil-uji"; mkdir -p "$H"
sudo chmod 666 /dev/kvm; S="$HOME/sdk"; I=system-images/android-36/google_apis; B=https://dl.google.com/android/repository
mkdir -p "$S/platforms" "$S/$I" "$S/avd/polos.avd"
curl -fsSL -o /tmp/e.zip $B/emulator-linux_x64-16970787.zip && unzip -qo /tmp/e.zip -d "$S"
curl -fsSL -o /tmp/p.zip $B/platform-tools_r37.0.3-linux.zip && unzip -qo /tmp/p.zip -d "$S"
curl -fsSL -o /tmp/i.zip $B/sys-img/google_apis/x86_64-36_r07.zip && unzip -qo /tmp/i.zip -d "$S/$I"
printf 'path=%s\ntarget=android-36\n' "$S/avd/polos.avd" > "$S/avd/polos.ini"
sed -e 's/@CORE@/4/; s/@RAM@/6144/; s/arm64-v8a/x86_64/; s/=arm64/=x86_64/; s/google_apis_playstore/google_apis/; s/PlayStore.enabled=true/PlayStore.enabled=false/; s/^hw.lcd.width=.*/hw.lcd.width=1980/; s/1920x1200/1980x1200/; s/32G/8G/' perangkat.ini > "$S/avd/polos.avd/config.ini"
export ANDROID_HOME="$S" ANDROID_SDK_ROOT="$S" ANDROID_AVD_HOME="$S/avd"; A="$S/platform-tools/adb"
"$S/emulator/emulator" -avd polos -no-window -gpu swiftshader_indirect -no-metrics -no-snapshot -no-audio > "$H/emulator.txt" 2>&1 &
for i in $(seq 120); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done
echo "menyala: $("$A" shell getprop ro.build.version.release)"; sleep 40; "$A" root; sleep 5; "$A" wait-for-device
"$A" shell getevent -pl > "$H/perangkat.txt" 2>&1; "$A" shell getevent -il > "$H/perangkat-lengkap.txt" 2>&1
K=$("$A" shell getevent -pl 2>/dev/null | tr -d '\r' | awk '/add device/{d=$4} /KEY_LEFTMETA/{print d; exit}'); echo "keyboard: $K"
fokus() { "$A" shell "dumpsys window | grep -m1 mCurrentFocus; dumpsys window | grep -oE 'Window\{[0-9a-f]+ u0 (NotificationShade|Taskbar|[A-Za-z]*Overlay[A-Za-z]*|KeyboardShortcut[A-Za-z]*)\}' | sort -u | tr '\n' ' '" | tr -d '\r' | sed 's/Window{[0-9a-f]* u0 //g' | tr '\n' ' '; }
N=0
kirim() { # nama, lalu kode tombol linux yang ditekan berurutan dan dilepas terbalik
  local n=$1 c=""; shift
  for k in "$@"; do c="$c sendevent $K 1 $k 1; sendevent $K 0 0 0;"; done
  for ((j=$#; j>0; j--)); do c="$c sendevent $K 1 ${!j} 0; sendevent $K 0 0 0;"; done
  "$A" shell "$c"; sleep 3; N=$((N + 1)); echo "$n => $(fokus)"; "$A" exec-out screencap -p > "$H/$(printf %02d $N)-$n.png"
}
ulang() { "$A" shell "input keyevent 224; wm dismiss-keyguard; cmd statusbar collapse; am start -a android.settings.SETTINGS" > /dev/null 2>&1; sleep 3; }
"$A" shell "settings put secure show_first_crash_dialog 0; settings put secure user_setup_complete 1"
ulang; echo "mulai => $(fokus)"
M=125 C=29 L=56
kirim esc 1; ulang; kirim back 158; ulang; kirim meta $M; ulang; kirim allapps 0x244 ; ulang; kirim homekey 102; ulang; kirim meta-enter $M 28; ulang
kirim meta-backspace $M 14; ulang; kirim meta-tab $M 15; ulang; kirim alt-tab $L 15; ulang; kirim recents 580; ulang; kirim search 217; ulang
kirim meta-slash $M 53; ulang; kirim meta-b $M 48; ulang; kirim meta-c $M 46; ulang; kirim meta-e $M 18; ulang; kirim meta-k $M 37; ulang; kirim meta-m $M 50; ulang
kirim meta-p $M 25; ulang; kirim meta-s $M 31; ulang; kirim meta-n $M 49; ulang; kirim meta-i $M 23; ulang; kirim meta-a $M 30; ulang; kirim meta-1 $M 2; ulang; kirim meta-2 $M 3; ulang
kirim meta-ctrl-kiri $M $C 105; kirim meta-ctrl-atas $M $C 103; ulang; kirim meta-ctrl-kanan $M $C 106; ulang; kirim sysrq 99; ulang; kirim ctrl-spasi $C 57; kirim meta-l $M 38; echo "layar: $("$A" shell dumpsys power | grep -m1 mWakefulness=)"; ulang
echo "--- kamera dan mikrofon"; "$A" shell "cmd sensor_privacy help; cmd sensor_privacy enable 0 camera; echo hasil=\$?; dumpsys sensor_privacy | head -40"
echo "--- paket"; "$A" shell "pm list packages" | tr -d '\r' | grep -iE "documentsui|calendar|contacts|messag|maps|chrome|gm$|music|search|launcher" | tr '\n' ' '
echo; "$A" shell "dumpsys activity activities | grep -m1 topResumedActivity"
"$A" emu kill; exit 0
