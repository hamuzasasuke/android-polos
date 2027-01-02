// Keyboard dan trackpad ala Samsung Book Cover Keyboard, dimuat bersama jendela.m ke proses emulator.
// Keyboard: kode tombol dikirim sebagai keyboard fisik; pintasan Cmd dijalankan lewat satu sesi adb yang selalu terbuka.
// Trackpad: gerakan jari yang sebenarnya diteruskan sebagai sentuhan, termasuk gestur tiga jari yang diikuti Android.
#import "masukan.h"
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach-o/nlist.h>

// ---------- jalur ke emulator
// Susunan SkinEvent pada emulator 37.3.10. Fungsinya dicari lewat nama; bila tidak ada, perilaku bawaan emulator dipakai.
typedef struct {
  union {
    struct { uint32_t kode, mod; } tombol;
    struct { uint32_t layar; int32_t id, tekanan, arah, x, y, xg, yg, besar, kecil; bool lewati; } sentuh;
    uint64_t isi[6];
  } u;
  int32_t jenis;
} SkinEvent;
_Static_assert(sizeof(SkinEvent) == 56, "ukuran SkinEvent");
enum { TOMBOL_TURUN = 0, TOMBOL_NAIK = 1, SENTUH_MULAI = 29, SENTUH_SELESAI = 30, SENTUH_GERAK = 31 };

static void *(*ambilJendela)(void);
static void (*antrekan)(void *, SkinEvent);

void *simbol(const char *nama) {
  const struct mach_header_64 *h = (const void *)_dyld_get_image_header(0);
  intptr_t geser = _dyld_get_image_vmaddr_slide(0);
  const struct symtab_command *st = NULL; const struct segment_command_64 *le = NULL;
  const uint8_t *p = (const uint8_t *)(h + 1);
  for (uint32_t i = 0; i < h->ncmds; i++) {
    const struct load_command *c = (const void *)p;
    if (c->cmd == LC_SYMTAB) st = (const void *)c;
    if (c->cmd == LC_SEGMENT_64 && !strcmp(((const struct segment_command_64 *)c)->segname, SEG_LINKEDIT)) le = (const void *)c;
    p += c->cmdsize;
  }
  if (!st || !le) return NULL;
  const uint8_t *dasar = (const uint8_t *)(le->vmaddr + geser - le->fileoff);
  const struct nlist_64 *n = (const void *)(dasar + st->symoff); const char *s = (const char *)(dasar + st->stroff);
  for (uint32_t i = 0; i < st->nsyms; i++)
    if (!(n[i].n_type & N_STAB) && (n[i].n_type & N_TYPE) == N_SECT && !strcmp(s + n[i].n_un.n_strx, nama)) return (void *)(n[i].n_value + geser);
  return NULL;
}
static BOOL siap(void) { return antrekan && ambilJendela && ambilJendela(); }

BOOL kirimKode(int kode, BOOL turun) {
  if (!siap()) return NO;
  SkinEvent k = {0};
  k.u.tombol.kode = kode; k.jenis = turun ? TOMBOL_TURUN : TOMBOL_NAIK;
  antrekan(ambilJendela(), k);
  return YES;
}
BOOL ketuk(int kode) { return kirimKode(kode, YES) && kirimKode(kode, NO); }

// Emulator 37.3.10 bisa salah memulihkan ukuran layar: lebar dan tinggi tertukar setelah Android dilanjutkan dalam posisi tegak,
// sehingga semua sentuhan mendarat di tempat lain. Fungsi sentuhnya menanyakan ukuran layar 0 lewat tabel agen;
// jawabannya dipastikan selalu sama dengan ukuran di config.ini.
typedef bool (*AmbilUkuran)(uint32_t, int *, int *, uint32_t *, uint32_t *, uint32_t *, uint32_t *, bool *);
static AmbilUkuran ukuranAsli; static void **agen; static uint32_t lebarLayar, tinggiLayar; static void *tabel[64];
static NSString *namaUkuran(bool ada, uint32_t l, uint32_t t) { return ada ? [NSString stringWithFormat:@"%ux%u", l, t] : @"tidak ada"; }
static bool ukuranBenar(uint32_t id, int *x, int *y, uint32_t *l, uint32_t *t, uint32_t *dpi, uint32_t *tanda, bool *aktif) {
  bool r = ukuranAsli(id, x, y, l, t, dpi, tanda, aktif);
  if (id || !l || !t || x || y || dpi || tanda || aktif) return r;                 // hanya pertanyaan dari fungsi sentuh
  static uint32_t lamaL = 1, lamaT = 1; uint32_t a = r ? *l : 0, b = r ? *t : 0;
  if (a != lamaL || b != lamaT) { lamaL = a; lamaT = b; NSString *s = [NSString stringWithFormat:@"ukuran sentuh: emulator %@, dipakai %ux%u", namaUkuran(r, a, b), lebarLayar, tinggiLayar]; dispatch_async(dispatch_get_main_queue(), ^{ catat(s); }); }
  *l = lebarLayar; *t = tinggiLayar; return true;
}
static uint32_t angkaIni(NSString *isi, NSString *kunci) {
  for (NSString *b in [isi componentsSeparatedByString:@"\n"]) {
    NSRange r = [b rangeOfString:@"="]; if (r.location == NSNotFound) continue;
    if ([[[b substringToIndex:r.location] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet] isEqual:kunci]) return (uint32_t)[b substringFromIndex:r.location + 1].intValue;
  }
  return 0;
}
// Ukuran bingkai yang dilaporkan layar emulator, hanya untuk catatan.
static NSString *ukuranBingkai(void) { int l = 0, t = 0; if (agen && agen[4]) ((void (*)(int *, int *, int *, int *, uint8_t **))((void **)agen[4])[0])(&l, &t, NULL, NULL, NULL); return [NSString stringWithFormat:@"%dx%d", l, t]; }
void pasangUkuran(void) {
  if (ukuranAsli) return;
  NSDictionary *e = NSProcessInfo.processInfo.environment;
  void **(*ambil)(void) = dlsym(RTLD_DEFAULT, "getConsoleAgents"); agen = ambil ? ambil() : NULL;
  NSString *isi = [NSString stringWithContentsOfFile:[e[@"ANDROID_AVD_HOME"] ?: @"" stringByAppendingPathComponent:@"polos.avd/config.ini"] encoding:NSUTF8StringEncoding error:nil];
  lebarLayar = angkaIni(isi, @"hw.lcd.width"); tinggiLayar = angkaIni(isi, @"hw.lcd.height");
  if (!agen || !agen[11] || !lebarLayar || !tinggiLayar) { catat([NSString stringWithFormat:@"ukuran sentuh: tidak bisa dipasang (agen=%d, %ux%u)", agen != NULL, lebarLayar, tinggiLayar]); return; }
  memcpy(tabel, agen[11], sizeof tabel); ukuranAsli = (AmbilUkuran)tabel[2];
  uint32_t l = 0, t = 0; bool ada = ukuranAsli(0, NULL, NULL, &l, &t, NULL, NULL, NULL);
  catat([NSString stringWithFormat:@"ukuran sentuh: config %ux%u, emulator %@, bingkai %@", lebarLayar, tinggiLayar, namaUkuran(ada, l, t), ukuranBingkai()]);
  if (e[@"ANDROIDPOLOS_TANPA_UKURAN"]) return;
  tabel[2] = (void *)ukuranBenar; agen[11] = tabel;
}
static void sentuhBanyak(int jenis, int id, NSPoint p, BOOL masihAda) {
  if (!siap()) return;
  SkinEvent k = {0};
  k.u.sentuh.id = id; k.u.sentuh.tekanan = jenis == SENTUH_SELESAI ? 0 : 1024;
  k.u.sentuh.x = k.u.sentuh.xg = (int)lround(p.x); k.u.sentuh.y = k.u.sentuh.yg = (int)lround(p.y);
  k.u.sentuh.besar = k.u.sentuh.kecil = 20; k.u.sentuh.lewati = masihAda; k.jenis = jenis;
  antrekan(ambilJendela(), k);
}
static void sentuh(int jenis, int id, NSPoint p) { sentuhBanyak(jenis, id, p, NO); }

// ---------- sesi adb
static NSTask *sesi; static NSFileHandle *keSesi; static dispatch_queue_t antrean;
void perintah(NSString *p) {
  dispatch_async(antrean, ^{
    for (int coba = 0; coba < 2; coba++) {
      if (!sesi.running) {
        NSString *adb = [NSProcessInfo.processInfo.environment[@"ANDROID_HOME"] stringByAppendingPathComponent:@"platform-tools/adb"];
        if (!adb) return;
        NSPipe *masuk = [NSPipe pipe]; NSMutableDictionary *e = NSProcessInfo.processInfo.environment.mutableCopy;
        [e removeObjectForKey:@"DYLD_INSERT_LIBRARIES"];
        sesi = [NSTask new]; sesi.executableURL = [NSURL fileURLWithPath:adb]; sesi.arguments = @[ @"-s", Serial, @"shell" ]; sesi.environment = e;
        sesi.standardInput = masuk; sesi.standardOutput = NSFileHandle.fileHandleWithNullDevice; sesi.standardError = NSFileHandle.fileHandleWithNullDevice;
        NSError *g = nil;
        if (![sesi launchAndReturnError:&g]) { catat([@"adb gagal: " stringByAppendingString:g.localizedDescription]); sesi = nil; return; }
        keSesi = masuk.fileHandleForWriting; fcntl(keSesi.fileDescriptor, F_SETNOSIGPIPE, 1);
      }
      NSError *g = nil;
      if ([keSesi writeData:[[p stringByAppendingString:@" </dev/null >/dev/null 2>&1\n"] dataUsingEncoding:NSUTF8StringEncoding] error:&g]) return;
      [sesi terminate]; sesi = nil;
    }
  });
}
static NSString *aplikasi(NSString *k) { return [NSString stringWithFormat:@"am start -f 0x10000000 -a android.intent.action.MAIN -c android.intent.category.APP_%@", k]; }
static NSString *sensor(int nomor, NSString *nama) {  // membalik izin kamera atau mikrofon seluruh sistem
  return [NSString stringWithFormat:@"{ if dumpsys sensor_privacy | tr -d ' \\n' | grep -qE 'sensor=%d,?toggles=.?\\{?toggle_type=1state_type=1'; then cmd sensor_privacy disable 0 %@; else cmd sensor_privacy enable 0 %@; fi; }", nomor, nama, nama];
}

// ---------- keyboard
// Kode tombol Mac ke kode tombol Linux yang dikenal keyboard emulator.
static int kodeLinux(unsigned short k) {
  static const struct { unsigned char m; short l; } t[] = {
    {0,30},{1,31},{2,32},{3,33},{4,35},{5,34},{6,44},{7,45},{8,46},{9,47},{11,48},{12,16},{13,17},{14,18},{15,19},{16,21},{17,20},
    {18,2},{19,3},{20,4},{21,5},{22,7},{23,6},{24,13},{25,10},{26,8},{27,12},{28,9},{29,11},{30,27},{31,24},{32,22},{33,26},{34,23},{35,25},
    {36,28},{37,38},{38,36},{39,40},{40,37},{41,39},{42,43},{43,51},{44,53},{45,49},{46,50},{47,52},{48,15},{49,57},{50,399},{51,14},{53,158},
    {76,28},{117,111},{115,452},{119,453},{123,105},{124,106},{125,108},{126,103},
    {82,11},{83,2},{84,3},{85,4},{86,5},{87,6},{88,7},{89,8},{91,9},{92,10},{65,52},{75,53},{78,12},{81,13},
    {56,42},{60,54},{59,29},{62,97},{58,56},{61,100},{57,58},
  };
  for (size_t i = 0; i < sizeof t / sizeof *t; i++) if (t[i].m == k) return t[i].l;
  return 0;
}
// Tombol yang tidak ada di keyboard emulator dikirim sebagai kode Android.
static int kodeAndroid(unsigned short k) {
  switch (k) {
    case 116: return 92; case 121: return 93;
    case 122: return 131; case 120: return 132; case 99: return 133; case 118: return 134; case 96: return 135; case 97: return 136;
    case 98: return 137; case 100: return 138; case 101: return 139; case 109: return 140; case 103: return 141; case 111: return 142;
  }
  return 0;
}

static NSMutableIndexSet *ditekan;          // kode Linux yang sedang turun
static BOOL cmd, cmdDipakai, tidur;
static double waktuTab;

static void turun(int l) {
  if (!l || [ditekan containsIndex:l]) return;
  [ditekan addIndex:l]; kirimKode(l, YES);
  if (l == 15) waktuTab = NSProcessInfo.processInfo.systemUptime;
}
static void naik(int l) {
  if (!l || ![ditekan containsIndex:l]) return;
  [ditekan removeIndex:l];
  // Android 17 membiarkan daftar Alt+Tab terbuka bila Alt dilepas kurang dari 0,2 detik setelah Tab.
  double sisa = 0.28 - (NSProcessInfo.processInfo.systemUptime - waktuTab);
  if ((l == 56 || l == 100) && sisa > 0)
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(sisa * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (![ditekan containsIndex:l]) kirimKode(l, NO); });
  else kirimKode(l, NO);
}
static void lepasSemua(void) { [ditekan enumerateIndexesUsingBlock:^(NSUInteger l, BOOL *s) { kirimKode((int)l, NO); }]; [ditekan removeAllIndexes]; cmd = cmdDipakai = NO; }

// Mengembalikan NO bila kombinasi itu tidak punya padanan.
static BOOL pintasanCmd(unsigned short k, NSEventModifierFlags f) {
  BOOL shift = (f & NSEventModifierFlagShift) != 0;
  switch (k) {
    case 36: case 76: case 2: return ketuk(102);                                   // Enter, D: Home
    case 51: return ketuk(158);                                                    // Backspace: Back
    case 48: return ketuk(580);                                                    // Tab: Recents
    case 44: perintah(@"input keycombination 117 76"); return YES;                 // /: daftar pintasan
    case 45: perintah(@"input keycombination 117 42"); return YES;                 // N: notifikasi
    case 37: tidur = YES; perintah(@"input keyevent 223"); return YES;             // L: kunci layar
    case 11: perintah(aplikasi(@"BROWSER")); return YES;
    case 8: perintah(aplikasi(@"CONTACTS")); return YES;
    case 14: perintah(aplikasi(@"EMAIL")); return YES;
    case 40: perintah(aplikasi(@"CALENDAR")); return YES;
    case 46: perintah(aplikasi(@"MAPS")); return YES;
    case 35: perintah(aplikasi(@"MUSIC")); return YES;
    case 15: perintah(@"am start -n com.google.android.documentsui/com.android.documentsui.files.FilesActivity"); return YES;
    case 3: perintah(@"am start -a android.search.action.GLOBAL_SEARCH"); return YES;
    case 6: perintah(@"am start -a android.settings.SETTINGS"); return YES;
    case 1: perintah(shift ? @"input keyevent 120" : aplikasi(@"MESSAGING")); return YES;  // S: pesan, Shift+S: tangkapan layar
    case 9: perintah(shift ? sensor(2, @"camera") : @"am start -a android.settings.CAST_SETTINGS"); return YES;  // V: Cast, Shift+V: kamera
    case 0: if (!shift) return NO; perintah(sensor(1, @"microphone")); return YES;  // Shift+A: mikrofon
    case 123: perintah(@"input keycombination 117 113 21"); return YES;            // panah: bagi layar
    case 124: perintah(@"input keycombination 117 113 22"); return YES;
    case 126: perintah(@"input keycombination 117 113 19"); return YES;
    case 125: return ketuk(102);
  }
  return NO;
}

static BOOL tombol(NSEvent *e) {
  unsigned short k = e.keyCode; NSEventModifierFlags f = e.modifierFlags; int l = kodeLinux(k);
  if (e.type == NSEventTypeFlagsChanged) {
    if (k == 54 || k == 55) {                                                      // Cmd
      BOOL t = (f & NSEventModifierFlagCommand) != 0;
      if (t && !cmd) { cmd = YES; cmdDipakai = NO; }
      else if (!t && cmd) { cmd = NO; if (!cmdDipakai) perintah(@"input keyevent 117"); }  // ditekan sendirian: semua aplikasi
      return YES;
    }
    if (k == 57) return ketuk(58);
    if (!l) return YES;
    NSEventModifierFlags m = (k == 56 || k == 60) ? NSEventModifierFlagShift : (k == 59 || k == 62) ? NSEventModifierFlagControl : NSEventModifierFlagOption;
    BOOL masihTurun = (f & m) != 0 && ![ditekan containsIndex:l];
    if (masihTurun) turun(l); else naik(l);
    return YES;
  }
  if (e.type == NSEventTypeKeyUp) { naik(l); return YES; }
  if (tidur) { tidur = NO; perintah(@"input keyevent 224"); return YES; }
  if (f & NSEventModifierFlagCommand) {
    if (k == 12) return NO;                                                        // Cmd+Q tetap menutup aplikasi
    cmdDipakai = YES;
    if (!e.isARepeat) pintasanCmd(k, f);
    return YES;
  }
  if (e.isARepeat) return YES;                                                     // pengulangan diurus Android
  if (k == 118 && (f & NSEventModifierFlagOption)) {                               // Alt+F4: tutup aplikasi di depan
    perintah(@"{ p=$(dumpsys activity activities | grep -m1 topResumedActivity | sed 's/.* u[0-9]* //; s/\\/.*//'); case \"$p\" in *launcher*|'') ;; *) am force-stop $p; input keyevent 3;; esac; }");
    return YES;
  }
  if (k == 49 && (f & NSEventModifierFlagShift) && !(f & (NSEventModifierFlagControl | NSEventModifierFlagOption))) {
    perintah(@"input keyevent 204"); return YES;                                   // Shift+Spasi: ganti bahasa
  }
  if (l) turun(l); else if (kodeAndroid(k)) perintah([NSString stringWithFormat:@"input keyevent %d", kodeAndroid(k)]);
  return YES;
}

// ---------- gulir dan cubit
// Jarak gulir diambil dari gerakan jari yang sebenarnya dalam milimeter, bukan angka gulir macOS yang sudah dipercepat.
// Android lalu menghitung luncurannya sendiri dari kecepatan jari saat diangkat, persis seperti layar sentuh.
static NSRect layar(NSWindow *w) { return w.contentView.bounds; }
static NSPoint letak(NSEvent *e, NSWindow *w) {
  NSPoint p = [w.contentView convertPoint:[w convertPointFromScreen:NSEvent.mouseLocation] fromView:nil];
  if (!w.contentView.isFlipped) p.y = NSHeight(layar(w)) - p.y;
  return p;
}
static double kini(void) { return NSProcessInfo.processInfo.systemUptime; }
static BOOL menggulir, mencubit, mentah, terbalik; static NSPoint jari; static int idJari = 101, sumbu; static NSTimer *akhirRoda;
static NSPoint pusat; static CGFloat renggang, renggangAwal; static BOOL cubitBaru;
static double waktuMentah = -1, luncurSampai = -1; static int jariMentah; static CGFloat halusX, halusY; static NSPoint laju;
static NSPoint kumpul;                                                              // gerakan sejak dua jari diletakkan, mm
static int menahan; static double waktuTahan;                                       // 1: menghentikan luncuran, 2: sudah digeser sedikit
static BOOL animasi;

// Sisi pendek layar Android selalu 800 dp. Android mengabaikan 8 dp pertama dari setiap usapan.
static CGFloat satuDp(NSRect l) { return MIN(NSWidth(l), NSHeight(l)) / 800; }
static CGFloat ambang(NSRect l) { return 8 * satuDp(l) + 1; }
static CGFloat titikPerMm(NSWindow *w) {
  NSScreen *s = w.screen ?: NSScreen.mainScreen; CGSize mm = CGDisplayScreenSize([s.deviceDescription[@"NSScreenNumber"] unsignedIntValue]);
  return mm.width > 50 ? MIN(MAX(NSWidth(s.frame) / mm.width, 3.5), 6.5) : 5;
}
static CGFloat kecepatan(void) {  // dipilih di menu Kecepatan Gulir
  NSString *f = [NSProcessInfo.processInfo.environment[@"ANDROID_HOME"].stringByDeletingLastPathComponent stringByAppendingPathComponent:@"gulir.txt"];
  double k = f ? [NSString stringWithContentsOfFile:f encoding:NSUTF8StringEncoding error:nil].doubleValue : 0;
  return k >= 0.2 && k <= 5 ? k : 1.3;
}
static CGFloat skala = 6.5;
// Usapan tidak dimulai di tepi, supaya tidak terbaca sebagai gestur sistem (Back di kiri dan kanan, bilah di bawah, panel di atas).
static NSPoint aman(NSRect l, NSPoint p) {
  CGFloat d = satuDp(l); return NSMakePoint(MIN(MAX(p.x, 40 * d), NSWidth(l) - 40 * d), MIN(MAX(p.y, 40 * d), NSHeight(l) - 56 * d));
}

void gulirMulai(NSPoint p) { if (menggulir) return; menggulir = YES; jari = p; laju = NSZeroPoint; sentuh(SENTUH_MULAI, idJari, jari); }
void gulirGerak(NSRect l, CGFloat dx, CGFloat dy) {
  if (!menggulir) return;
  const CGFloat tepi = 24;
  NSPoint b = NSMakePoint(jari.x + dx, jari.y + dy);
  if (!NSPointInRect(b, NSInsetRect(l, tepi, tepi))) {
    // Jari virtual sampai di tepi: jari kedua diletakkan di sisi lain, lalu jari pertama diangkat, sehingga gulir tidak terputus.
    sentuh(SENTUH_GERAK, idJari, NSMakePoint(MIN(MAX(b.x, tepi), NSMaxX(l) - tepi), MIN(MAX(b.y, tepi), NSMaxY(l) - tepi)));
    int baru = idJari == 101 ? 102 : 101;
    NSPoint a = NSMakePoint(fabs(dx) > fabs(dy) ? (dx > 0 ? NSWidth(l) * 0.2 : NSWidth(l) * 0.8) : MIN(MAX(b.x, tepi), NSMaxX(l) - tepi),
                            fabs(dx) > fabs(dy) ? MIN(MAX(b.y, tepi), NSMaxY(l) - tepi) : (dy > 0 ? NSHeight(l) * 0.2 : NSHeight(l) * 0.8));
    sentuh(SENTUH_MULAI, baru, a); sentuh(SENTUH_SELESAI, idJari, jari);
    idJari = baru; jari = a;
    return;
  }
  BOOL pindah = lround(b.x) != lround(jari.x) || lround(b.y) != lround(jari.y);
  jari = b; if (pindah) sentuh(SENTUH_GERAK, idJari, jari);
}
void gulirSelesai(void) {
  if (!menggulir) return;
  menggulir = mentah = NO; sentuh(SENTUH_SELESAI, idJari, jari);
  // Perkiraan lama luncuran Android untuk kecepatan ini, supaya dua jari yang diletakkan lagi bisa menghentikannya.
  NSWindow *w = jendelaAndroid(); double v = hypot(laju.x, laju.y) / (w ? satuDp(layar(w)) : 1);
  luncurSampai = v > 150 ? kini() + 0.8 * exp(log(0.35 * v / 778) / 1.358) : -1;
}
// Dua jari diletakkan saat isi masih meluncur: luncuran berhenti, seperti menyentuh layar. Geseran kecil mencegahnya terbaca sebagai ketukan.
static void geserTahan(void) {
  NSWindow *w = jendelaAndroid(); if (menahan != 1 || !w) return;
  menahan = 2; jari.y += ambang(layar(w)); sentuh(SENTUH_GERAK, idJari, jari);
}
static void tahan(NSPoint p) {
  if (menahan || menggulir || mencubit || animasi) return;
  menahan = 1; waktuTahan = kini(); double ini = waktuTahan; luncurSampai = -1; jari = p; sentuh(SENTUH_MULAI, idJari, jari);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ if (waktuTahan == ini) geserTahan(); });
}
static void lepasTahan(void) {
  if (!menahan) return;
  geserTahan(); menahan = 0; int id = idJari; NSPoint p = jari; idJari = id == 101 ? 102 : 101;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 80 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ sentuh(SENTUH_SELESAI, id, p); });
}
// Jari yang bergerak hampir lurus dikunci ke satu arah, supaya gulir ke bawah tidak ikut bergeser ke samping.
static void kunciArah(CGFloat *dx, CGFloat *dy) {
  halusX = halusX * 0.8 + fabs(*dx) * 0.2; halusY = halusY * 0.8 + fabs(*dy) * 0.2;
  if (sumbu == 1 && halusX > halusY * 0.7 && halusX > 0.05) sumbu = 0;
  if (sumbu == 2 && halusY > halusX * 0.7 && halusY > 0.05) sumbu = 0;
  if (sumbu == 1) *dx = 0; else if (sumbu == 2) *dy = 0;
}
static void mulaiUsap(NSWindow *w, NSEvent *e, CGFloat dx, CGFloat dy) {
  NSRect l = layar(w); CGFloat t = ambang(l); BOOL datar = fabs(dx) > fabs(dy);
  CGFloat besar = datar ? fabs(dx) : fabs(dy), kecil = datar ? fabs(dy) : fabs(dx);
  sumbu = besar >= kecil * 2 ? (datar ? 2 : 1) : 0; halusX = halusY = 0; if (datar) halusX = 0.3; else halusY = 0.3;
  if (menahan) { int m = menahan; menahan = 0; menggulir = YES; laju = NSZeroPoint; if (m == 2 && !datar) return; }
  else gulirMulai(aman(l, letak(e, w)));
  // Jarak yang diabaikan Android dilewati sekaligus, supaya gulir pelan pun langsung terasa.
  gulirGerak(l, datar ? copysign(t, dx) : 0, datar ? 0 : copysign(t, dy));
}

static BOOL gulir(NSEvent *e, NSWindow *w) {
  if (mencubit || animasi || tigaJariAktif()) { gulirSelesai(); lepasTahan(); return YES; }
  if (e.momentumPhase != NSEventPhaseNone) return YES;                             // luncuran dihitung Android sendiri
  CGFloat dx = e.scrollingDeltaX, dy = e.scrollingDeltaY;
  if (e.phase == NSEventPhaseNone) {                                               // roda mouse biasa
    CGFloat s = e.hasPreciseScrollingDeltas ? 1 : 24;
    if (!menggulir) gulirMulai(aman(layar(w), letak(e, w)));
    gulirGerak(layar(w), dx * s, dy * s);
    [akhirRoda invalidate];
    akhirRoda = [NSTimer scheduledTimerWithTimeInterval:0.12 repeats:NO block:^(NSTimer *t) { gulirSelesai(); }];
    return YES;
  }
  if (e.phase & NSEventPhaseMayBegin) { if (kini() < luncurSampai) tahan(aman(layar(w), letak(e, w))); return YES; }
  if (e.phase & (NSEventPhaseBegan | NSEventPhaseChanged)) {
    BOOL ada = kini() - waktuMentah < 0.15;
    if (dx == 0 && dy == 0) return YES;
    if (!menggulir) {
      if (ada && jariMentah < 2) return YES;                                       // satu jari sudah diangkat
      skala = titikPerMm(w) * kecepatan(); mentah = ada;
      // Arah gulir mengikuti pilihan Natural scrolling: dicocokkan langsung antara gerakan jari dan angka dari macOS.
      CGFloat cocok = kumpul.x * dx + kumpul.y * dy; terbalik = hypot(kumpul.x, kumpul.y) > 0.15 ? cocok < 0 : !e.isDirectionInvertedFromDevice;
      mulaiUsap(w, e, dx, dy);
      static BOOL sudahCatat; if (!sudahCatat) { sudahCatat = YES; catat([NSString stringWithFormat:@"gulir: %@, %.1f titik per mm", ada ? @"gerakan jari langsung" : @"angka dari macOS", skala]); }
    }
    if (!mentah) { CGFloat k = 0.4 * kecepatan(); dx *= k; dy *= k; kunciArah(&dx, &dy); gulirGerak(layar(w), dx, dy); }
  } else if (e.phase & (NSEventPhaseEnded | NSEventPhaseCancelled)) { gulirSelesai(); lepasTahan(); }
  return YES;
}
// dx, dy: pergeseran jari dalam milimeter sejak bingkai sebelumnya, y ke bawah. dt dalam detik.
static void usapMentah(CGFloat dx, CGFloat dy, double dt) {
  NSWindow *w = jendelaAndroid(); if (!w || !menggulir || !mentah) return;
  kunciArah(&dx, &dy); CGFloat k = terbalik ? -skala : skala; dx *= k; dy *= k;
  if (dt > 0.001 && dt < 0.1) { laju.x = laju.x * 0.6 + dx / dt * 0.4; laju.y = laju.y * 0.6 + dy / dt * 0.4; }
  gulirGerak(layar(w), dx, dy);
}

static void dua(int jenis) { sentuhBanyak(jenis, 103, NSMakePoint(pusat.x - renggang, pusat.y), YES); sentuh(jenis, 104, NSMakePoint(pusat.x + renggang, pusat.y)); }
void cubitMulai(NSRect l, NSPoint p) {
  if (mencubit || animasi) return;
  gulirSelesai(); lepasTahan(); mencubit = cubitBaru = YES; renggangAwal = renggang = MIN(NSWidth(l), NSHeight(l)) * 0.14;
  pusat = NSMakePoint(MIN(MAX(p.x, renggang + 30), NSWidth(l) - renggang - 30), MIN(MAX(p.y, 30), NSHeight(l) - 30)); dua(SENTUH_MULAI);
}
void cubitGerak(NSRect l, CGFloat m) {
  if (!mencubit || m == 0) return;
  CGFloat r = renggang * (1 + m);
  if (cubitBaru) { cubitBaru = NO; r += copysign(ambang(l), m); }                  // jarak yang diabaikan Android
  if (r < 14 || r > MIN(pusat.x, NSWidth(l) - pusat.x) - 8) {                      // ruangnya habis: kedua jari diletakkan ulang
    dua(SENTUH_SELESAI); renggang = m > 0 ? renggangAwal * 0.5 : renggangAwal; cubitBaru = YES; dua(SENTUH_MULAI); return;
  }
  renggang = r; dua(SENTUH_GERAK);
}
void cubitSelesai(void) { if (mencubit) { mencubit = NO; dua(SENTUH_SELESAI); } }
static BOOL cubit(NSEvent *e, NSWindow *w) {
  if ((e.phase & (NSEventPhaseEnded | NSEventPhaseCancelled)) || tigaJariAktif()) { cubitSelesai(); return YES; }
  if (e.phase & NSEventPhaseBegan) cubitMulai(layar(w), letak(e, w));
  cubitGerak(layar(w), e.magnification);
  return YES;
}
// Ketuk dua jari: menu konteks. Di Android sentuh, menu konteks muncul lewat tekan lama.
void menuKonteks(NSPoint p) {
  lepasTahan(); sentuh(SENTUH_MULAI, 105, p);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 650 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ sentuh(SENTUH_SELESAI, 105, p); });
}

// ---------- tiga jari
// Usapan ke atas dan ke samping diteruskan sebagai usapan dari tepi bawah layar, sehingga Android ikut bergerak bersama jari.
static int jumlah, paling, sumber, arah; static NSPoint asal; static double waktuAsal, lebarMm = 130, tinggiMm = 80; static BOOL bergerak;
int navigasi = -1; static NSPoint ujung, mulaiUjung; static CGFloat tempuh;
enum { ARAH_BELUM = 0, ARAH_ATAS, ARAH_SAMPING, ARAH_SELESAI };
BOOL tigaJariAktif(void) { return paling >= 3 && jumlah > 0; }
static void bacaNavigasi(void) {  // 2: navigasi gestur, bawaan Android 17
  NSString *adb = [NSProcessInfo.processInfo.environment[@"ANDROID_HOME"] stringByAppendingPathComponent:@"platform-tools/adb"]; if (!adb) return;
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
    NSTask *t = [NSTask new]; NSPipe *p = [NSPipe pipe]; NSMutableDictionary *e = NSProcessInfo.processInfo.environment.mutableCopy; [e removeObjectForKey:@"DYLD_INSERT_LIBRARIES"];
    t.executableURL = [NSURL fileURLWithPath:adb]; t.arguments = @[ @"-s", Serial, @"shell", @"settings get secure navigation_mode" ]; t.environment = e;
    t.standardInput = NSFileHandle.fileHandleWithNullDevice; t.standardError = NSFileHandle.fileHandleWithNullDevice; t.standardOutput = p;
    if (![t launchAndReturnError:nil]) return;
    NSString *s = [[NSString alloc] initWithData:[p.fileHandleForReading readDataToEndOfFile] encoding:NSUTF8StringEncoding];
    if (s.length && isdigit([s characterAtIndex:0])) { int n = s.intValue; dispatch_async(dispatch_get_main_queue(), ^{ navigasi = n; }); }
  });
}
static void gantiAplikasi(BOOL mundur) {
  if (mundur) kirimKode(42, YES);
  kirimKode(56, YES); ketuk(15);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 320 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ kirimKode(56, NO); if (mundur) kirimKode(42, NO); });
}
// Menyelesaikan gerakan jari virtual dengan halus, diam sebentar bila perlu, lalu mengangkatnya.
static void tuntaskan(NSPoint ke, double lama, double diam) {
  animasi = YES; NSPoint dari = ujung; double t0 = kini();
  dispatch_source_t s = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
  dispatch_source_set_timer(s, DISPATCH_TIME_NOW, 8 * NSEC_PER_MSEC, NSEC_PER_MSEC);
  dispatch_source_set_event_handler(s, ^{
    double b = MIN(1, (kini() - t0) / lama), h = diam > 0 ? 1 - (1 - b) * (1 - b) : b;
    NSPoint p = NSMakePoint(dari.x + (ke.x - dari.x) * h, dari.y + (ke.y - dari.y) * h);
    if (b < 1 || !NSEqualPoints(ujung, p)) { ujung = p; sentuh(SENTUH_GERAK, 106, p); }
    if (b >= 1 && kini() - t0 >= lama + diam) { dispatch_source_cancel(s); sentuh(SENTUH_SELESAI, 106, ujung); animasi = NO; }
  });
  dispatch_resume(s);
}
static void selesaiTiga(void) {
  NSWindow *w = jendelaAndroid(); int a = arah; arah = ARAH_SELESAI;
  if (!w || (a != ARAH_ATAS && a != ARAH_SAMPING)) return;
  NSRect l = layar(w); BOOL jadi = fabs(tempuh) >= 9;
  catat([NSString stringWithFormat:@"tiga jari: %@ %.0f mm%@", a == ARAH_ATAS ? @"atas" : tempuh > 0 ? @"kanan" : @"kiri", fabs(tempuh), jadi ? @"" : @", dibatalkan"]);
  if (!jadi) tuntaskan(mulaiUjung, 0.12, 0.08);
  else if (a == ARAH_ATAS) tuntaskan(NSMakePoint(ujung.x, MIN(ujung.y, NSHeight(l) * 0.55)), 0.14, 0.3);
  else { CGFloat x = mulaiUjung.x + copysign(NSWidth(l) * 0.4, tempuh); tuntaskan(NSMakePoint(tempuh > 0 ? MAX(x, ujung.x + 40) : MIN(x, ujung.x - 40), ujung.y), 0.1, 0); }
}
// n = jumlah jari, p = titik tengah (0..1, y ke atas). Dipanggil untuk setiap bingkai trackpad.
void bingkaiTrackpad(int dari, int n, NSPoint p, double t) {
  if (n >= 3 && !sumber) sumber = dari;
  if (sumber && dari != sumber) return;
  NSPoint mm = NSMakePoint(p.x * lebarMm, p.y * tinggiMm);
  if (n != jumlah) {
    if (jumlah == 0) { paling = 0; arah = ARAH_BELUM; bergerak = NO; waktuAsal = t; }
    if (jumlah == 3 && n < 3 && paling == 3) selesaiTiga();
    if (n > jumlah) asal = mm;
    jumlah = n; paling = MAX(paling, n);
    if (n == 3) { gulirSelesai(); cubitSelesai(); lepasTahan(); }
    if (n > 3 && (arah == ARAH_ATAS || arah == ARAH_SAMPING)) { tempuh = 0; selesaiTiga(); }
    if (n == 0) {
      if (paling == 3 && !bergerak && t - waktuAsal < 0.35) { catat(@"tiga jari: ketuk, Back"); ketuk(158); }
      if (paling >= 3) bacaNavigasi();
    }
    return;
  }
  if (n != 3 || paling != 3 || arah == ARAH_SELESAI) return;
  CGFloat dx = mm.x - asal.x, dy = mm.y - asal.y; NSWindow *w = jendelaAndroid(); NSRect l = w ? layar(w) : NSZeroRect;
  if (hypot(dx, dy) > 2) bergerak = YES;
  if (arah == ARAH_BELUM) {
    if (hypot(dx, dy) < 3.5 || animasi) return;
    BOOL tegak = fabs(dy) > fabs(dx);
    if (tegak && dy < 0) { arah = ARAH_SELESAI; catat(@"tiga jari: bawah, Home"); ketuk(102); return; }
    if (navigasi != 2 || !w) {                                                     // navigasi tiga tombol: tidak ada gestur yang bisa diikuti
      if (fabs(tegak ? dy : dx) < 9) return;
      arah = ARAH_SELESAI; catat(tegak ? @"tiga jari: atas, Recents" : dx > 0 ? @"tiga jari: kanan" : @"tiga jari: kiri"); if (tegak) ketuk(580); else gantiAplikasi(dx > 0); return;
    }
    arah = tegak ? ARAH_ATAS : ARAH_SAMPING; asal = mm; dx = dy = 0;
    mulaiUjung = ujung = NSMakePoint(NSWidth(l) * 0.5, NSHeight(l) - 2); sentuh(SENTUH_MULAI, 106, ujung);
  }
  CGFloat k = titikPerMm(w), t0 = ambang(l);
  if (arah == ARAH_ATAS) { tempuh = MAX(0, dy); ujung.y = MIN(MAX(mulaiUjung.y - tempuh * k * 2 - (tempuh > 0 ? t0 : 0), NSHeight(l) * 0.15), mulaiUjung.y); tempuh += 3.5; }
  else { tempuh = dx; ujung.x = MIN(MAX(mulaiUjung.x + tempuh * k * 3 + (tempuh ? copysign(t0, tempuh) : 0), 10), NSWidth(l) - 10); tempuh += copysign(3.5, tempuh); }
  sentuh(SENTUH_GERAK, 106, ujung);
}

// Semua jari di trackpad pada satu saat, dalam milimeter, y ke bawah.
void bingkaiJari(int dari, const JariMm *j, int n, double t) {
  static JariMm lama[16]; static int nLama; static double tLama; static int dariLama;
  n = MIN(n, 16);
  if (dari == dariLama || n >= nLama) {
    CGFloat x = 0, y = 0; int sama = 0;
    for (int i = 0; i < n; i++) for (int k = 0; k < nLama; k++) if (j[i].id == lama[k].id) { x += j[i].x - lama[k].x; y += j[i].y - lama[k].y; sama++; }
    jariMentah = n; waktuMentah = kini();
    if (n < 2) {
      if (mentah) gulirSelesai();
      if (n == 0) { cubitSelesai(); lepasTahan(); }                                // pengaman: tidak ada jari yang tertinggal di layar
    } else if (n == 2 && sama == 2) { kumpul.x += x / 2; kumpul.y += y / 2; } else kumpul = NSZeroPoint;
    if (n == 2 && sama == 2) usapMentah(x / 2, y / 2, t - tLama);
    memcpy(lama, j, sizeof(JariMm) * n); nLama = n; tLama = t; dariLama = dari;
  }
}

// Sumber 1: bingkai mentah trackpad dari sistem. Sumber 2: NSTouch, bila yang pertama tidak tersedia.
typedef struct { float x, y; } Titik;
typedef struct { int bingkai; double waktu; int id, keadaan, x1, x2; Titik letak, laju; float ukuran; int nol; float sudut, besar, kecil; Titik mm, lajuMm; int nol2[2]; float rapat; } JariMT;
static BOOL perhatikan;
static int (*ukuranAlat)(void *, int *, int *);
static int bingkaiMT(void *alat, JariMT *j, int n, double t, int b) {
  int m = 0, lb = 0, tg = 0; double x = 0, y = 0; JariMm d[16];
  if (ukuranAlat) ukuranAlat(alat, &lb, &tg);                                      // seperseratus milimeter
  double lm = lb > 3000 && lb < 40000 ? lb / 100.0 : 130, tm = tg > 2000 && tg < 30000 ? tg / 100.0 : 80;
  for (int i = 0; i < n && m < 16; i++) if (j[i].keadaan >= 3 && j[i].keadaan <= 5) {
    d[m++] = (JariMm){ j[i].id, j[i].letak.x * lm, (1 - j[i].letak.y) * tm }; x += j[i].letak.x; y += j[i].letak.y;
  }
  NSPoint p = m ? NSMakePoint(x / m, y / m) : NSZeroPoint; NSData *s = [NSData dataWithBytes:d length:sizeof(JariMm) * m]; int dari = (int)((uintptr_t)alat >> 4) & 0xffffff;
  dispatch_async(dispatch_get_main_queue(), ^{
    if (!perhatikan && m) return;
    lebarMm = lm; tinggiMm = tm; bingkaiJari(dari, s.bytes, m, t); bingkaiTrackpad(1, m, p, t);
  });
  return 0;
}
static void pasangTrackpad(void) {
  void *h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY);
  CFArrayRef (*daftar)(void) = h ? dlsym(h, "MTDeviceCreateList") : NULL;
  void (*pasang)(void *, void *) = h ? dlsym(h, "MTRegisterContactFrameCallback") : NULL;
  ukuranAlat = h ? dlsym(h, "MTDeviceGetSensorSurfaceDimensions") : NULL;
  int (*nyala)(void *, int) = h ? dlsym(h, "MTDeviceStart") : NULL;
  static NSMutableSet *sudahAda; if (!sudahAda) sudahAda = [NSMutableSet new];
  if (!daftar || !pasang || !nyala) { catat(@"trackpad: jalur sistem tidak ada"); return; }
  CFArrayRef a = daftar(); CFIndex n = a ? CFArrayGetCount(a) : 0;
  static CFIndex lalu = -1;
  if (n != lalu) { lalu = n; catat([NSString stringWithFormat:@"trackpad: %ld perangkat", (long)n]); }
  static NSMutableArray *tahan; if (!tahan) tahan = [NSMutableArray new];
  uint64_t (*nomor)(void *, uint64_t *) = dlsym(h, "MTDeviceGetDeviceID");
  for (CFIndex i = 0; i < n; i++) {
    void *d = (void *)CFArrayGetValueAtIndex(a, i); uint64_t tanda = (uint64_t)i; if (nomor) nomor(d, &tanda);
    if ([sudahAda containsObject:@(tanda)]) continue;
    [sudahAda addObject:@(tanda)]; [tahan addObject:(__bridge id)d]; pasang(d, (void *)bingkaiMT); nyala(d, 0);
  }
  if (a) CFRelease(a);
}
static void sentuhanNS(NSEvent *e) {
  NSSet<NSTouch *> *s = [e touchesMatchingPhase:NSTouchPhaseTouching inView:nil]; double x = 0, y = 0;
  for (NSTouch *j in s) { x += j.normalizedPosition.x; y += j.normalizedPosition.y; }
  bingkaiTrackpad(2, (int)s.count, s.count ? NSMakePoint(x / s.count, y / s.count) : NSZeroPoint, e.timestamp);
}

// ---------- pemasangan
static BOOL diAndroid(NSEvent *e, NSWindow *w) {  // kursor di atas layar Android, bukan di baris judul
  return NSPointInRect(NSEvent.mouseLocation, [w convertRectToScreen:[w.contentView convertRect:w.contentView.bounds toView:nil]]);
}
// Pemeriksaan mandiri: posisi klik dibandingkan dengan posisi yang benar-benar diterima Android (dibaca lewat getevent).
static double diterimaX = -1, diterimaY = -1; static int hasilAkhir[2] = { -1, -1 }, meleset; static NSTask *pendengar; static BOOL berhenti;
static void dengarkan(void) {
  static double mulaiDengar;
  if (berhenti || pendengar.running || kini() - mulaiDengar < 15) return;
  NSString *adb = [NSProcessInfo.processInfo.environment[@"ANDROID_HOME"] stringByAppendingPathComponent:@"platform-tools/adb"]; if (!adb) return;
  mulaiDengar = kini(); NSMutableData *sisa = [NSMutableData new];
  NSTask *t = [NSTask new]; NSPipe *p = [NSPipe pipe]; NSMutableDictionary *e = NSProcessInfo.processInfo.environment.mutableCopy; [e removeObjectForKey:@"DYLD_INSERT_LIBRARIES"];
  t.executableURL = [NSURL fileURLWithPath:adb]; t.environment = e;
  t.arguments = @[ @"-s", Serial, @"shell", @"d=$(getevent -pl | grep -B1 'virtio_input_multi_touch_1\"' | grep -o '/dev/input/event[0-9]*' | head -1); [ -n \"$d\" ] && exec getevent -l $d" ];
  t.standardInput = NSFileHandle.fileHandleWithNullDevice; t.standardError = NSFileHandle.fileHandleWithNullDevice; t.standardOutput = p;
  p.fileHandleForReading.readabilityHandler = ^(NSFileHandle *h) {
    NSData *d = h.availableData; if (!d.length) { h.readabilityHandler = nil; return; }
    [sisa appendData:d]; NSString *s = [[NSString alloc] initWithData:sisa encoding:NSISOLatin1StringEncoding]; NSArray *b = [s componentsSeparatedByString:@"\n"];
    double x = -1, y = -1;
    for (NSUInteger i = 0; i + 1 < b.count; i++) {
      NSRange r = [b[i] rangeOfString:@"ABS_MT_POSITION_"]; if (r.location == NSNotFound) continue;
      NSString *q = [b[i] substringFromIndex:NSMaxRange(r)]; unsigned v = 0; if (q.length < 3 || ![[NSScanner scannerWithString:[q substringFromIndex:1]] scanHexInt:&v]) continue;
      if ([q hasPrefix:@"X"]) x = v / 32767.0; else y = v / 32767.0;
    }
    [sisa setData:[b.lastObject dataUsingEncoding:NSISOLatin1StringEncoding]];
    dispatch_async(dispatch_get_main_queue(), ^{ if (x >= 0) diterimaX = x; if (y >= 0) diterimaY = y; });
  };
  if ([t launchAndReturnError:nil]) pendengar = t;
}
static void periksaKlik(NSPoint p, NSRect l) {
  BOOL tegak = NSHeight(l) > NSWidth(l); double x = p.x / NSWidth(l), y = p.y / NSHeight(l), a = diterimaX, b = diterimaY;
  if (a < 0 || b < 0) return;
  double c[2][2] = { { tegak ? 1 - y : x, tegak ? x : y }, { tegak ? y : 1 - x, tegak ? 1 - x : 1 - y } }; BOOL cocok = NO;
  for (int i = 0; i < 2; i++) if (fabs(a - c[i][0]) < 0.03 && fabs(b - c[i][1]) < 0.03) cocok = YES;
  if (hasilAkhir[tegak] != cocok || !cocok) catat([NSString stringWithFormat:@"periksa klik (%@): dikirim %.3f,%.3f, diterima Android %.3f,%.3f: %@", tegak ? @"tegak" : @"datar", x, y, a, b, cocok ? @"TEPAT" : @"MELESET"]);
  hasilAkhir[tegak] = cocok; if (cocok) { meleset = 0; return; }
  static BOOL sudah; if (++meleset < 3 || sudah) return;
  sudah = YES; catat(@"sentuhan meleset, menawarkan nyalakan ulang");
  [NSDistributedNotificationCenter.defaultCenter postNotificationName:@"id.pribadi.androidpolos.menu" object:@"Sentuhan Meleset" userInfo:nil deliverImmediately:YES];
}
// Klik dan seret diteruskan sebagai sentuhan, lewat jalur yang sama dengan gulir.
static BOOL klikKiri(NSEvent *e, NSWindow *w) {
  static BOOL turun; static int id = 100; static double waktu; static NSPoint p, awal; static NSSize ukuran; static int n;
  NSRect l = layar(w);
  if (e.type == NSEventTypeLeftMouseDown) {
    if (turun) { sentuh(SENTUH_SELESAI, id, p); turun = NO; }
    if (!diAndroid(e, w) || (e.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl))) return NO;
    p = letak(e, w);
    BOOL penuh = (w.styleMask & NSWindowStyleMaskFullScreen) != 0;
    if (!penuh && (p.x < 4 || p.x > NSWidth(l) - 4 || p.y > NSHeight(l) - 4)) return NO;   // tepi jendela: mengubah ukuran
    if (!w.keyWindow) { [NSApp activateIgnoringOtherApps:YES]; [w makeKeyAndOrderFront:nil]; }
    BOOL sisa = menggulir || mencubit || menahan; gulirSelesai(); cubitSelesai(); lepasTahan();
    if (!NSEqualSizes(ukuran, l.size)) { ukuran = l.size; n = 0; }
    NSString *akar = NSProcessInfo.processInfo.environment[@"ANDROID_HOME"].stringByDeletingLastPathComponent;
    if (n++ < 4 || (akar && access([akar stringByAppendingPathComponent:@"rekam"].fileSystemRepresentation, F_OK) == 0))
      catat([NSString stringWithFormat:@"klik: %.0f,%.0f dari %.0fx%.0f, jendela %@, kunci=%d, skala=%.1f, sisa=%d, bingkai=%@", p.x, p.y, l.size.width, l.size.height, NSStringFromRect(w.frame), w.keyWindow, w.backingScaleFactor, sisa, ukuranBingkai()]);
    id = id == 100 ? 99 : 100; turun = YES; waktu = kini(); awal = p; sentuh(SENTUH_MULAI, id, p); return YES;
  }
  if (!turun) return NO;
  NSPoint q = letak(e, w); q.x = MIN(MAX(q.x, 0), NSWidth(l) - 1); q.y = MIN(MAX(q.y, 0), NSHeight(l) - 1);
  if (e.type == NSEventTypeLeftMouseDragged) { if (lround(q.x) != lround(p.x) || lround(q.y) != lround(p.y)) { p = q; sentuh(SENTUH_GERAK, id, p); } return YES; }
  if (hypot(p.x - awal.x, p.y - awal.y) < 3) { NSPoint k = p; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ periksaKlik(k, l); }); }
  turun = NO; int ini = id; NSPoint akhir = p; double sisa = 0.04 - (kini() - waktu);     // ketukan trackpad bisa terlalu singkat untuk Android
  if (sisa > 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(sisa * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ sentuh(SENTUH_SELESAI, ini, akhir); });
  else sentuh(SENTUH_SELESAI, ini, akhir);
  return YES;
}
void pasangMasukan(void) {
  ditekan = [NSMutableIndexSet new];
  antrean = dispatch_queue_create("id.pribadi.androidpolos.perintah", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0));
  ambilJendela = simbol("__ZN16EmulatorQtWindow11getInstanceEv");
  antrekan = simbol("__ZN16EmulatorQtWindow14queueSkinEventE9SkinEvent");
  catat([NSString stringWithFormat:@"masukan: %@", antrekan && ambilJendela ? @"siap" : @"jalur emulator tidak ditemukan, perilaku bawaan dipakai"]);
  if (!antrekan || !ambilJendela) return;
  pasangUkuran();
  pasangTrackpad();
  __block int coba = 0; [NSTimer scheduledTimerWithTimeInterval:6 repeats:YES block:^(NSTimer *t) { if (navigasi >= 0 || ++coba > 100) [t invalidate]; else bacaNavigasi(); }];
  [NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer *t) { pasangTrackpad(); }];  // Magic Trackpad bisa tersambung belakangan
  NSEventMask m = NSEventMaskKeyDown | NSEventMaskKeyUp | NSEventMaskFlagsChanged | NSEventMaskScrollWheel | NSEventMaskMagnify | NSEventMaskRotate | NSEventMaskSwipe
    | NSEventMaskSmartMagnify | NSEventMaskGesture | NSEventMaskRightMouseDown | NSEventMaskRightMouseUp | NSEventMaskRightMouseDragged | NSEventMaskLeftMouseDown | NSEventMaskLeftMouseDragged | NSEventMaskLeftMouseUp;
  [NSEvent addLocalMonitorForEventsMatchingMask:m handler:^NSEvent *(NSEvent *e) {
    NSWindow *w = jendelaAndroid();
    BOOL milik = w && siap() && (e.window == w || (e.window == nil && w.keyWindow));
    perhatikan = w.keyWindow && diAndroid(e, w);
    if (!milik) return e;
    switch (e.type) {
      case NSEventTypeKeyDown: case NSEventTypeKeyUp: case NSEventTypeFlagsChanged: return w.keyWindow && tombol(e) ? nil : e;
      case NSEventTypeLeftMouseDown: case NSEventTypeLeftMouseDragged: case NSEventTypeLeftMouseUp:
        if (e.type == NSEventTypeLeftMouseDown && tidur) { tidur = NO; perintah(@"input keyevent 224"); return nil; }
        return klikKiri(e, w) ? nil : e;
      default: break;
    }
    if (!diAndroid(e, w) && !menggulir && !mencubit && !menahan) return e;
    switch (e.type) {
      case NSEventTypeScrollWheel: gulir(e, w); return nil;
      case NSEventTypeMagnify: cubit(e, w); return nil;
      case NSEventTypeGesture: sentuhanNS(e); return e;
      case NSEventTypeRightMouseDown: menuKonteks(letak(e, w)); return nil;
      default: return nil;                                                         // putar, usap, zoom pintar: tidak ada di Book Cover Keyboard
    }
  }];
  for (NSNotificationName n in @[ NSWindowDidResignKeyNotification, NSApplicationDidResignActiveNotification ])
    [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *x) {
      if ([x.object isKindOfClass:NSWindow.class] && x.object != jendelaAndroid()) return;
      perhatikan = NO; lepasSemua(); gulirSelesai(); cubitSelesai(); lepasTahan();
    }];
  [NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer *t) { if (jendelaAndroid()) dengarkan(); }];
  [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationWillTerminateNotification object:nil queue:nil usingBlock:^(NSNotification *n) { berhenti = YES; if (pendengar.running) [pendengar terminate]; }];
  [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *t) { NSWindow *w = jendelaAndroid(); perhatikan = w.keyWindow && NSApp.active && diAndroid(nil, w); }];
}
