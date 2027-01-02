// Dimuat ke emulator Google lewat DYLD_INSERT_LIBRARIES (diizinkan oleh tanda tangan emulatornya).
// Menambahkan tombol merah, kuning, dan hijau pada jendela Android, serta nama Android Polos.
#import "masukan.h"
#import <objc/runtime.h>

static NSString *const Nama = @"Android Polos";
static const void *Tanda = &Tanda;
NSString *Serial = @"emulator-5554";

// Catatan singkat di ~/AndroidPolos/tombol.txt, untuk mencari sebab bila tombol tidak bekerja.
void catat(NSString *s) {
  NSString *sdk = NSProcessInfo.processInfo.environment[@"ANDROID_HOME"];
  if (!sdk) return;
  NSString *f = [sdk.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"tombol.txt"];
  NSString *b = [NSString stringWithFormat:@"%@ %@\n", [NSDateFormatter localizedStringFromDate:NSDate.date dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterMediumStyle], s];
  NSData *d = [b dataUsingEncoding:NSUTF8StringEncoding];
  NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:f];
  if (!h || [h seekToEndOfFile] > 200000) { [d writeToFile:f atomically:YES]; return; }
  [h writeData:d]; [h closeFile];
}

static BOOL milikAndroid(NSWindow *w) {
  if (objc_getAssociatedObject(w, Tanda)) return YES;
  if (![w.title hasPrefix:@"Android Emulator - "] || !(w.styleMask & NSWindowStyleMaskTitled)) return NO;
  NSString *port = [w.title componentsSeparatedByString:@":"].lastObject;
  if (port.integerValue > 0) Serial = [@"emulator-" stringByAppendingString:port];
  catat([NSString stringWithFormat:@"jendela ditemukan, %@, %@", Serial, NSProcessInfo.processInfo.operatingSystemVersionString]);
  objc_setAssociatedObject(w, Tanda, @YES, OBJC_ASSOCIATION_RETAIN);
  // Ikon Dock: milik Android Polos, bukan emulator. Diulang karena emulator memasang ikonnya sendiri saat mulai.
  NSImage *ikon = [[NSImage alloc] initWithContentsOfFile:[NSProcessInfo.processInfo.environment[@"ANDROID_HOME"].stringByDeletingLastPathComponent stringByAppendingPathComponent:@"ikon.icns"]];
  if (ikon) for (NSNumber *t in @[ @0, @3, @10 ])
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ NSApp.applicationIconImage = ikon; });
  return YES;
}

NSWindow *jendelaAndroid(void) {
  static __weak NSWindow *j;
  if (!j || !objc_getAssociatedObject(j, Tanda)) for (NSWindow *w in NSApp.windows) if (milikAndroid(w)) j = w;
  return j;
}

static const NSWindowStyleMask Perlu = NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;

// Panel tombol milik emulator adalah jendela terpisah di luar jendela Android. Panel itu dibuat tak terlihat,
// dan tombolnya dipindahkan ke baris judul. Klik di sana diteruskan ke tombol asli pada panel.
static NSWindow *panel(void) {
  for (NSWindow *p in NSApp.windows)
    if (!milikAndroid(p) && !p.title.length && [p.className isEqualToString:@"QNSPanel"] && p.frame.size.width < 90 && p.frame.size.height > 400) return p;
  return nil;
}

// Pemberitahuan kecil di pojok jendela. Diklik untuk menampilkan berkasnya di Finder.
@interface Kabar : NSPanel
@property(copy) NSString *berkas;
@end
@implementation Kabar
- (void)mouseDown:(NSEvent *)e { if (self.berkas) [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[ [NSURL fileURLWithPath:self.berkas] ]]; [self tutup]; }
- (void)tutup { [self.parentWindow removeChildWindow:self]; [self orderOut:nil]; }
@end
static void kabari(NSString *teks, NSString *berkas) {
  static Kabar *k; [k tutup];
  NSWindow *w = jendelaAndroid(); if (!w) return;
  NSTextField *l = [NSTextField labelWithString:teks]; l.textColor = NSColor.whiteColor; l.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium]; [l sizeToFit];
  NSRect f = NSMakeRect(NSMaxX(w.frame) - l.frame.size.width - 52, NSMinY(w.frame) + 24, l.frame.size.width + 28, 34);
  k = [[Kabar alloc] initWithContentRect:f styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
  k.releasedWhenClosed = NO; k.opaque = NO; k.backgroundColor = NSColor.clearColor; k.hasShadow = YES; k.berkas = berkas;
  NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, f.size.width, 34)]; v.wantsLayer = YES; v.layer.cornerRadius = 17; v.layer.backgroundColor = [NSColor colorWithWhite:0.1 alpha:0.9].CGColor;
  l.frameOrigin = NSMakePoint(14, 9); [v addSubview:l]; k.contentView = v;
  [w addChildWindow:k ordered:NSWindowAbove];
  Kabar *ini = k;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [ini tutup]; });
}
// Menjalankan adb di latar; keluarannya ditulis ke berkas bila diminta.
static void adb(NSArray *a, NSString *berkas, void (^selesai)(BOOL)) {
  NSString *p = [NSProcessInfo.processInfo.environment[@"ANDROID_HOME"] stringByAppendingPathComponent:@"platform-tools/adb"];
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
    NSTask *t = [NSTask new]; NSMutableDictionary *e = NSProcessInfo.processInfo.environment.mutableCopy; [e removeObjectForKey:@"DYLD_INSERT_LIBRARIES"];
    t.executableURL = [NSURL fileURLWithPath:p ?: @"/nonexistent"]; t.arguments = [@[ @"-s", Serial ] arrayByAddingObjectsFromArray:a]; t.environment = e;
    if (berkas) [NSFileManager.defaultManager createFileAtPath:berkas contents:nil attributes:nil];
    t.standardInput = NSFileHandle.fileHandleWithNullDevice; t.standardError = NSFileHandle.fileHandleWithNullDevice;
    t.standardOutput = berkas ? [NSFileHandle fileHandleForWritingAtPath:berkas] : NSFileHandle.fileHandleWithNullDevice;
    NSDate *m = NSDate.date; BOOL ok = [t launchAndReturnError:nil];
    while (ok && t.running && -m.timeIntervalSinceNow < 60) usleep(20000);
    if (ok && t.running) { [t terminate]; ok = NO; } else if (ok) ok = t.terminationStatus == 0;
    dispatch_async(dispatch_get_main_queue(), ^{ selesai(ok); });
  });
}
static NSString *daftarJendela(void) {
  NSMutableString *s = [NSMutableString stringWithFormat:@"modal='%@'", NSApp.modalWindow.title ?: @"-"];
  for (NSWindow *x in NSApp.windows) if (x.visible) [s appendFormat:@" ['%@' %@ %@]", x.title, x.className, NSStringFromRect(x.frame)];
  return s;
}
static BOOL tampak(NSString *judul) { for (NSWindow *x in NSApp.windows) if (x.visible && [x.title localizedCaseInsensitiveContainsString:judul]) return YES; return NO; }
// Jendela panel milik emulator, untuk memanggil fungsinya langsung tanpa klik tiruan.
static void *panelEmulator(void) {
  void *(*jendela)(void) = simbol("__ZN16EmulatorQtWindow11getInstanceEv"); void *(*alat)(void *) = simbol("__ZNK16EmulatorQtWindow10toolWindowEv");
  void *j = jendela ? jendela() : NULL; return j && alat ? alat(j) : NULL;
}

@interface TombolAndroid : NSTitlebarAccessoryViewController
@end
@implementation TombolAndroid
- (void)loadView {
  // gambar, keterangan, letak tombol asli pada panel (jarak dari atas, panel setinggi 506), kode tombol Android
  NSArray *daftar = @[
    @[ @"arrowtriangle.backward", @"Kembali", @346.5, @4 ], @[ @"circle", @"Beranda", @390.5, @3 ], @[ @"square", @"Aplikasi terakhir", @434.5, @187 ],
    @[ @"speaker.minus", @"Kecilkan suara", @126, @25 ], @[ @"speaker.plus", @"Besarkan suara", @82, @24 ], @[ @"rotate.left", @"Putar layar", @259, @0 ],
    @[ @"camera.viewfinder", @"Tangkapan layar", @171, @0 ],
    @[ @"mappin.and.ellipse", @"Lokasi", @0, @0 ], @[ @"power", @"Tombol daya", @38.5, @26 ], @[ @"ellipsis", @"Lainnya", @478.5, @0 ], @[ @"line.3.horizontal", @"Menu", @0, @0 ],
  ];
  const CGFloat l = 27, t = 28;
  NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, l * daftar.count + 8, t)];
  for (NSUInteger i = 0; i < daftar.count; i++) {
    NSArray *d = daftar[i];
    NSImage *g = [NSImage imageWithSystemSymbolName:d[0] accessibilityDescription:d[1]];
    NSButton *b = g ? [NSButton buttonWithImage:g target:self action:@selector(tekan:)] : [NSButton buttonWithTitle:[d[1] substringToIndex:1] target:self action:@selector(tekan:)];
    b.frame = NSMakeRect(l * i, 0, l, t);
    b.autoresizingMask = NSViewMinYMargin | NSViewMaxYMargin;
    b.bordered = NO; b.refusesFirstResponder = YES; b.toolTip = d[1]; b.tag = (NSInteger)([d[2] doubleValue] * 10); b.identifier = [d[3] stringValue];
    b.contentTintColor = NSColor.secondaryLabelColor;
    [v addSubview:b];
  }
  self.view = v;
}
- (void)tekan:(NSButton *)b {
  NSInteger kode = b.identifier.integerValue;
  int langsung = kode == 4 ? 158 : kode == 3 ? 102 : kode == 187 ? 580 : kode == 25 ? 114 : kode == 24 ? 115 : kode == 26 ? 116 : 0;
  if ([b.toolTip isEqual:@"Putar layar"]) { [self putar:b]; return; }
  if ([b.toolTip isEqual:@"Tangkapan layar"]) { [self tangkap]; return; }
  if ([b.toolTip isEqual:@"Lainnya"]) { [self lainnya:b]; return; }
  if ([b.toolTip isEqual:@"Menu"]) { [self bukaMenu:b]; return; }
  if ([b.toolTip isEqual:@"Lokasi"]) {
    [NSDistributedNotificationCenter.defaultCenter postNotificationName:@"id.pribadi.androidpolos.lokasi" object:nil userInfo:nil deliverImmediately:YES]; return;
  }
  if (langsung && ketuk(langsung)) { catat([b.toolTip stringByAppendingString:@": dikirim langsung"]); [jendelaAndroid() makeKeyWindow]; return; }
  NSString *adb = [NSProcessInfo.processInfo.environment[@"ANDROID_HOME"] stringByAppendingPathComponent:@"platform-tools/adb"];
  if (!kode || !adb || ![NSFileManager.defaultManager isExecutableFileAtPath:adb]) { [self lewatPanel:b]; return; }
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
    NSTask *t = [NSTask new]; NSPipe *p = [NSPipe pipe];
    t.executableURL = [NSURL fileURLWithPath:adb];
    t.arguments = @[ @"-s", Serial, @"shell", @"input", @"keyevent", @(kode).stringValue ];
    NSMutableDictionary *e = NSProcessInfo.processInfo.environment.mutableCopy;
    [e removeObjectForKey:@"DYLD_INSERT_LIBRARIES"]; t.environment = e;
    t.standardOutput = p; t.standardError = p;
    NSDate *mulai = NSDate.date; NSError *g = nil; BOOL ok = [t launchAndReturnError:&g];
    while (ok && t.running && -mulai.timeIntervalSinceNow < 4) usleep(10000);
    if (ok && t.running) { [t terminate]; ok = NO; }
    else if (ok) ok = t.terminationStatus == 0;
    NSString *k = ok ? @"" : g ? g.localizedDescription : [[NSString alloc] initWithData:p.fileHandleForReading.availableData encoding:NSUTF8StringEncoding];
    catat([NSString stringWithFormat:@"%@: adb %@ dalam %.2f detik %@", b.toolTip, ok ? @"berhasil" : @"gagal", -mulai.timeIntervalSinceNow, k ?: @""]);
    if (!ok) dispatch_async(dispatch_get_main_queue(), ^{ [self lewatPanel:b]; });
  });
}
// Menu yang sama dengan ikon di baris menu Mac, karena ikon itu bisa tersembunyi bila baris menunya penuh.
- (void)bukaMenu:(NSButton *)b {
  NSMenu *m = [NSMenu new];
  for (NSString *n in @[ @"Get Update", @"Nyalakan Ulang Android", @"Kecepatan Gulir", @"Daftar Pintasan dan Gestur", @"Pengaturan Trackpad", @"Buat Laporan Masalah" ]) {
    NSMenuItem *i = [m addItemWithTitle:n action:@selector(pilihMenu:) keyEquivalent:@""]; i.target = self;
    if (![n isEqual:@"Kecepatan Gulir"]) continue;
    i.action = nil; i.submenu = [NSMenu new];
    NSString *f = [NSProcessInfo.processInfo.environment[@"ANDROID_HOME"].stringByDeletingLastPathComponent stringByAppendingPathComponent:@"gulir.txt"];
    NSString *k = (f ? [NSString stringWithContentsOfFile:f encoding:NSUTF8StringEncoding error:nil] : nil) ?: @"1.3";
    for (NSArray *p in @[ @[ @"Pelan", @"0.8" ], @[ @"Normal", @"1.3" ], @[ @"Cepat", @"2" ], @[ @"Sangat Cepat", @"3" ] ]) {
      NSMenuItem *j = [i.submenu addItemWithTitle:p[0] action:@selector(pilihMenu:) keyEquivalent:@""]; j.target = self; j.representedObject = p[1]; j.state = [k isEqual:p[1]] ? NSControlStateValueOn : NSControlStateValueOff;
    }
  }
  [m popUpMenuPositioningItem:nil atLocation:NSMakePoint(0, -4) inView:b];
}
- (void)pilihMenu:(NSMenuItem *)i {
  if (i.representedObject) { [(NSString *)i.representedObject writeToFile:[NSProcessInfo.processInfo.environment[@"ANDROID_HOME"].stringByDeletingLastPathComponent stringByAppendingPathComponent:@"gulir.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; return; }
  [NSDistributedNotificationCenter.defaultCenter postNotificationName:@"id.pribadi.androidpolos.menu" object:i.title userInfo:nil deliverImmediately:YES];
}
- (void)putar:(NSButton *)b {
  NSWindow *w = jendelaAndroid(); BOOL tegak = NSHeight(w.contentView.frame) > NSWidth(w.contentView.frame);
  perintah(@"settings put system accelerometer_rotation 1");  // tanpa putar otomatis, Android tidak ikut berputar
  BOOL (^berputar)(void) = ^{ return (BOOL)((NSHeight(w.contentView.frame) > NSWidth(w.contentView.frame)) != tegak); };
  void (*f)(void *) = simbol("__ZN10ToolWindow29on_prev_layout_button_clickedEv"); void *p = panelEmulator();
  if (f && p) f(p);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
    if (berputar()) { catat(@"Putar layar: berhasil"); return; }
    catat([@"Putar layar: jalur langsung tidak berputar, memakai konsol. " stringByAppendingString:daftarJendela()]);
    adb(@[ @"emu", @"rotate" ], nil, ^(BOOL ok) {
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ catat([NSString stringWithFormat:@"Putar layar: konsol ok=%d berputar=%d", ok, berputar()]); });
    });
  });
}
- (void)tangkap {
  NSString *f = [NSSearchPathForDirectoriesInDomains(NSPicturesDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"Android Polos"];
  [NSFileManager.defaultManager createDirectoryAtPath:f withIntermediateDirectories:YES attributes:nil error:nil];
  NSDateFormatter *t = [NSDateFormatter new]; t.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; t.dateFormat = @"yyyy-MM-dd HH.mm.ss";
  f = [f stringByAppendingPathComponent:[NSString stringWithFormat:@"Android %@.png", [t stringFromDate:NSDate.date]]];
  adb(@[ @"exec-out", @"screencap", @"-p" ], f, ^(BOOL ok) {
    NSImage *g = ok ? [[NSImage alloc] initWithContentsOfFile:f] : nil;
    catat([NSString stringWithFormat:@"Tangkapan layar: %@", g ? f : @"gagal"]);
    if (!g) { [NSFileManager.defaultManager removeItemAtPath:f error:nil]; kabari(@"Tangkapan layar gagal. Tunggu sampai Android selesai menyala.", nil); return; }
    [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard writeObjects:@[ g ]];
    kabari(@"Tersimpan di Pictures dan disalin. Klik untuk membuka.", f);
  });
}
- (void)lainnya:(NSButton *)b {
  void *p = panelEmulator(); void (*f)(void *) = simbol("__ZN10ToolWindow22on_more_button_clickedEv"); void (*g)(void *, int) = simbol("__ZN10ToolWindow25showOrRaiseExtendedWindowE18ExtendedWindowPane");
  if (!p || !g) { [self lewatPanel:b]; return; }
  if (f && !tampak(@"Extended")) f(p);
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 700 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
    if (!tampak(@"Extended")) g(p, 0);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 700 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
      for (NSWindow *x in NSApp.windows) if (x.visible && [x.title localizedCaseInsensitiveContainsString:@"Extended"]) {
        NSRect l = (jendelaAndroid().screen ?: NSScreen.mainScreen).visibleFrame;  // jangan sampai terbuka di luar layar
        if (!NSContainsRect(l, x.frame)) [x setFrameOrigin:NSMakePoint(NSMidX(l) - x.frame.size.width / 2, NSMidY(l) - x.frame.size.height / 2)];
        [x makeKeyAndOrderFront:nil];
      }
      catat([NSString stringWithFormat:@"Lainnya: terbuka=%d %@", tampak(@"Extended"), daftarJendela()]);
    });
  });
}
// Cadangan: menekan tombol asli pada panel yang tak terlihat.
- (void)lewatPanel:(NSButton *)b {
  NSWindow *p = panel(), *w = nil;
  for (NSWindow *x in NSApp.windows) if (milikAndroid(x)) w = x;
  catat([NSString stringWithFormat:@"%@: panel %@ tampak=%d, jendela %@ kunci=%d aktif=%d", b.toolTip, p ? NSStringFromRect(p.frame) : @"TIDAK ADA", p.visible,
         NSStringFromRect(w.frame), w.keyWindow, NSApp.active]);
  if (!p) return;
  if (!p.visible) [p orderFront:nil];
  NSSize u = p.frame.size;
  NSPoint o = NSMakePoint(u.width / 2, u.height - b.tag / 10.0 * u.height / 506);
  p.ignoresMouseEvents = NO;
  for (NSNumber *j in @[ @(NSEventTypeLeftMouseDown), @(NSEventTypeLeftMouseUp) ])
    [p sendEvent:[NSEvent mouseEventWithType:j.unsignedIntegerValue location:o modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
                                windowNumber:p.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1]];
  p.ignoresMouseEvents = YES;
  if (b.tag != 4785) [w makeKeyWindow];  // supaya keyboard tetap mengarah ke Android
}
@end

static void pindahkanTombol(NSWindow *w) {
  NSWindow *p = panel();
  if (!p) return;
  BOOL ada = NO;
  for (NSTitlebarAccessoryViewController *c in w.titlebarAccessoryViewControllers) if ([c isKindOfClass:TombolAndroid.class]) ada = YES;
  if (!ada) {
    TombolAndroid *c = [TombolAndroid new];
    c.layoutAttribute = NSLayoutAttributeRight;
    [w addTitlebarAccessoryViewController:c];
  }
  if (p.alphaValue > 0) p.alphaValue = 0;
  if (!p.ignoresMouseEvents) p.ignoresMouseEvents = YES;
}

static void rapikan(NSWindow *w) {
  if (!milikAndroid(w) || w.miniaturized) return;
  BOOL penuh = (w.styleMask & NSWindowStyleMaskFullScreen) != 0;
  NSTitlebarSeparatorStyle garis = penuh ? NSTitlebarSeparatorStyleNone : NSTitlebarSeparatorStyleAutomatic;
  if (w.titlebarSeparatorStyle != garis) w.titlebarSeparatorStyle = garis;
  if (!penuh) pindahkanTombol(w);
  else if (panel().alphaValue > 0) panel().alphaValue = 0;
  if (![w.title isEqualToString:Nama]) w.title = Nama;
  if (penuh) {  // Android punya perbandingan layar tetap, jadi sisa ruangnya dibagi rata
    NSRect l = w.screen.frame, f = w.frame;
    NSPoint o = NSMakePoint(NSMinX(l) + floor((l.size.width - f.size.width) / 2), NSMinY(l) + floor((l.size.height - f.size.height) / 2));
    if (w.screen && (fabs(o.x - f.origin.x) > 1 || fabs(o.y - f.origin.y) > 1)) [w setFrameOrigin:o];
    return;
  }
  if ((w.styleMask & Perlu) != Perlu) w.styleMask |= Perlu;
  if (!(w.collectionBehavior & NSWindowCollectionBehaviorFullScreenPrimary))
    w.collectionBehavior = (w.collectionBehavior & ~(NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorFullScreenNone))
      | NSWindowCollectionBehaviorFullScreenPrimary;
  for (NSWindowButton b = NSWindowCloseButton; b <= NSWindowZoomButton; b++) {
    NSButton *t = [w standardWindowButton:b];
    if (t.hidden) t.hidden = NO;
    if (!t.enabled) t.enabled = YES;
    if (t.alphaValue < 1) t.alphaValue = 1;
  }
}

// Setelah jendela kembali dari Dock atau layar penuh, tombolnya tidak ikut digambar. Gayanya dipasang ulang supaya muncul lagi.
static void pasangUlang(NSWindow *w) {
  if (!milikAndroid(w) || w.miniaturized || (w.styleMask & NSWindowStyleMaskFullScreen)) return;
  w.styleMask &= ~Perlu;
  w.styleMask |= Perlu;
  rapikan(w);
}

__attribute__((constructor)) static void mulai(void) {
  @autoreleasepool {
    if (![NSProcessInfo.processInfo.processName hasPrefix:@"qemu-system"]) return;
    NSMutableDictionary *info = (NSMutableDictionary *)NSBundle.mainBundle.infoDictionary;
    if ([info isKindOfClass:NSMutableDictionary.class]) info[@"CFBundleName"] = Nama;
    for (NSNotificationName n in @[ NSWindowDidUpdateNotification, NSWindowDidBecomeKeyNotification, NSWindowDidExposeNotification ])
      [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *k) {
        if ([k.object isKindOfClass:NSWindow.class] && NSThread.isMainThread) rapikan(k.object);
      }];
    for (NSNotificationName n in @[ NSWindowDidDeminiaturizeNotification, NSWindowDidExitFullScreenNotification ])
      [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *k) {
        NSWindow *w = k.object;
        for (NSNumber *t in @[ @0.1, @0.8 ])
          dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ pasangUlang(w); });
      }];
    // Emulator kadang mengembalikan gaya jendelanya tanpa pemberitahuan.
    dispatch_async(dispatch_get_main_queue(), ^{
      pasangMasukan();
      NSTimer *t = [NSTimer timerWithTimeInterval:1 repeats:YES block:^(NSTimer *t) { for (NSWindow *w in NSApp.windows) rapikan(w); }];
      t.tolerance = 0.5;
      [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
    });
  }
}
