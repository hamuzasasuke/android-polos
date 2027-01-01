#!/bin/bash
# bash uji/tiruan.sh : menguji tombol baris judul pada jendela tiruan, tanpa emulator.
set -uo pipefail
cd "$(dirname "$0")/.."; sw_vers; H="$PWD/hasil-uji"; mkdir -p "$H"; export UJI_HASIL="$H"
clang -fobjc-arc -framework AppKit -o /tmp/qemu-system-tiruan uji/tiruan.m
clang -dynamiclib -fobjc-arc -framework AppKit -o /tmp/jendela.dylib jendela.m masukan.m
clang -dynamiclib -fobjc-arc -framework AppKit -framework Carbon -o /tmp/tombol.dylib uji/tombol.m
for f in /tmp/jendela.dylib /tmp/tombol.dylib /tmp/qemu-system-tiruan; do codesign -f -s - $f 2>/dev/null; done
DYLD_INSERT_LIBRARIES=/tmp/jendela.dylib:/tmp/tombol.dylib /tmp/qemu-system-tiruan 2> "$H/tiruan.txt" & E=$!; sleep 6
for p in klik-Kembali mouse-Beranda asli-Besarkansuara zoom asli-Lainnya; do echo "$p" > "$H/perintah"; sleep 6; done
screencapture -x "$H/tiruan.png"; kill $E; grep -vE "gaya=" "$H/tiruan.txt"
N=$(grep -c "ISI mouseDown" "$H/tiruan.txt"); [ "$N" = 4 ] && echo "LULUS  4 dari 4 klik sampai" || { echo "GAGAL  hanya $N dari 4 klik sampai"; exit 1; }
