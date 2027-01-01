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
lewat meta "input keyevent 117"; lewat allapps "input keyevent 284"; lewat beranda "input keyevent 3"; lewat recents "input keyevent 187"; lewat kembali "input keyevent 4"
lewat meta-n "$I 117 42"; lewat meta-slash "$I 117 76"; lewat meta-l "$I 117 40"; "$A" shell dumpsys power | grep -m1 mWakefulness=; ulang
lewat notifikasi "cmd statusbar expand-notifications"; lewat tidur "input keyevent 223"; ulang
lewat meta-ctrl-kiri "$I 117 113 21"; lewat meta-ctrl-atas "$I 117 113 19"; lewat meta-1 "$I 117 8"; lewat meta-2 "$I 117 9"; lewat meta-shift-s "$I 117 59 47"; lewat sysrq "input keyevent 120"
lewat bahasa "input keyevent 204"; lewat alt-tab "$I 57 61"; lewat meta-tab "$I 117 61"
echo "--- kecepatan"
T=$(date +%s%N); "$A" shell "input keyevent 0"; echo "adb baru: $(( ($(date +%s%N) - T) / 1000000 )) ms"
( sleep 1; for i in 1 2 3 4 5; do echo "S=\$(date +%s%N); input keyevent 0; E=\$(date +%s%N); echo sesi: \$(( (E-S)/1000000 )) ms"; sleep 1; done; echo exit ) | "$A" shell
echo "--- kirim tombol lewat qwerty2"
"$A" shell "am start -a android.intent.action.SENDTO -d sms:123 > /dev/null"; sleep 5
for k in 42 29 56 100 125 127 97 54 58 15 1 57; do "$A" shell "sendevent $K 1 $k 1; sendevent $K 0 0 0; sendevent $K 1 $k 0; sendevent $K 0 0 0"; done
"$A" shell dumpsys input | grep -iE "^ *[0-9]+: .*KeyEvent|RecentQueue|keyCode=" | tail -40 > "$H/antrean.txt"; cut -c1-220 "$H/antrean.txt"
"$A" emu kill; exit 0
