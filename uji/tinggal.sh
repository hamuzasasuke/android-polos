#!/bin/bash
# Jari yang tertinggal menempel: apakah klik mati, ikut tersimpan saat ditutup, dan bagaimana memulihkannya. Linux, KVM, Xvfb.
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
export ANDROID_EMULATOR_WAIT_TIME_BEFORE_KILL=150; export ANDROID_EMULATOR_WAIT_TIME_BEFORE_KILL=150; "$A" start-server; sleep 2; ls ~/.android
"$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -no-audio -grpc 8554 > "$H/emulator.txt" 2>&1 &
for i in $(seq 120); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done; sleep 45
for n in "Compatibility Warnings" "Nested Virtualization"; do w=$(xdotool search --name "$n" | tail -1); [ -n "$w" ] && { eval $(xdotool getwindowgeometry --shell $w); xdotool mousemove $((X+WIDTH-50)) $((Y+HEIGHT-24)) click 1; sleep 1; }; done
"$A" shell settings put system accelerometer_rotation 1
W=$(xdotool search --name "Android Emulator - " | tail -1); xdotool search --name "" 2>/dev/null | while read w; do n=$(xdotool getwindowname $w 2>/dev/null); [ -n "$n" ] && echo "jendela $w '$n' $(xdotool getwindowgeometry --shell $w | tr '\n' ' ')"; done | sort -u | head -20
tutup() { for w in $(xdotool search --name "Nested Virtualization") $(xdotool search --name "Compatibility Warnings"); do xdotool windowunmap $w; done; }; tutup

cari() { "$A" shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; "$A" shell cat /sdcard/u.xml | python3 -c '
import re,sys
t=sys.stdin.read(); m=re.findall(r"text=\"%s\"[^>]*?bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]\""%sys.argv[1],t)
if m: a,b,c,d=map(int,m[-1]); print((a+c)//2,(b+d)//2)' "$1"; }
D0=$("$A" shell getevent -pl | tr -d '\r' | awk '/add device/{d=$NF} /virtio_input_multi_touch_1"/{print d}'); echo "== alat sentuh: $D0 $("$A" shell ls -l $D0)"
siapkan() { "$A" shell input keyevent 3; sleep 2.5; U=$("$A" shell dumpsys window displays | grep -oE "cur=[0-9]+x[0-9]+" | head -1 | cut -d= -f2); R=$("$A" shell dumpsys window displays | grep -oE "mCurrentRotation=ROTATION_[0-9]+" | head -1 | cut -d_ -f2); eval $(xdotool getwindowgeometry --shell $W); set -- $(cari "$1"); IX=${1:-0}; IY=${2:-0}; UW=${U%x*}; UH=${U#*x}; PX=$(( IX * WIDTH / UW )); PY=$(( IY * HEIGHT / UH )); }
mentah() { # x y layar -> RX RY
  case $R in 0) RX=$(($1 * 32767 / UW)); RY=$(($2 * 32767 / UH));; 270) RX=$(($2 * 32767 / UH)); RY=$((32767 - $1 * 32767 / UW));; 90) RX=$((32767 - $2 * 32767 / UH)); RY=$(($1 * 32767 / UW));; 180) RX=$((32767 - $1 * 32767 / UW)); RY=$((32767 - $2 * 32767 / UH));; esac; }
pip3 install -q --break-system-packages grpcio grpcio-tools 2>&1 | tail -1; mkdir -p /tmp/g; cp "$S/emulator/lib/"*.proto /tmp/g/; python3 -m grpc_tools.protoc -I/tmp/g --python_out=/tmp/g --grpc_python_out=/tmp/g /tmp/g/emulator_controller.proto
cat > /tmp/g/kirim.py <<'X'
import sys,time,glob,re; sys.path.insert(0,'/tmp/g')
import grpc, emulator_controller_pb2 as p, emulator_controller_pb2_grpc as g
md=[]
for f in glob.glob('/run/user/*/avd/running/pid_*.ini'):
    m=re.search(r'grpc.token=(\S+)',open(f).read()); md=[('authorization','Bearer '+m.group(1))] if m else md
c=g.EmulatorControllerStub(grpc.insecure_channel('localhost:8554'))
x0,y0,x1,y1,n,besar,lama=map(int,sys.argv[1:8]); ident=int(sys.argv[8]) if len(sys.argv)>8 else 0
def k(x,y,t): c.sendTouch(p.TouchEvent(touches=[p.Touch(x=x,y=y,identifier=ident,pressure=t,touch_major=besar,touch_minor=besar)]),metadata=md)
k(x0,y0,1024)
for i in range(1,n+1): time.sleep(.01); k(x0+(x1-x0)*i//n,y0+(y1-y0)*i//n,1024)
time.sleep(lama/1000); k(x1,y1,0)
X
ke() { mentah $1 $2; echo "$((RX * 1980 / 32767)) $((RY * 1200 / 32767))"; }
ketuk() { timeout 5 "$A" shell getevent -l $D0 > "$H/ge.txt" & sleep 1; python3 /tmp/g/kirim.py $(ke $IX $IY) $(ke $IX $IY) 0 $1 80 2>&1 | grep -E "details|Error" | head -2; }
gulir() { python3 /tmp/g/kirim.py $(ke $((UW/2)) $((UH/3))) $(ke $((UW/2 + 80)) $((UH/3))) 15 $1 10 2>&1 | grep -E "details|Error" | head -2; sleep 2; }
tikus() { timeout 5 "$A" shell getevent -l $D0 > "$H/ge.txt" & sleep 1; xdotool mousemove $((X + PX)) $((Y - 20 + PY)); sleep 0.2; xdotool mousedown 1; sleep 0.1; xdotool mouseup 1; }
hasil() { sleep 4; F=$("$A" shell dumpsys window | grep mCurrentFocus | tail -1 | grep -oE "[a-z.]+/[A-Za-z.]+" | head -1); case "$F" in *nexuslauncher*|'') S2="TIDAK TERBUKA";; *) S2=TERBUKA;; esac; echo "== $1 di $IX,$IY: $S2 ($F) $(grep -oE "(TOUCH_MAJOR|POSITION_[XY]) +[0-9a-f]+" "$H/ge.txt" | tr -s ' ' | tr '\n' ' ')"; "$A" exec-out screencap -p > "$H/$(echo "$1" | tr ' ' '-').png"; }
cat > /tmp/g/jari.py <<'X'
import sys,time; sys.argv=[sys.argv[0]]+sys.argv[1:]; mode=sys.argv[1]
src=open('/tmp/g/kirim.py').read().split('x0,y0')[0]; exec(src)
T=lambda i,x,y,t: p.Touch(x=x,y=y,identifier=i,pressure=t,touch_major=20,touch_minor=20,expiration=p.Touch.NEVER_EXPIRE)
k=lambda *t: c.sendTouch(p.TouchEvent(touches=list(t)),metadata=md)
if mode=='tinggal':   # dua jari turun, hanya jari pertama yang diangkat
    k(T(0,900,300,1024),T(1,1000,300,1024)); time.sleep(.1); k(T(0,920,300,1024),T(1,1020,300,1024)); time.sleep(.1); k(T(0,920,300,0))
if mode=='bersih':    # sepuluh jari turun, bergeser, lalu semuanya diangkat
    n=range(10); k(*[T(i,500+i*90,500,1024) for i in n]); time.sleep(.05); k(*[T(i,500+i*90,560,1024) for i in n]); time.sleep(.05); k(*[T(i,500+i*90,560,0) for i in n])
X
sisa() { echo "   slot menempel: $("$A" shell dumpsys input | tr -d '\r' | grep -E "TouchStates|pointerIds|downTime|Pointer Count|touchingPointers|TouchedWindows|pointers=" | head -6 | tr -s ' ' | tr '\n' ';' | cut -c1-240)"; }
coba3() { for app in Phone Gmail Photos; do siapkan $app; tikus; hasil "$1 $app"; done; sisa; }
mulai2() { "$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -no-audio -grpc 8554 > "$H/emulator-$1.txt" 2>&1 & for i in $(seq 90); do sleep 1; grep -qE "loaded snapshot|Failed to load" "$H/emulator-$1.txt" && break; done; sleep 15; grep -E "loaded snapshot|Failed to load" "$H/emulator-$1.txt"; W=$(xdotool search --name "Android Emulator - " | tail -1); tutup; timeout 60 "$A" wait-for-device; }
henti() { "$A" shell sync; "$A" emu kill; for i in $(seq 170); do pgrep qemu-system >/dev/null || break; sleep 1; done; pkill -9 qemu-system; sleep 2; }
rekam() { timeout 6 "$A" shell getevent -l $D0 > "$H/r.txt" & sleep 1; "$@" 2>&1 | tail -3; sleep 5; echo "   peristiwa: $(grep -oE "(MT_SLOT|TRACKING_ID) +[0-9a-f]+" "$H/r.txt" | sed -E 's/TRACKING_ID/ID/; s/MT_SLOT/SLOT/; s/ +0*([0-9a-f])/=\1/' | tr '\n' ' ' | cut -c1-400)"; }
satu3() { siapkan Phone; tikus; hasil "$1"; sisa; }
laci() { # buka daftar aplikasi dengan usapan dua jari yang satu jarinya tidak terangkat
  siapkan Phone; python3 /tmp/g/laci.py $(ke $((UW/2)) $((UH*55/100))) $(ke $((UW/2)) $((UH/5))) $1; sleep 3; }
cat > /tmp/g/laci.py <<'X'
import sys,time
a=list(map(int,sys.argv[1:6])); src=open('/tmp/g/jari.py').read().split("if mode=='tinggal'")[0].replace('mode=sys.argv[1]','mode=0'); exec(src)
x0,y0,x1,y1,lepas=a; d=40
pos=lambda i: (x0+(x1-x0)*i//20,y0+(y1-y0)*i//20)
for i in range(21): x,y=pos(i); k(T(1,x,y,1024),T(0,x+d,y+d,1024)) if i<3 else k(T(1,x,y,1024)); (k(T(0,x+d,y+d,0)) if i==3 else None); time.sleep(.012)
if lepas: k(T(1,x1,y1,0))
X
buka() { # klik ikon di daftar yang sedang terbuka
  set -- "$1" $(cari "$2"); IX=${2:-0}; IY=${3:-0}; PX=$(( IX * WIDTH / UW )); PY=$(( IY * HEIGHT / UH )); import -window root "$H/x-$1.png"; tikus; hasil "$1"; }
for o in datar tegak; do laci 1; buka $o-laci-normal Settings; laci 0; buka $o-laci-jari-tertinggal Settings; sisa; for a in Phone Gmail; do siapkan $a; tikus; hasil "$o-layar-depan-$a"; done
  [ $o = datar ] && { timeout 60 "$A" shell sync; "$A" reboot; sleep 20; for i in $(seq 80); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done; sleep 40; siapkan Phone; tikus; hasil datar-sesudah-mulai-ulang; sisa; "$A" emu rotate; sleep 8; }; done
henti; mulai2 a; for a in Phone Gmail; do siapkan $a; tikus; hasil "tegak-dibuka-lagi-$a"; done; sisa; "$A" emu rotate; sleep 8; siapkan Phone; tikus; hasil lalu-diputar-datar
"$A" shell sync; "$A" reboot; sleep 20; for i in $(seq 80); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done; sleep 40; siapkan Phone; tikus; hasil akhirnya-mulai-ulang; sisa; "$A" emu kill; sleep 5; exit 0
