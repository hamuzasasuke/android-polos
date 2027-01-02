#!/bin/bash
# Kamera, rotasi, dan lokasi di Android 17, di Linux dengan KVM. Webcam ditiru dengan v4l2loopback.
set -uo pipefail
cd "$(dirname "$0")/.."; H="$PWD/hasil-uji"; mkdir -p "$H"; sudo chmod 666 /dev/kvm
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
kamera none emulated; echo "fitur: $("$A" shell pm list features | grep -i camera | tr -d "\r" | tr "\n" " ")"; "$A" shell input keyevent 3
SD=/usr/local/lib/android/sdk; BT=$(ls -d $SD/build-tools/3[4-9]* | sort -V | tail -1); PL=$(ls -d $SD/platforms/android-3[4-6] | sort -V | tail -1); W=/tmp/apk; mkdir -p $W/src/id/uji/lok $W/o
cat > $W/src/id/uji/lok/A.java <<'X'
package id.uji.lok;
import android.app.Activity; import android.location.*; import android.os.*; import android.util.Log;
public class A extends Activity {
  public void onCreate(Bundle b) { super.onCreate(b); LocationManager m = getSystemService(LocationManager.class);
    for (String p : new String[]{"gps", "fused", "network"}) try { m.requestLocationUpdates(p, 1000, 0f, l -> Log.i("LOKASI", p + " " + l.getLatitude() + "," + l.getLongitude() + " palsu=" + l.isMock() + " akurasi=" + l.getAccuracy()), Looper.getMainLooper()); } catch (Exception e) { Log.i("LOKASI", p + " " + e); } }
}
X
echo '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="id.uji.lok"><uses-sdk android:minSdkVersion="31" android:targetSdkVersion="34"/><uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/><uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/><application android:label="Lok"><activity android:name=".A" android:exported="true"/></application></manifest>' > $W/AndroidManifest.xml
javac -source 11 -target 11 -cp $PL/android.jar -d $W/o $W/src/id/uji/lok/A.java 2>&1 | grep -v warning; $BT/d8 --min-api 31 --lib $PL/android.jar --output $W $(find $W/o -name '*.class')
$BT/aapt2 link -o $W/u.apk -I $PL/android.jar --manifest $W/AndroidManifest.xml && (cd $W && zip -q u.apk classes.dex) && $BT/zipalign -f 4 $W/u.apk $W/z.apk && keytool -genkeypair -keystore $W/k -storepass ujiuji -alias a -dname CN=uji -keyalg RSA 2>/dev/null && $BT/apksigner sign --ks $W/k --ks-pass pass:ujiuji $W/z.apk
"$A" install -g $W/z.apk
lok() { "$A" logcat -d -s LOKASI | grep LOKASI | sed 's/.*LOKASI *: //' | sort | uniq -c | tail -8; "$A" logcat -c; }
"$A" logcat -c; "$A" shell am start -n id.uji.lok/.A >/dev/null; sleep 12; echo "== lokasi bawaan"; lok
"$A" emu geo fix 106.8272 -6.1754 20 8; sleep 12; echo "== setelah sekali geo fix Jakarta"; lok; sleep 30; echo "== 30 detik kemudian"; lok
"$A" shell am force-stop id.uji.lok; sleep 2; "$A" logcat -c; "$A" shell am start -n id.uji.lok/.A >/dev/null; sleep 10; echo "== aplikasi dibuka ulang"; lok
"$A" emu geo fix 139.7006 35.6595 30 8; sleep 8; echo "== pindah ke Tokyo"; lok
mati; exit 0
