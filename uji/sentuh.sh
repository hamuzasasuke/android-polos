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
export ANDROID_EMULATOR_WAIT_TIME_BEFORE_KILL=150; "$A" start-server; sleep 2; ls ~/.android
"$S/emulator/emulator" -avd polos -gpu swiftshader_indirect -no-metrics -no-audio -no-snapshot -grpc 8554 > "$H/emulator.txt" 2>&1 &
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
babak() { for app in Phone Gmail Photos; do siapkan $app; tikus; hasil "$1 tikus $app"; for u in 20 1280 400; do siapkan $app; ketuk $u; hasil "$1 sentuh-$u $app"; done; siapkan $app; gulir 20; tikus; hasil "$1 tikus-sesudah-gulir-20 $app"; siapkan $app; gulir 1280; tikus; hasil "$1 tikus-sesudah-gulir-1280 $app"; done; }
babak datar; "$A" emu rotate; sleep 8; babak tegak; "$A" shell dumpsys input | grep -iE "TouchMajor|TouchSize|Size Scale|blocker|palm" | sort | uniq -c | head -20; "$A" emu kill; sleep 5; exit 0
