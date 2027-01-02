#!/bin/bash
# Uji di macOS asli: pasang versi lama dari DMG, pasang Android, perbarui diri dari rilis GitHub, buka versi baru.
set -uo pipefail
cd "$(dirname "$0")"; U="$PWD/hasil-uji"; mkdir -p "$U"; KINI=$(sed -n 1p versi.txt); G=0
TUNGGU="DIPERBARUI KE|Update gagal|belum selesai"; if [ -n "${RINGAN:-}" ]; then TUNGGU="$TUNGGU|CEK "; fi
lulus(){ if eval "$2"; then echo "LULUS  $1"; else echo "GAGAL  $1"; G=1; fi; }
if [ -n "${RINGAN:-}" ]; then
  cp keluar/*.dmg /tmp/lama.dmg   # repo privat: pasang versi ini langsung, tanpa uji unduhan update
else
  bash rakit.sh 0.0 0 >/dev/null; mv keluar/Android-Polos-0.0-*.dmg /tmp/lama.dmg
fi
cp "${MANIFES:?}" "$U/versi.json"
hdiutil attach -quiet -nobrowse -mountpoint /tmp/dmg /tmp/lama.dmg; ls -la /tmp/dmg; ditto "/tmp/dmg/Android Polos.app" "/Applications/Android Polos.app"; hdiutil detach -quiet /tmp/dmg
P="/Applications/Android Polos.app"; ver(){ plutil -extract CFBundleShortVersionString raw "$P/Contents/Info.plist"; }
buka(){ open -a "$P" --env ANDROIDPOLOS_UJI="$U" --env ANDROIDPOLOS_MANIFES="file://$U/versi.json" --env ANDROIDPOLOS_ARG="${ARG:-}"; }
if [ -n "${PALSU:-}" ]; then  # mesin Intel: emulator arm64 diganti skrip diam, sisanya tetap asli
  E="$HOME/AndroidPolos/sdk/emulator"; mkdir -p "$E"; printf '#!/bin/bash\nexec sleep 3000\n' > "$E/emulator"; chmod +x "$E/emulator"; touch "$HOME/AndroidPolos/.emulator-darwin_aarch64-16970787.zip.ok"
fi
buka; sleep 15; screencapture -x "$U/1-memasang.png"
for i in $(seq 180); do grep -qE "$TUNGGU" "$U/catatan.txt" 2>/dev/null && break; sleep 5; done; sleep 8
screencapture -x "$U/2-diperbarui.png"; cat "$U/catatan.txt"
lulus "Android terpasang lengkap" '[ -f "$HOME/AndroidPolos/.terpasang-1" ]'
lulus "Get Update mengganti 0.0 menjadi $KINI" '[ "$(ver)" = "$KINI" ]'
grep -E '^(hw.lcd|skin.name)' "$HOME/AndroidPolos/avd/polos.avd/config.ini"
lulus "resolusi mengikuti layar Mac" 'grep -q "^LAYAR" "$U/catatan.txt" && ! grep -q "^hw.lcd.width=1920$" "$HOME/AndroidPolos/avd/polos.avd/config.ini"'
lulus "tanda tangan aplikasi baru sah" 'codesign --verify --deep --strict "$P"'
echo '--- log Android'; head -60 "$HOME/AndroidPolos/log.txt"
pkill -f AndroidPolos/sdk/emulator; sleep 3; pkill -x AndroidPolos; sleep 3; : > "$U/catatan.txt"
buka; sleep 20; cat "$U/catatan.txt"; screencapture -x "$U/3-versi-baru.png"
lulus "versi baru terbuka" 'grep -q "MULAI $KINI" "$U/catatan.txt"'
lulus "versi baru tahu sudah terbaru" 'grep -q "CEK $KINI" "$U/catatan.txt" && ! grep -q "TANYA.*tersedia" "$U/catatan.txt"'
lulus "Android dijalankan" 'grep -q "ANDROID DIJALANKAN" "$U/catatan.txt"'
osascript -l JavaScript -e 'ObjC.import("Foundation"); $.NSDistributedNotificationCenter.defaultCenter.postNotificationNameObjectUserInfoDeliverImmediately("id.pribadi.androidpolos.lokasi", $(), $(), true); delay(1)'
sleep 14; screencapture -x "$U/4-lokasi.png"
lulus "lokasi bisa dikunci dari tombol" 'grep -q "LOKASI DIKUNCI" "$U/catatan.txt"'
lulus "kamera diatur saat pemasangan" 'grep -q "^hw.camera.front=emulated" "$HOME/AndroidPolos/avd/polos.avd/config.ini" && [ -f "$HOME/AndroidPolos/.kamera" ]'
N0=$(grep -c "ANDROID DIJALANKAN" "$U/catatan.txt")
osascript -l JavaScript -e 'ObjC.import("Foundation"); $.NSDistributedNotificationCenter.defaultCenter.postNotificationNameObjectUserInfoDeliverImmediately("id.pribadi.androidpolos.menu", "Nyalakan Ulang Android", $(), true); delay(1)'
for i in $(seq 30); do [ "$(grep -c "ANDROID DIJALANKAN" "$U/catatan.txt")" -gt "$N0" ] && break; sleep 3; done; tail -5 "$U/catatan.txt"
lulus "Nyalakan Ulang Android dari menu" 'grep -q "NYALAKAN ULANG" "$U/catatan.txt" && [ "$(grep -c "ANDROID DIJALANKAN" "$U/catatan.txt")" -gt "$N0" ] && [ -f "$HOME/AndroidPolos/log.txt" ]'
if [ -n "${PALSU:-}" ]; then  # Android 16 lama: naik ke generasi baru, tidak menyala (tiruan), lalu kembali otomatis
  pkill -f AndroidPolos/sdk/emulator; sleep 2; pkill -x AndroidPolos; sleep 2; R="$HOME/AndroidPolos"; C="$R/avd/polos.avd"
  mkdir -p "$R/sdk/system-images/android-36/google_apis_playstore/arm64-v8a"; echo lama > "$R/sdk/system-images/android-36/google_apis_playstore/arm64-v8a/system.img"
  sed -i '' -e 's/android-37.2/android-36/g' "$C/config.ini" "$R/avd/polos.ini"; echo simpanan > "$C/data-uji"; : > "$U/catatan.txt"
  buka; for i in $(seq 40); do grep -q DIPULIHKAN "$U/catatan.txt" && break; sleep 4; done; sleep 6; cat "$U/catatan.txt"
  lulus "menawarkan generasi baru dan membuat cadangan" 'grep -q "TANYA Android 17 tersedia" "$U/catatan.txt" && grep -q "CADANGAN DIBUAT" "$U/catatan.txt"'
  lulus "gagal menyala lalu kembali dengan data utuh" 'grep -q "DIPULIHKAN KE android-36" "$U/catatan.txt" && grep -q "android-36" "$C/config.ini" && [ "$(cat "$C/data-uji")" = simpanan ]'
  lulus "Android lama dijalankan lagi" '[ "$(tail -3 "$U/catatan.txt" | grep -c "ANDROID DIJALANKAN")" -ge 1 ]'
fi
[ -n "${PALSU:-}" ] || "$HOME/AndroidPolos/sdk/emulator/emulator" -accel-check; sysctl kern.hv_support machdep.cpu.brand_string hw.memsize
ADB="$HOME/AndroidPolos/sdk/platform-tools/adb"
if [ -n "${BOOT:-}" ]; then
  for i in $(seq "$BOOT"); do [ "$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 20; done
  "$ADB" devices; echo "boot: $("$ADB" shell getprop sys.boot_completed) android $("$ADB" shell getprop ro.build.version.release)"
  "$ADB" shell pm list packages 2>/dev/null | grep -E 'vending|gms$'; screencapture -x "$U/4-android.png"; "$ADB" exec-out screencap -p > "$U/5-layar.png"
  echo '--- log Android'; tail -40 "$HOME/AndroidPolos/log.txt"
fi
exit $G
# 0.13
