// Dimuat ke emulator Google lewat DYLD_INSERT_LIBRARIES (diizinkan oleh tanda tangan emulatornya).
// Menambahkan tombol merah, kuning, dan hijau pada jendela Android, serta nama Android Polos.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>

static NSString *const Nama = @"Android Polos";
static const void *Tanda = &Tanda;

static BOOL milikAndroid(NSWindow *w) {
  if (objc_getAssociatedObject(w, Tanda)) return YES;
  if (![w.title hasPrefix:@"Android Emulator - "] || !(w.styleMask & NSWindowStyleMaskTitled)) return NO;
  objc_setAssociatedObject(w, Tanda, @YES, OBJC_ASSOCIATION_RETAIN);
  return YES;
}

static const NSWindowStyleMask Perlu = NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;

// Panel tombol di samping jendela disembunyikan selama layar penuh.
static void panel(BOOL sembunyi) {
  for (NSWindow *p in NSApp.windows) {
    if (milikAndroid(p) || !p.visible || p.title.length || ![p.className isEqualToString:@"QNSPanel"]) continue;
    if (p.frame.size.width > 90 || p.frame.size.height < 200) continue;
    if ((p.alphaValue < 0.5) != sembunyi) { p.alphaValue = sembunyi ? 0 : 1; p.ignoresMouseEvents = sembunyi; }
  }
}

static void rapikan(NSWindow *w) {
  if (!milikAndroid(w) || w.miniaturized) return;
  BOOL penuh = (w.styleMask & NSWindowStyleMaskFullScreen) != 0;
  panel(penuh);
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
      NSTimer *t = [NSTimer timerWithTimeInterval:1 repeats:YES block:^(NSTimer *t) { for (NSWindow *w in NSApp.windows) rapikan(w); }];
      t.tolerance = 0.5;
      [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
    });
  }
}
