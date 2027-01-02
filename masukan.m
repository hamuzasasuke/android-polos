// Keyboard dan trackpad ala Samsung Book Cover Keyboard, dimuat bersama jendela.m ke proses emulator.
// Keyboard: kode tombol dikirim sebagai keyboard fisik; pintasan Cmd dijalankan lewat satu sesi adb yang selalu terbuka.
// Trackpad: gulir dan cubit menjadi sentuhan jari sungguhan; gestur tiga jari menjadi Recents, Home, ganti aplikasi, Back.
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
static const CGFloat KepekaanGulir = 0.25;  // jarak gulir dibanding gerakan jari di trackpad
static NSRect layar(NSWindow *w) { return w.contentView.bounds; }
static NSPoint letak(NSEvent *e, NSWindow *w) {
  NSPoint p = [w.contentView convertPoint:[w convertPointFromScreen:NSEvent.mouseLocation] fromView:nil];
  if (!w.contentView.isFlipped) p.y = NSHeight(layar(w)) - p.y;
  return p;
}
static BOOL menggulir, mencubit; static NSPoint jari; static int idJari = 101; static NSTimer *akhirRoda;
static NSPoint pusat; static CGFloat renggang;

void gulirMulai(NSPoint p) { if (menggulir) return; menggulir = YES; jari = p; sentuh(SENTUH_MULAI, idJari, jari); }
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
  jari = b; sentuh(SENTUH_GERAK, idJari, jari);
}
void gulirSelesai(void) { if (menggulir) { menggulir = NO; sentuh(SENTUH_SELESAI, idJari, jari); } }

static BOOL gulir(NSEvent *e, NSWindow *w) {
  if (mencubit || tigaJariAktif()) { gulirSelesai(); return YES; }
  if (e.momentumPhase != NSEventPhaseNone) return YES;                             // luncuran dihitung Android sendiri
  if (e.phase == NSEventPhaseNone) {                                               // roda mouse biasa
    CGFloat s = e.hasPreciseScrollingDeltas ? 1 : 24;
    if (!menggulir) gulirMulai(letak(e, w));
    gulirGerak(layar(w), e.scrollingDeltaX * s, e.scrollingDeltaY * s);
    [akhirRoda invalidate];
    akhirRoda = [NSTimer scheduledTimerWithTimeInterval:0.12 repeats:NO block:^(NSTimer *t) { gulirSelesai(); }];
    return YES;
  }
  if (e.phase & (NSEventPhaseBegan | NSEventPhaseChanged)) {
    if (e.scrollingDeltaX == 0 && e.scrollingDeltaY == 0) return YES;
    CGFloat dx = e.scrollingDeltaX * KepekaanGulir, dy = e.scrollingDeltaY * KepekaanGulir;
    if (!menggulir) {
      gulirMulai(letak(e, w));
      // Android mengabaikan 8 dp pertama. Jarak itu dilewati sekaligus, supaya gulir pelan tetap langsung terasa.
      if (fabs(e.scrollingDeltaX) > fabs(e.scrollingDeltaY)) dx += copysign(9, dx); else dy += copysign(9, dy);
    }
    gulirGerak(layar(w), dx, dy);
  } else if (e.phase & (NSEventPhaseEnded | NSEventPhaseCancelled)) gulirSelesai();
  return YES;
}
static void dua(int jenis) { sentuhBanyak(jenis, 103, NSMakePoint(pusat.x - renggang, pusat.y), YES); sentuh(jenis, 104, NSMakePoint(pusat.x + renggang, pusat.y)); }
void cubitMulai(NSRect l, NSPoint p) {
  if (mencubit) return;
  gulirSelesai(); mencubit = YES; renggang = MIN(NSWidth(l), NSHeight(l)) * 0.14;
  pusat = NSMakePoint(MIN(MAX(p.x, renggang + 30), NSWidth(l) - renggang - 30), MIN(MAX(p.y, 30), NSHeight(l) - 30)); dua(SENTUH_MULAI);
}
void cubitGerak(NSRect l, CGFloat m) {
  if (!mencubit) return;
  CGFloat batas = MIN(pusat.x, NSWidth(l) - pusat.x) - 8;
  renggang = MIN(MAX(renggang * (1 + m), 16), batas); dua(SENTUH_GERAK);
}
void cubitSelesai(void) { if (mencubit) { mencubit = NO; dua(SENTUH_SELESAI); } }
static BOOL cubit(NSEvent *e, NSWindow *w) {
  if (tigaJariAktif()) return YES;
  if (e.phase & NSEventPhaseBegan) cubitMulai(layar(w), letak(e, w));
  if (e.phase & (NSEventPhaseBegan | NSEventPhaseChanged)) cubitGerak(layar(w), e.magnification);
  if (e.phase & (NSEventPhaseEnded | NSEventPhaseCancelled)) cubitSelesai();
  return YES;
}
// Ketuk dua jari: menu konteks. Di Android sentuh, menu konteks muncul lewat tekan lama.
void menuKonteks(NSPoint p) {
  sentuh(SENTUH_MULAI, 105, p);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 650 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ sentuh(SENTUH_SELESAI, 105, p); });
}

// ---------- tiga jari
static int jumlah, paling; static NSPoint asal, kini; static double waktuAsal, terakhirTiga; static BOOL sudah; static int sumber;
BOOL tigaJariAktif(void) { return paling >= 3 && jumlah > 0; }
static void gantiAplikasi(BOOL mundur) {
  if (mundur) kirimKode(42, YES);
  kirimKode(56, YES); ketuk(15);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 320 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ kirimKode(56, NO); if (mundur) kirimKode(42, NO); });
}
// n = jumlah jari, p = titik tengah (0..1, y ke atas). Dipanggil untuk setiap bingkai trackpad.
void bingkaiTrackpad(int dari, int n, NSPoint p, double t) {
  if (n >= 3 && !sumber) sumber = dari;
  if (sumber && dari != sumber) return;
  if (n != jumlah) {
    if (jumlah == 0) { paling = 0; sudah = NO; waktuAsal = t; }
    if (n > jumlah || n >= 3) { asal = p; kini = p; }
    jumlah = n; paling = MAX(paling, n);
    if (n == 3) { terakhirTiga = t; gulirSelesai(); cubitSelesai(); }
    if (n == 0 && paling == 3 && !sudah && t - waktuAsal < 0.35) { catat(@"tiga jari: ketuk, Back"); ketuk(158); }
    return;
  }
  if (n != 3 || paling != 3 || sudah) return;
  kini = p;
  CGFloat dx = kini.x - asal.x, dy = kini.y - asal.y;
  if (fabs(dx) > 0.03 || fabs(dy) > 0.04) waktuAsal = -1;                          // bergerak, jadi bukan ketukan
  if (fabs(dy) >= 0.11 && fabs(dy) > fabs(dx)) { sudah = YES; catat(dy > 0 ? @"tiga jari: atas, Recents" : @"tiga jari: bawah, Home"); ketuk(dy > 0 ? 580 : 102); }
  else if (fabs(dx) >= 0.09 && fabs(dx) > fabs(dy)) { sudah = YES; catat(dx > 0 ? @"tiga jari: kanan" : @"tiga jari: kiri"); gantiAplikasi(dx > 0); }
}

// Sumber 1: bingkai mentah trackpad dari sistem. Sumber 2: NSTouch, bila yang pertama tidak tersedia.
typedef struct { float x, y; } Titik;
typedef struct { int bingkai; double waktu; int id, keadaan, x1, x2; Titik letak, laju; float ukuran; int nol; float sudut, besar, kecil; Titik mm, lajuMm; int nol2[2]; float rapat; } JariMT;
static BOOL perhatikan;
static int bingkaiMT(void *alat, JariMT *j, int n, double t, int b) {
  int m = 0; double x = 0, y = 0;
  for (int i = 0; i < n; i++) if (j[i].keadaan >= 3 && j[i].keadaan <= 5) { m++; x += j[i].letak.x; y += j[i].letak.y; }
  NSPoint p = m ? NSMakePoint(x / m, y / m) : NSZeroPoint;
  dispatch_async(dispatch_get_main_queue(), ^{ if (perhatikan || m == 0) bingkaiTrackpad(1, m, p, t); });
  return 0;
}
static void pasangTrackpad(void) {
  void *h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY);
  CFArrayRef (*daftar)(void) = h ? dlsym(h, "MTDeviceCreateList") : NULL;
  void (*pasang)(void *, void *) = h ? dlsym(h, "MTRegisterContactFrameCallback") : NULL;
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
void pasangMasukan(void) {
  ditekan = [NSMutableIndexSet new];
  antrean = dispatch_queue_create("id.pribadi.androidpolos.perintah", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0));
  ambilJendela = simbol("__ZN16EmulatorQtWindow11getInstanceEv");
  antrekan = simbol("__ZN16EmulatorQtWindow14queueSkinEventE9SkinEvent");
  catat([NSString stringWithFormat:@"masukan: %@", antrekan && ambilJendela ? @"siap" : @"jalur emulator tidak ditemukan, perilaku bawaan dipakai"]);
  if (!antrekan || !ambilJendela) return;
  pasangTrackpad();
  [NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer *t) { pasangTrackpad(); }];  // Magic Trackpad bisa tersambung belakangan
  NSEventMask m = NSEventMaskKeyDown | NSEventMaskKeyUp | NSEventMaskFlagsChanged | NSEventMaskScrollWheel | NSEventMaskMagnify | NSEventMaskRotate | NSEventMaskSwipe
    | NSEventMaskSmartMagnify | NSEventMaskGesture | NSEventMaskRightMouseDown | NSEventMaskRightMouseUp | NSEventMaskRightMouseDragged | NSEventMaskLeftMouseDown;
  [NSEvent addLocalMonitorForEventsMatchingMask:m handler:^NSEvent *(NSEvent *e) {
    NSWindow *w = jendelaAndroid();
    BOOL milik = w && siap() && (e.window == w || (e.window == nil && w.keyWindow));
    perhatikan = w.keyWindow && diAndroid(e, w);
    if (!milik) return e;
    switch (e.type) {
      case NSEventTypeKeyDown: case NSEventTypeKeyUp: case NSEventTypeFlagsChanged: return w.keyWindow && tombol(e) ? nil : e;
      case NSEventTypeLeftMouseDown: if (tidur) { tidur = NO; perintah(@"input keyevent 224"); return nil; } return e;
      default: break;
    }
    if (!diAndroid(e, w) && !menggulir && !mencubit) return e;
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
      perhatikan = NO; lepasSemua(); gulirSelesai(); cubitSelesai();
    }];
  [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *t) { NSWindow *w = jendelaAndroid(); perhatikan = w.keyWindow && NSApp.active && diAndroid(nil, w); }];
}
