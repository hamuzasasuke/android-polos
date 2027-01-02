#!/bin/bash
# Klik di Android 17 sesudah disimpan dalam posisi tegak lalu dilanjutkan, tanpa dan dengan pembetulan ukuran layar. Linux, KVM, Xvfb.
set -uo pipefail
cd "$(dirname "$0")/.."; H="$PWD/hasil-uji"; mkdir -p "$H"; sudo chmod 666 /dev/kvm
S="$HOME/sdk"; J=google_apis_playstore; I=system-images/android-37.2/$J; B=https://dl.google.com/android/repository; D="$S/avd/polos.avd"; mkdir -p "$S/platforms" "$S/$I" "$D"
curl -fsSL -o /tmp/e.zip $B/emulator-linux_x64-16970787.zip && unzip -qo /tmp/e.zip -d "$S"; curl -fsSL -o /tmp/p.zip $B/platform-tools_r37.0.3-linux.zip && unzip -qo /tmp/p.zip -d "$S"
curl -fsSL -o /tmp/i.zip $B/sys-img/$J/x86_64-37.2_r08.zip && unzip -qo /tmp/i.zip -d "$S/$I"
printf 'path=%s\ntarget=android-37.2\n' "$D" > "$S/avd/polos.ini"
sed -e 's/@CORE@/4/; s/@RAM@/6144/; s/arm64-v8a/x86_64/; s/=arm64/=x86_64/; s/32G/8G/; s/^hw.lcd.width=.*/hw.lcd.width=1980/; s/1920x1200/1980x1200/' perangkat.ini > "$D/config.ini"
export ANDROID_HOME="$S" ANDROID_SDK_ROOT="$S" ANDROID_AVD_HOME="$S/avd"; A="$S/platform-tools/adb"
sudo apt-get -qq update >/dev/null; sudo apt-get -qq install -y xvfb openbox xdotool imagemagick libxcb-cursor0 libxkbcommon-x11-0 libxcb-xinerama0 libpulse0 >/dev/null 2>&1
export DISPLAY=:7; Xvfb :7 -screen 0 2300x2200x24 >/dev/null 2>&1 & sleep 2; export DISPLAY=:7; openbox >/dev/null 2>&1 & sleep 1
cat > /tmp/benar.c <<'X'
#define _GNU_SOURCE
#include <dlfcn.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <stdarg.h>
static void lapor(const char *f, ...) { FILE *k = fopen("/tmp/benar.txt", "a"); if (!k) return; va_list a; va_start(a, f); vfprintf(k, f, a); va_end(a); fclose(k); }
static void *kerja(void *x) {
  sleep(3); char *(*ambil)(void) = (void *)dlsym(RTLD_DEFAULT, "_ZN7android12MultiDisplay11getInstanceEv"); void *(*agen)(void) = (void *)dlsym(RTLD_DEFAULT, "getConsoleAgents"); char lama[400] = "";
  lapor("BENAR ambil=%p agen=%p\n", ambil, agen);
  for (;; usleep(300000)) {
    char b[400]; int o = 0; char *m = ambil ? ambil() : NULL;
    if (m) { char *n = *(char **)(m + 0x90); o += sprintf(b + o, "peta=%ld", *(long *)(m + 0xa0)); if (n && n != m + 0x98) o += sprintf(b + o, " id=%u asli=%ux%u kini=%ux%u putar=%u", *(uint32_t *)(n + 0x1c), *(uint32_t *)(n + 0x30), *(uint32_t *)(n + 0x34), *(uint32_t *)(n + 0x28), *(uint32_t *)(n + 0x2c), *(uint32_t *)(n + 0x44)); } else o += sprintf(b + o, "peta tidak ada");
    void **a = agen ? agen() : NULL;
    if (a && a[4] && a[11]) { int w = 0, h = 0; uint32_t W = 0, H = 0; int ok = ((_Bool (*)(uint32_t, int *, int *, uint32_t *, uint32_t *, uint32_t *, uint32_t *, _Bool *))((void **)a[11])[2])(0, NULL, NULL, &W, &H, NULL, NULL, NULL);
      ((void (*)(int *, int *, int *, int *, uint8_t **))((void **)a[4])[0])(&w, &h, NULL, NULL, NULL); o += sprintf(b + o, " | agen=%d %ux%u | bingkai=%dx%d", ok, W, H, w, h); }
    if (strcmp(b, lama)) { strcpy(lama, b); lapor("BENAR %s\n", b); }
  }
}
__attribute__((constructor)) static void mulai(void) { char p[500] = {0}; if (readlink("/proc/self/exe", p, 499) > 0 && strstr(p, "qemu-system")) { lapor("BENAR mulai %s\n", p); pthread_t t; pthread_create(&t, NULL, kerja, NULL); } }
X
gcc -shared -fPIC -o /tmp/benar.so /tmp/benar.c -lpthread -ldl; sudo cp /tmp/benar.so /usr/local/lib/benar.so; echo /usr/local/lib/benar.so | sudo tee /etc/ld.so.preload
export ANDROID_EMULATOR_WAIT_TIME_BEFORE_KILL=150; "$A" start-server; sleep 2; ls ~/.android
"$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -no-audio > "$H/emulator.txt" 2>&1 &
for i in $(seq 120); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done; sleep 45
for n in "Compatibility Warnings" "Nested Virtualization"; do w=$(xdotool search --name "$n" | tail -1); [ -n "$w" ] && { eval $(xdotool getwindowgeometry --shell $w); xdotool mousemove $((X+WIDTH-50)) $((Y+HEIGHT-24)) click 1; sleep 1; }; done
"$A" shell settings put system accelerometer_rotation 1
W=$(xdotool search --name "Android Emulator - " | tail -1); xdotool search --name "" 2>/dev/null | while read w; do n=$(xdotool getwindowname $w 2>/dev/null); [ -n "$n" ] && echo "jendela $w '$n' $(xdotool getwindowgeometry --shell $w | tr '\n' ' ')"; done | sort -u | head -20
klik() { # nama-aplikasi
  "$A" shell input keyevent 3; sleep 2; "$A" shell cmd statusbar collapse; L=$("$A" shell wm size | tail -1 | tr -d '\r'); R=$("$A" shell dumpsys window displays | grep -oE "mCurrentRotation=ROTATION_[0-9]+" | head -1); U=$("$A" shell dumpsys window displays | grep -oE "cur=[0-9]+x[0-9]+" | head -1 | cut -d= -f2)
  UW=${U%x*}; UH=${U#*x}; case $1 in Phone|Gmail|Photos) true;; *) false;; esac || { "$A" shell input keyevent 284; sleep 4; }
  "$A" shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; "$A" shell cat /sdcard/u.xml > "$H/u-$2.xml"
  P=$(python3 - "$1" "$H/u-$2.xml" <<'X'
import re,sys
t=open(sys.argv[2],encoding='utf8',errors='ignore').read(); m=re.findall(r'text="%s"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"'%sys.argv[1],t)
if m: a,b,c,d=map(int,m[-1]); print((a+c)//2,(b+d)//2)
X
); set -- "$1" "$2" $P; eval $(xdotool getwindowgeometry --shell $W)
  import -window root "$H/x-$2.png"; [ -z "${3:-}" ] && { echo "== $2 $R $U: ikon $1 tidak ditemukan"; return; }
  PX=$((X + $3 * WIDTH / UW)); PY=$((Y + $4 * HEIGHT / UH)); timeout 6 "$A" shell getevent -l > "$H/ge.txt" & sleep 2
  xdotool mousemove $PX $PY; sleep 0.5; xdotool mousedown 1; sleep 0.1; xdotool mouseup 1; sleep 5
  echo "== $2 $R $U jendela=${WIDTH}x${HEIGHT}+$X+$Y ikon=$3,$4 klik=$PX,$PY mentah=$(grep -oE "(POSITION_[XY]|TRACKING_ID) +[0-9a-f]+" "$H/ge.txt" | head -5 | tr '\n' ' ') -> $("$A" shell dumpsys window | grep mCurrentFocus | tail -1 | tr -d '\r')"; "$A" exec-out screencap -p > "$H/a-$2.png"; }
tutup() { for w in $(xdotool search --name "Nested Virtualization") $(xdotool search --name "Compatibility Warnings"); do xdotool windowunmap $w; done; }; tutup
for n in 1 2 3; do "$A" emu rotate; sleep 6; klik Phone awal-$n; done; "$A" shell input keyevent 3; sleep 2; cat /tmp/benar.txt; : > /tmp/benar.txt; echo "== ditutup biasa"; "$A" shell sync; "$A" emu kill; for i in $(seq 160); do pgrep qemu-system >/dev/null || break; sleep 1; done; echo "  setelah $i detik"; pkill -9 qemu-system; sleep 3; grep -iE "saving|saved" "$H/emulator.txt" | tail -2
grep -rhE "rotat|orient" "$D"/*.ini | sort -u
lanjut() { "$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -no-audio -no-snapshot-save > "$H/emulator-$1.txt" 2>&1 & sleep 45; W=$(xdotool search --name "Android Emulator - " | tail -1); tutup
  for p in Phone Gmail Photos; do klik $p $1-tegak-$p; done; "$A" emu rotate; sleep 8; klik Phone $1-datar; "$A" emu rotate; sleep 8; klik Phone $1-tegak-lagi; cat /tmp/benar.txt; : > /tmp/benar.txt; grep -E "loaded snapshot|Failed to load" "$H/emulator-$1.txt"; "$A" emu kill; sleep 12; pkill -9 qemu-system; sleep 3; }
lanjut tanpa; exit 0
