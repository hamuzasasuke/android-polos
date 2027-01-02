#!/bin/bash
# Apakah Android 17 menerima sentuhan buatan Android Polos sebagai ketukan? Ikon benar-benar dibuka. Linux, KVM, Xvfb.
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
cat > /tmp/sentuh.c <<'X'
#define _GNU_SOURCE
#include <dlfcn.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
typedef struct { uint32_t layar; int32_t id, tekanan, arah, x, y, xg, yg, besar, kecil; _Bool lewati; int32_t isi; int32_t jenis; int32_t akhir; } E;
_Static_assert(sizeof(E) == 56, "E");
static void *(*ambil)(void); static void (*antre)(void *, E);
static void kirim(int jenis, int id, int x, int y, int besar) { E k = {0}; k.id = id; k.tekanan = jenis == 30 ? 0 : 1024; k.x = k.xg = x; k.y = k.yg = y; k.besar = k.kecil = besar; k.jenis = jenis; antre(ambil(), k); }
static void *kerja(void *z) {  // berkas perintah: x0 y0 x1 y1 langkah ukuran id
  ambil = (void *)dlsym(RTLD_DEFAULT, "_ZN16EmulatorQtWindow11getInstanceEv"); antre = (void *)dlsym(RTLD_DEFAULT, "_ZN16EmulatorQtWindow14queueSkinEventE9SkinEvent");
  FILE *l = fopen("/tmp/sentuh.txt", "a"); fprintf(l, "SENTUH siap %p %p\n", ambil, antre); fclose(l); if (!ambil || !antre) return NULL;
  for (;; usleep(100000)) { int a, b, c, d, n, u, id; FILE *f = fopen("/tmp/perintah", "r"); if (!f) continue; int m = fscanf(f, "%d %d %d %d %d %d %d", &a, &b, &c, &d, &n, &u, &id); fclose(f); if (m != 7) continue; unlink("/tmp/perintah");
    kirim(29, id, a, b, u); for (int i = 1; i <= n; i++) { usleep(10000); kirim(31, id, a + (c - a) * i / n, b + (d - b) * i / n, u); } if (!n) usleep(80000); kirim(30, id, c, d, u); }
}
__attribute__((constructor)) static void mulai(void) { char p[500] = {0}; if (readlink("/proc/self/exe", p, 499) > 0 && strstr(p, "qemu-system")) { pthread_t t; pthread_create(&t, NULL, kerja, NULL); } }
X
gcc -shared -fPIC -o /tmp/sentuh.so /tmp/sentuh.c -lpthread -ldl; sudo cp /tmp/sentuh.so /usr/local/lib/sentuh.so; echo /usr/local/lib/sentuh.so | sudo tee /etc/ld.so.preload
export ANDROID_EMULATOR_WAIT_TIME_BEFORE_KILL=150; "$A" start-server; sleep 2; ls ~/.android
"$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -no-audio -no-snapshot > "$H/emulator.txt" 2>&1 &
for i in $(seq 120); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done; sleep 45
for n in "Compatibility Warnings" "Nested Virtualization"; do w=$(xdotool search --name "$n" | tail -1); [ -n "$w" ] && { eval $(xdotool getwindowgeometry --shell $w); xdotool mousemove $((X+WIDTH-50)) $((Y+HEIGHT-24)) click 1; sleep 1; }; done
"$A" shell settings put system accelerometer_rotation 1
W=$(xdotool search --name "Android Emulator - " | tail -1); xdotool search --name "" 2>/dev/null | while read w; do n=$(xdotool getwindowname $w 2>/dev/null); [ -n "$n" ] && echo "jendela $w '$n' $(xdotool getwindowgeometry --shell $w | tr '\n' ' ')"; done | sort -u | head -20
tutup() { for w in $(xdotool search --name "Nested Virtualization") $(xdotool search --name "Compatibility Warnings"); do xdotool windowunmap $w; done; }; tutup

cari() { "$A" shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; "$A" shell cat /sdcard/u.xml | python3 -c '
import re,sys
t=sys.stdin.read(); m=re.findall(r"text=\"%s\"[^>]*?bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]\""%sys.argv[1],t)
if m: a,b,c,d=map(int,m[-1]); print((a+c)//2,(b+d)//2)' "$1"; }
siapkan() { "$A" shell input keyevent 3; sleep 2.5; U=$("$A" shell dumpsys window displays | grep -oE "cur=[0-9]+x[0-9]+" | head -1 | cut -d= -f2); eval $(xdotool getwindowgeometry --shell $W); set -- $(cari "$1"); PX=$(( ${1:-0} * WIDTH / ${U%x*} )); PY=$(( ${2:-0} * HEIGHT / ${U#*x} )); }
hasil() { sleep 4; F=$("$A" shell dumpsys window | grep mCurrentFocus | tail -1 | grep -oE "[a-z.]+/[A-Za-z.]+" | head -1); case "$F" in *nexuslauncher*|'') S2="TIDAK TERBUKA";; *) S2=TERBUKA;; esac; echo "== $1 di $PX,$PY: $S2 ($F) besar=$(grep -oE "TOUCH_MAJOR +[0-9a-f]+" "$H/ge.txt" | tail -1 | tr -s ' ')"; "$A" exec-out screencap -p > "$H/$(echo "$1" | tr ' ' '-').png"; }
ketuk() { timeout 4 "$A" shell getevent -l > "$H/ge.txt" & sleep 1; echo "$PX $PY $PX $PY 0 $1 $2" > /tmp/perintah; }
tikus() { timeout 4 "$A" shell getevent -l > "$H/ge.txt" & sleep 1; xdotool mousemove $((X + PX)) $((Y - 20 + PY)); sleep 0.2; xdotool mousedown 1; sleep 0.1; xdotool mouseup 1; }
gulir() { echo "$((WIDTH/2)) $((HEIGHT/3)) $((WIDTH/2 + 60)) $((HEIGHT/3)) 15 $1 101" > /tmp/perintah; sleep 2; }
cat /tmp/sentuh.txt
babak() { for app in Phone Gmail Photos; do siapkan $app; tikus; hasil "$1 tikus $app"; for u in 20 1280 400; do siapkan $app; ketuk $u 100; hasil "$1 sentuh-$u $app"; done; siapkan $app; gulir 20; tikus; hasil "$1 tikus-sesudah-gulir-20 $app"; siapkan $app; gulir 1280; tikus; hasil "$1 tikus-sesudah-gulir-1280 $app"; done; }
babak datar; "$A" emu rotate; sleep 8; babak tegak; "$A" emu kill; sleep 5; exit 0
