#!/bin/bash
# Android 16 berisi data dinaikkan ke Android 17 di perangkat yang sama, seperti yang dilakukan aplikasi.
set -uo pipefail
cd "$(dirname "$0")/.."; H="$PWD/hasil-uji"; mkdir -p "$H"; sudo chmod 666 /dev/kvm
S="$HOME/sdk"; J=google_apis_playstore; B=https://dl.google.com/android/repository; D="$S/avd/polos.avd"; mkdir -p "$S/platforms" "$D"
curl -fsSL -o /tmp/e.zip $B/emulator-linux_x64-16970787.zip && unzip -qo /tmp/e.zip -d "$S"; curl -fsSL -o /tmp/p.zip $B/platform-tools_r37.0.3-linux.zip && unzip -qo /tmp/p.zip -d "$S"
for v in 36:x86_64-36_r07.zip 37.2:x86_64-37.2_r08.zip; do mkdir -p "$S/system-images/android-${v%%:*}/$J"; curl -fsSL -o /tmp/i.zip $B/sys-img/$J/${v#*:} && unzip -qo /tmp/i.zip -d "$S/system-images/android-${v%%:*}/$J"; done; rm /tmp/*.zip
export ANDROID_HOME="$S" ANDROID_SDK_ROOT="$S" ANDROID_AVD_HOME="$S/avd"; A="$S/platform-tools/adb"
pakai() { printf 'path=%s\ntarget=android-%s\n' "$D" "$1" > "$S/avd/polos.ini"; sed -i -E "s#^image.sysdir.1=.*#image.sysdir.1=system-images/android-$1/$J/x86_64/#; s#^target=.*#target=android-$1#" "$D/config.ini"; }
nyala() { # catatan, argumen tambahan
  "$S/emulator/emulator" -avd polos -no-window -gpu swiftshader_indirect -no-metrics -no-audio -feature QtRawKeyboardInput ${2:-} > "$H/emulator-$1.txt" 2>&1 & E=$!
  T=$(date +%s); for i in $(seq 160); do [ "$("$A" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done
  echo "$1: Android $("$A" shell getprop ro.build.version.release 2>/dev/null) menyala=$("$A" shell getprop sys.boot_completed 2>/dev/null) dalam $(( $(date +%s) - T )) detik"; sleep 30
}
mati() { "$A" shell sync; "$A" emu kill; for i in $(seq 40); do kill -0 $E 2>/dev/null || break; sleep 1; done; sleep 3; }
lihat() { echo "  berkas: $("$A" shell cat /sdcard/Download/tanda.txt) | setelan: $("$A" shell settings get system screen_off_timeout) | aplikasi: $("$A" shell pm list packages id.uji.polos) | data aplikasi: $("$A" shell run-as id.uji.polos cat files/skor 2>&1) | pasang pertama: $("$A" shell dumpsys package id.uji.polos | grep -m1 firstInstallTime)"; }
sed -e 's/@CORE@/4/; s/@RAM@/6144/; s/arm64-v8a/x86_64/; s/=arm64/=x86_64/; s/32G/8G/' perangkat.ini > "$D/config.ini"
# APK uji kecil yang debuggable, supaya data privat aplikasi bisa diperiksa
BT=$(ls -d "${ANDROID_SDK:-/usr/local/lib/android/sdk}"/build-tools/* | sort -V | tail -1); PL=$(ls -d /usr/local/lib/android/sdk/platforms/android-3* | sort -V | tail -1); mkdir -p /tmp/apk
echo '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="id.uji.polos"><uses-sdk android:minSdkVersion="30" android:targetSdkVersion="35"/><application android:label="Uji" android:debuggable="true" android:hasCode="false"/></manifest>' > /tmp/apk/AndroidManifest.xml
"$BT/aapt2" link -o /tmp/apk/u.apk -I "$PL/android.jar" --manifest /tmp/apk/AndroidManifest.xml && keytool -genkeypair -keystore /tmp/apk/k -storepass ujiuji -alias a -dname CN=uji -keyalg RSA 2>/dev/null && "$BT/apksigner" sign --ks /tmp/apk/k --ks-pass pass:ujiuji /tmp/apk/u.apk
pakai 36; nyala a16; "$A" install /tmp/apk/u.apk; "$A" shell "run-as id.uji.polos sh -c 'mkdir -p files; echo 12345 > files/skor'; echo simpanan > /sdcard/Download/tanda.txt; settings put system screen_off_timeout 1234000"; lihat; mati
cp -a "$D" /tmp/cadangan; ls "$D"
pakai 37.2; nyala a17 -no-snapshot-load; lihat; "$A" exec-out screencap -p > "$H/a17.png"; echo "  paket Play: $("$A" shell pm list packages com.android.vending)"; mati
nyala a17-lagi; lihat; mati
rm -rf "$D"; cp -a /tmp/cadangan "$D"; pakai 36; nyala a16-kembali -no-snapshot-load; lihat; mati
grep -hE "FATAL|ERROR" "$H"/emulator-*.txt | head; exit 0
