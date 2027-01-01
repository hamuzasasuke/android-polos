#!/bin/bash
# Mencatat reaksi Android 17 (tablet, sama seperti di aplikasi) terhadap tombol keyboard fisik, di Linux dengan KVM.
set -uo pipefail
cd "$(dirname "$0")/.."; H="$PWD/hasil-uji"; mkdir -p "$H"
sudo chmod 666 /dev/kvm; S="$HOME/sdk"; V=${1:-37.2}; Z=${2:-x86_64-37.2_r08.zip}; I=system-images/android-$V/google_apis; B=https://dl.google.com/android/repository
mkdir -p "$S/platforms" "$S/$I" "$S/avd/polos.avd"
curl -fsSL -o /tmp/e.zip $B/emulator-linux_x64-16970787.zip && unzip -qo /tmp/e.zip -d "$S"
curl -fsSL -o /tmp/p.zip $B/platform-tools_r37.0.3-linux.zip && unzip -qo /tmp/p.zip -d "$S"
curl -fsSL -o /tmp/i.zip $B/sys-img/google_apis/$Z && unzip -qo /tmp/i.zip -d "$S/$I"
printf 'path=%s\ntarget=android-%s\n' "$S/avd/polos.avd" "$V" > "$S/avd/polos.ini"
sed -e 's/@CORE@/4/; s/@RAM@/6144/; s/arm64-v8a/x86_64/; s/=arm64/=x86_64/; s/google_apis_playstore/google_apis/; s/PlayStore.enabled=true/PlayStore.enabled=false/; s/^hw.lcd.width=.*/hw.lcd.width=1980/; s/1920x1200/1980x1200/; s/32G/8G/; s/android-37.2/android-'$V'/g' perangkat.ini > "$S/avd/polos.avd/config.ini"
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
cat > /tmp/at.sh <<'X'
K=$1; k() { sendevent $K 1 $1 $2; sendevent $K 0 0 0; }
f() { dumpsys window | grep mCurrentFocus | tail -1 | sed 's/.* u0 //; s/}.*//; s/\/.*//'; }
dua() { input keyevent 3; sleep 1; am start -a android.settings.SETTINGS >/dev/null; sleep 2; am start -a android.intent.action.MAIN -c android.intent.category.APP_FILES -f 0x10000000 >/dev/null; sleep 3; }
for j in 0.02 0.1 0.2 0.35 0.6 1; do dua; A=$(f); k 56 1; k 15 1; k 15 0; sleep $j; k 56 0; sleep 2; echo "alt-tab jeda $j: $A => $(f)"; input keyevent 4; done
for j in 0.35 0.6; do dua; k 42 1; k 56 1; k 15 1; k 15 0; sleep $j; k 56 0; k 42 0; sleep 2; echo "alt-shift-tab jeda $j => $(f)"; input keyevent 4; done
for j in 0.05 0.15 0.3; do dua; k 580 1; k 580 0; sleep $j; k 580 1; k 580 0; sleep 2; echo "recents dua kali jeda $j => $(f)"; done
dua; k 580 1; k 580 0; sleep 2; echo "recents => $(f)"; k 1 1; k 1 0; sleep 2; echo "esc dari recents => $(f)"
am start -a android.settings.SETTINGS >/dev/null; sleep 2; k 1 1; k 1 0; sleep 2; echo "esc => $(f)"
am start -a android.settings.SETTINGS >/dev/null; sleep 2; k 102 1; k 102 0; sleep 2; echo "home => $(f)"
input keyevent 117; sleep 2; echo "cmd => $(f)"; input keyevent 117; sleep 2; echo "cmd lagi => $(f)"
input keycombination 117 42; sleep 2; echo "notifikasi => $(f)"; input keycombination 117 42; sleep 2; echo "notifikasi lagi => $(f)"
input keycombination 117 76; sleep 2; echo "bantuan => $(f)"; k 1 1; k 1 0; sleep 2; echo "esc dari bantuan => $(f)"
am start -a android.settings.SETTINGS >/dev/null; sleep 2; input keycombination 117 113 21; sleep 3; echo "bagi kiri => $(f)"
am start -f 0x10000000 -a android.intent.action.MAIN -c android.intent.category.APP_FILES >/dev/null; sleep 3; echo "file => $(f)"
am start -a android.search.action.GLOBAL_SEARCH; sleep 3; echo "cari => $(f)"
input keyevent 223; sleep 2; input keyevent 224; sleep 1; echo "bangun => $(dumpsys power | grep -m1 mWakefulness=)"
X
"$A" push /tmp/at.sh /data/local/tmp/at.sh >/dev/null; "$A" shell "sh /data/local/tmp/at.sh $K"; "$A" exec-out screencap -p > "$H/akhir.png"
"$A" emu kill; exit 0
