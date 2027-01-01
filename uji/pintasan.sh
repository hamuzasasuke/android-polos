#!/bin/bash
# Mencatat reaksi Android 17 (tablet, sama seperti di aplikasi) terhadap tombol keyboard fisik, di Linux dengan KVM.
set -uo pipefail
cd "$(dirname "$0")/.."; H="$PWD/hasil-uji"; mkdir -p "$H"
sudo chmod 666 /dev/kvm; S="$HOME/sdk"; I=system-images/android-37.2/google_apis; B=https://dl.google.com/android/repository
mkdir -p "$S/platforms" "$S/$I" "$S/avd/polos.avd"
curl -fsSL -o /tmp/e.zip $B/emulator-linux_x64-16970787.zip && unzip -qo /tmp/e.zip -d "$S"
curl -fsSL -o /tmp/p.zip $B/platform-tools_r37.0.3-linux.zip && unzip -qo /tmp/p.zip -d "$S"
curl -fsSL -o /tmp/i.zip $B/sys-img/google_apis/x86_64-37.2_r08.zip && unzip -qo /tmp/i.zip -d "$S/$I"
printf 'path=%s\ntarget=android-37.2\n' "$S/avd/polos.avd" > "$S/avd/polos.ini"
sed -e 's/@CORE@/4/; s/@RAM@/6144/; s/arm64-v8a/x86_64/; s/=arm64/=x86_64/; s/google_apis_playstore/google_apis/; s/PlayStore.enabled=true/PlayStore.enabled=false/; s/^hw.lcd.width=.*/hw.lcd.width=1980/; s/1920x1200/1980x1200/; s/32G/8G/; s/android-36/android-37.2/g' perangkat.ini > "$S/avd/polos.avd/config.ini"
export ANDROID_HOME="$S" ANDROID_SDK_ROOT="$S" ANDROID_AVD_HOME="$S/avd"; A="$S/platform-tools/adb"
"$S/emulator/emulator" -avd polos -no-window -gpu swiftshader_indirect -no-metrics -no-snapshot -no-audio > "$H/emulator.txt" 2>&1 &
for i in $(seq 120); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done
echo "menyala: $("$A" shell getprop ro.build.version.release)"; sleep 40; "$A" root; sleep 5; "$A" wait-for-device
"$A" shell getevent -pl > "$H/perangkat.txt" 2>&1; "$A" shell getevent -il > "$H/perangkat-lengkap.txt" 2>&1
K=$("$A" shell getevent -pl 2>/dev/null | tr -d '\r' | awk '/add device/{d=$4} /name:.*qwerty2/{print d; exit}'); echo "keyboard: $K"
fokus() { "$A" shell "dumpsys window | grep mCurrentFocus | tail -1; dumpsys window | grep -oE 'Window\{[0-9a-f]+ u0 (NotificationShade|Taskbar|[A-Za-z]*Overlay[A-Za-z]*|KeyboardShortcut[A-Za-z]*)\}' | sort -u | tr '\n' ' '" | tr -d '\r' | sed 's/Window{[0-9a-f]* u0 //g' | tr '\n' ' '; }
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
"$A" shell "find / -name 'qwerty2.k*' 2>/dev/null | while read f; do echo \"== \$f\"; cat \$f; done" > "$H/tata-letak.txt"
"$A" shell "dumpsys input" > "$H/dumpsys-input.txt"
lewat() { "$A" shell "$2" 2>&1 | tail -1; sleep 3; N=$((N + 1)); echo "$1 => $(fokus)"; "$A" exec-out screencap -p > "$H/$(printf %02d $N)-$1.png"; ulang; }
I="input keycombination"
"$A" shell "am start -a android.settings.SETTINGS" >/dev/null; sleep 3; "$A" shell "am start -a android.intent.action.MAIN -c android.intent.category.APP_FILES -f 0x10000000" >/dev/null; sleep 4; echo "dua aplikasi => $(fokus)"
K1() { "$A" shell "sendevent $K 1 $1 $2; sendevent $K 0 0 0"; }
K1 56 1; K1 15 1; K1 15 0; sleep 0.1; K1 56 0; sleep 3; echo "alt-tab => $(fokus)"
K1 42 1; K1 56 1; K1 15 1; K1 15 0; sleep 0.1; K1 56 0; K1 42 0; sleep 3; echo "alt-shift-tab => $(fokus)"
K1 1 1; K1 1 0; sleep 3; echo "esc => $(fokus)"
"$A" shell "am start -a android.settings.SETTINGS" >/dev/null; sleep 3
for a in "kiri 21" "kanan 22" "atas 19"; do set -- $a; "$A" shell "input keycombination 117 113 $2"; sleep 4; echo "bagi $1 => $(fokus)"; "$A" exec-out screencap -p > "$H/bagi-$1.png"; "$A" shell "input keyevent 3"; sleep 2; "$A" shell "am start -a android.settings.SETTINGS" >/dev/null; sleep 3; done
SENSOR() { "$A" shell "{ if dumpsys sensor_privacy | tr -d ' \\n' | grep -qE 'sensor=$1,?toggles=.?\\{?toggle_type=1state_type=1'; then cmd sensor_privacy disable 0 $2; else cmd sensor_privacy enable 0 $2; fi; }"; "$A" shell "dumpsys sensor_privacy" | tr -d ' \r\n' | grep -oE "sensor=$1[^}]*state_type=[12]"; }
echo "kamera:"; SENSOR 2 camera; SENSOR 2 camera; SENSOR 2 camera; echo "mikrofon:"; SENSOR 1 microphone; SENSOR 1 microphone
"$A" shell "{ p=\$(dumpsys activity activities | grep -m1 topResumedActivity | sed 's/.* u[0-9]* //; s/\/.*//'); case \"\$p\" in *launcher*|'') ;; *) am force-stop \$p; input keyevent 3;; esac; }"; sleep 3; echo "alt-f4 => $(fokus) $("$A" shell pidof com.android.settings)"
"$A" emu kill; exit 0
