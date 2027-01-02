// Hanya untuk pengujian: menjalankan perintah dari berkas <UJI_HASIL>/perintah pada jendela Android.
#import <AppKit/AppKit.h>
#import <execinfo.h>
#import <signal.h>
#import <Carbon/Carbon.h>
#import <dlfcn.h>

// Layanan ikon di mesin uji macOS 26 tidak menjawab dan membuat emulator macet, jadi gambar ikonnya dilewati.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
static OSStatus lewati(CGContextRef c, const CGRect *r, IconAlignmentType a, IconTransformType t, const RGBColor *w, PlotIconRefFlags f, IconRef i) { return noErr; }
__attribute__((used, section("__DATA,__interpose"))) static struct { const void *baru, *lama; } ganti = { (const void *)lewati, (const void *)PlotIconRefInContext };
#pragma clang diagnostic pop

static NSWindow *android(void) {
  for (NSWindow *w in NSApp.windows) if ([w.title isEqualToString:@"Android Polos"]) return w;
  return nil;
}
static void jatuh(int s) {
  void *b[60]; int n = backtrace(b, 60);
  fprintf(stderr, "UJI CRASH sinyal %d\n", s); backtrace_symbols_fd(b, n, 2); _exit(99);
}
static void catat(NSString *s) {
  NSWindow *w = android(); NSButton *m = [w standardWindowButton:NSWindowCloseButton];
  fprintf(stderr, "UJI %s: tombol ada=%d sembunyi=%d indukSembunyi=%d alfa=%.1f jendela=%d perilaku=%lu kunci=%d\n", s.UTF8String, m != nil, m.hidden,
          m.hiddenOrHasHiddenAncestor, m.alphaValue, m.window == w, (unsigned long)w.collectionBehavior, w.keyWindow);
  for (NSWindow *x in NSApp.windows)
    if (x.visible || x.miniaturized)
      fprintf(stderr, "UJI %s: '%s' %s isi=%s kecil=%d penuh=%d gaya=%lu alfa=%.0f\n", s.UTF8String, x.title.UTF8String, NSStringFromRect(x.frame).UTF8String,
              NSStringFromRect(x.contentView.frame).UTF8String, x.miniaturized, (x.styleMask & NSWindowStyleMaskFullScreen) != 0, (unsigned long)x.styleMask, x.alphaValue);
}
__attribute__((constructor)) static void mulai(void) {
  if (![NSProcessInfo.processInfo.processName hasPrefix:@"qemu-system"]) return;
  NSString *p = [NSProcessInfo.processInfo.environment[@"UJI_HASIL"] stringByAppendingString:@"/perintah"];
  dispatch_async(dispatch_get_main_queue(), ^{
    NSTimer *t = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
      NSString *s = [[NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
      if (!s.length) return;
      [NSFileManager.defaultManager removeItemAtPath:p error:nil];
      signal(SIGSEGV, jatuh); signal(SIGBUS, jatuh); signal(SIGABRT, jatuh); signal(SIGILL, jatuh); signal(SIGTRAP, jatuh);
      fprintf(stderr, "UJI perintah %s\n", s.UTF8String);
      NSWindow *w = android();
      if ([s isEqual:@"ok"]) for (NSWindow *x in NSApp.windows) if (x != w && x.visible && !x.title.length && x.frame.size.width > 300 && x.frame.size.width < 600) [x performClose:nil];
      if ([s isEqual:@"merah"]) [[w standardWindowButton:NSWindowCloseButton] performClick:nil];
      if ([s isEqual:@"kuning"]) [[w standardWindowButton:NSWindowMiniaturizeButton] performClick:nil];
      if ([s isEqual:@"kembali"]) { [NSApp activateIgnoringOtherApps:YES]; [w deminiaturize:nil]; }
      if ([s isEqual:@"hijau"]) [w toggleFullScreen:nil];
      if ([s hasPrefix:@"klik-"] && ![s isEqual:@"klik-layar"] && ![s isEqual:@"klik-kanan"])
        for (NSTitlebarAccessoryViewController *c in w.titlebarAccessoryViewControllers)
          for (NSButton *b in c.view.subviews)
            if ([[b.toolTip stringByReplacingOccurrencesOfString:@" " withString:@""] isEqual:[s substringFromIndex:5]]) { fprintf(stderr, "UJI diklik %s\n", s.UTF8String); [b performClick:nil]; }
      if ([s hasPrefix:@"mouse-"] || [s hasPrefix:@"asli-"]) {  // klik lewat antrean peristiwa aplikasi, atau klik mouse tingkat sistem
        BOOL asli = [s hasPrefix:@"asli-"]; NSString *n = [s substringFromIndex:asli ? 5 : 6];
        for (NSTitlebarAccessoryViewController *c in w.titlebarAccessoryViewControllers)
          for (NSButton *b in c.view.subviews) {
            if (![[b.toolTip stringByReplacingOccurrencesOfString:@" " withString:@""] isEqual:n]) continue;
            NSPoint o = [b convertPoint:NSMakePoint(NSMidX(b.bounds), NSMidY(b.bounds)) toView:nil], l = [b.window convertPointToScreen:o];
            NSView *kena = [b.window.contentView.superview hitTest:[b.window.contentView.superview convertPoint:o fromView:nil]];
            fprintf(stderr, "UJI %s di %s kena=%s\n", s.UTF8String, NSStringFromPoint(l).UTF8String, kena.className.UTF8String);
            CGPoint g = CGPointMake(l.x, NSMaxY(NSScreen.screens.firstObject.frame) - l.y);
            for (int i = 0; i < 3; i++)
              dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.1 + i * 0.12) * NSEC_PER_SEC)), dispatch_get_global_queue(0, 0), ^{
                if (asli) {
                  CGEventRef e = CGEventCreateMouseEvent(NULL, i == 0 ? kCGEventMouseMoved : i == 1 ? kCGEventLeftMouseDown : kCGEventLeftMouseUp, g, kCGMouseButtonLeft);
                  CGEventPost(kCGHIDEventTap, e); CFRelease(e);
                } else if (i) {
                  NSEvent *e = [NSEvent mouseEventWithType:i == 1 ? NSEventTypeLeftMouseDown : NSEventTypeLeftMouseUp location:o modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
                                              windowNumber:b.window.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1];
                  [NSApp postEvent:e atStart:NO];
                }
              });
          }
      }
      if ([s hasPrefix:@"kunci-"]) {  // kunci-<kode Mac>-<bendera>, mis. kunci-2-cs untuk Cmd+Shift+D; kunci-cmd untuk Cmd saja
        NSArray *b = [s componentsSeparatedByString:@"-"]; NSString *m = b.count > 2 ? b[2] : [b[1] isEqual:@"cmd"] ? @"c" : @"";
        CGEventFlags f = 0; NSMutableArray *urut = [NSMutableArray new];
        struct { NSString *h; CGEventFlags f; int k; } t[] = { {@"c", kCGEventFlagMaskCommand, 55}, {@"s", kCGEventFlagMaskShift, 56}, {@"t", kCGEventFlagMaskControl, 59}, {@"o", kCGEventFlagMaskAlternate, 58} };
        for (int i = 0; i < 4; i++) if ([m containsString:t[i].h]) { f |= t[i].f; [urut addObject:@[ @(t[i].k), @YES, @(f) ]]; }
        NSArray *lepas = urut.copy;
        if (![b[1] isEqual:@"cmd"]) { [urut addObject:@[ b[1], @YES, @(f) ]]; [urut addObject:@[ b[1], @NO, @(f) ]]; }
        for (NSArray *x in lepas.reverseObjectEnumerator) { for (int i = 0; i < 4; i++) if (t[i].k == [x[0] intValue]) f &= ~t[i].f; [urut addObject:@[ x[0], @NO, @(f) ]]; }
        [urut enumerateObjectsUsingBlock:^(NSArray *x, NSUInteger i, BOOL *stop) {
          dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.1 + i * 0.08) * NSEC_PER_SEC)), dispatch_get_global_queue(0, 0), ^{
            CGEventRef e = CGEventCreateKeyboardEvent(NULL, [x[0] intValue], [x[1] boolValue]); CGEventSetFlags(e, [x[2] unsignedLongLongValue]); CGEventPost(kCGHIDEventTap, e); CFRelease(e);
          });
        }];
      }
      if ([s isEqual:@"gulir"] || [s isEqual:@"gulir-jauh"]) {  // gulir trackpad sungguhan: mulai, bergerak, selesai
        NSPoint l = [w convertPointToScreen:NSMakePoint(NSMidX(w.contentView.frame), NSMidY(w.contentView.frame))]; CGPoint g = CGPointMake(l.x, NSMaxY(NSScreen.screens.firstObject.frame) - l.y);
        CGWarpMouseCursorPosition(g); int n = [s isEqual:@"gulir"] ? 10 : 60;
        for (int i = 0; i <= n; i++)
          dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.3 + i * 0.03) * NSEC_PER_SEC)), dispatch_get_global_queue(0, 0), ^{
            CGEventRef e = CGEventCreateScrollWheelEvent2(NULL, kCGScrollEventUnitPixel, 2, i == n ? 0 : -15, 0, 0);
            CGEventSetIntegerValueField(e, kCGScrollWheelEventIsContinuous, 1); CGEventSetIntegerValueField(e, kCGScrollWheelEventScrollPhase, i == 0 ? 1 : i == n ? 4 : 2);
            CGEventSetLocation(e, g); CGEventPost(kCGHIDEventTap, e); CFRelease(e);
          });
      }
      if ([s hasPrefix:@"jari-"]) {  // jari-bawah, jari-cepat, jari-tahan: dua jari dalam milimeter bersama peristiwa gulir macOS
        typedef struct { int id; double x, y; } J; void (*f)(int, const J *, int, double) = dlsym(RTLD_DEFAULT, "bingkaiJari");
        NSPoint l = [w convertPointToScreen:NSMakePoint(NSMidX(w.contentView.frame), NSMidY(w.contentView.frame))]; CGPoint g = CGPointMake(l.x, NSMaxY(NSScreen.screens.firstObject.frame) - l.y); CGWarpMouseCursorPosition(g);
        BOOL balik = [s hasSuffix:@"balik"]; BOOL cepat = [s hasSuffix:@"cepat"], diam = [s hasSuffix:@"tahan"]; int n = cepat ? 12 : 60; double langkah = diam ? 0 : cepat ? 2.5 : 0.5;  // mm per 10 ms
        void (^roda)(int, int) = ^(int fase, int d) { CGEventRef e = CGEventCreateScrollWheelEvent2(NULL, kCGScrollEventUnitPixel, 2, d, 0, 0); CGEventSetIntegerValueField(e, kCGScrollWheelEventIsContinuous, 1); CGEventSetIntegerValueField(e, kCGScrollWheelEventScrollPhase, fase); CGEventSetLocation(e, g); CGEventPost(kCGHIDEventTap, e); CFRelease(e); };
        for (int i = 0; i <= n; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.5 + i * 0.01) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
          J j[2] = { {1, 50, 60 - i * langkah}, {2, 70, 60 - i * langkah} }; f(9, j, i == n ? 0 : 2, 100 + i * 0.01);
          if (i == 0) roda(diam ? 128 : 1, 0); else if (i < n && !diam) roda(2, balik ? 8 : -8); else if (i == n) roda(diam ? 8 : 4, 0);
        });
      }
      if ([s isEqual:@"cubit"]) {
        void (*a)(NSRect, NSPoint) = dlsym(RTLD_DEFAULT, "cubitMulai"); void (*b)(NSRect, CGFloat) = dlsym(RTLD_DEFAULT, "cubitGerak"); void (*c)(void) = dlsym(RTLD_DEFAULT, "cubitSelesai");
        NSRect r = w.contentView.bounds; a(r, NSMakePoint(NSMidX(r), NSMidY(r)));
        for (int i = 0; i < 12; i++) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (i + 1) * 40 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ b(r, 0.06); if (i == 11) c(); });
      }
      if ([s hasPrefix:@"ukuran-"]) {  // memutar ukuran layar yang disimpan emulator, keadaan yang memicu sentuhan meleset
        void *(*cari)(const char *) = dlsym(RTLD_DEFAULT, "simbol"); char *(*a)(void) = cari ? cari("__ZN7android12MultiDisplay11getInstanceEv") : NULL; void (*f)(void *, int) = cari ? cari("__ZN7android12MultiDisplay15performRotationEi") : NULL;
        if (f && ![s hasSuffix:@"tukar"]) f(a(), [s substringFromIndex:7].intValue);
        char *n = a ? *(char **)(a() + 0x90) : NULL;
        if (n && [s hasSuffix:@"tukar"]) { uint32_t l = *(uint32_t *)(n + 0x30), t = *(uint32_t *)(n + 0x34); *(uint32_t *)(n + 0x30) = t; *(uint32_t *)(n + 0x34) = l; }
        if (n) fprintf(stderr, "UJI ukuran asli=%ux%u kini=%ux%u putar=%u\n", *(uint32_t *)(n + 0x30), *(uint32_t *)(n + 0x34), *(uint32_t *)(n + 0x28), *(uint32_t *)(n + 0x2c), *(uint32_t *)(n + 0x44));
      }
      if ([s hasPrefix:@"menu-"]) [NSDistributedNotificationCenter.defaultCenter postNotificationName:@"id.pribadi.androidpolos.menu" object:[[s substringFromIndex:5] stringByReplacingOccurrencesOfString:@"_" withString:@" "] userInfo:nil deliverImmediately:YES];
      if ([s isEqual:@"navigasi-2"]) { int *v = dlsym(RTLD_DEFAULT, "navigasi"); if (v) *v = 2; }
      if ([s hasPrefix:@"tiga-"]) {  // tiga-atas, tiga-bawah, tiga-kiri, tiga-kanan, tiga-ketuk
        void (*f)(int, int, NSPoint, double) = dlsym(RTLD_DEFAULT, "bingkaiTrackpad");
        CGFloat x = [s hasSuffix:@"kanan"] ? 0.02 : [s hasSuffix:@"kiri"] ? -0.02 : 0, y = [s hasSuffix:@"atas"] ? 0.02 : [s hasSuffix:@"bawah"] ? -0.02 : 0; double t0 = NSProcessInfo.processInfo.systemUptime;
        f(1, 1, NSMakePoint(0.4, 0.5), t0); f(1, 2, NSMakePoint(0.45, 0.5), t0 + 0.01); f(1, 3, NSMakePoint(0.5, 0.5), t0 + 0.02);
        for (int i = 1; i <= 12; i++) f(1, 3, NSMakePoint(0.5 + x * i, 0.5 + y * i), t0 + 0.02 + i * 0.01);
        f(1, 1, NSMakePoint(0.6, 0.5), t0 + 0.16); f(1, 0, NSZeroPoint, t0 + 0.17);
      }
      if ([s isEqual:@"klik-layar"] || [s isEqual:@"klik-kanan"]) {
        BOOL kanan = [s hasSuffix:@"kanan"]; NSPoint l = [w convertPointToScreen:NSMakePoint(NSWidth(w.contentView.frame) * 0.25, NSHeight(w.contentView.frame) * 0.75)]; CGPoint g = CGPointMake(l.x, NSMaxY(NSScreen.screens.firstObject.frame) - l.y);
        for (int i = 0; i < 3; i++)
          dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.1 + i * 0.12) * NSEC_PER_SEC)), dispatch_get_global_queue(0, 0), ^{
            CGEventRef e = CGEventCreateMouseEvent(NULL, i == 0 ? kCGEventMouseMoved : i == 1 ? (kanan ? kCGEventRightMouseDown : kCGEventLeftMouseDown) : (kanan ? kCGEventRightMouseUp : kCGEventLeftMouseUp), g, kanan ? kCGMouseButtonRight : kCGMouseButtonLeft);
            CGEventPost(kCGHIDEventTap, e); CFRelease(e);
          });
      }
      if ([s isEqual:@"sembunyikan-panel"]) for (NSWindow *x in NSApp.windows) if ([x.className isEqual:@"QNSPanel"] && x.frame.size.width < 90) [x orderOut:nil];
      if ([s isEqual:@"tepi"]) {  // kursor ke tepi atas, supaya baris judul muncul saat layar penuh
        CGFloat x = NSMidX(w.screen.frame);
        for (int i = 0; i < 20; i++)
          dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(i * 0.05 * NSEC_PER_SEC)), dispatch_get_global_queue(0, 0), ^{
            CGEventRef e = CGEventCreateMouseEvent(NULL, kCGEventMouseMoved, CGPointMake(x + i, i < 10 ? 10 - i : 0), kCGMouseButtonLeft);
            CGEventPost(kCGHIDEventTap, e); CFRelease(e);
          });
      }
      if ([s hasPrefix:@"titik-"]) {  // titik-25-25: klik pada persen lebar dan tinggi layar Android, dihitung dari kiri atas
        NSArray *b = [s componentsSeparatedByString:@"-"]; NSRect c = [w convertRectToScreen:w.contentView.frame];
        CGPoint g = CGPointMake(NSMinX(c) + NSWidth(c) * [b[1] doubleValue] / 100, NSMaxY(NSScreen.screens.firstObject.frame) - (NSMaxY(c) - NSHeight(c) * [b[2] doubleValue] / 100));
        NSPoint l = NSMakePoint(g.x, NSMaxY(NSScreen.screens.firstObject.frame) - g.y);
        NSInteger no = [NSWindow windowNumberAtPoint:l belowWindowWithWindowNumber:0]; NSWindow *k = [NSApp windowWithWindowNumber:no];
        fprintf(stderr, "UJI titik %s di %s jendela='%s' %s layar=%s isi=%s\n", s.UTF8String, NSStringFromPoint(l).UTF8String, k.title.UTF8String, k.className.UTF8String, NSStringFromRect(w.screen.visibleFrame).UTF8String, NSStringFromRect(c).UTF8String);
        for (NSView *v in w.contentView.subviews) fprintf(stderr, "UJI   anak %s %s\n", v.className.UTF8String, NSStringFromRect(v.frame).UTF8String);
        for (int i = 0; i < 3; i++)
          dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((0.1 + i * 0.12) * NSEC_PER_SEC)), dispatch_get_global_queue(0, 0), ^{
            CGEventRef e = CGEventCreateMouseEvent(NULL, i == 0 ? kCGEventMouseMoved : i == 1 ? kCGEventLeftMouseDown : kCGEventLeftMouseUp, g, kCGMouseButtonLeft); CGEventPost(kCGHIDEventTap, e); CFRelease(e);
          });
      }
      if ([s isEqual:@"zoom"]) [w zoom:nil];
      if ([s isEqual:@"besar"]) [w setFrame:NSMakeRect(60, 100, 1440, 928) display:YES];
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ catat([@"setelah " stringByAppendingString:s]); });
    }];
    [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
  });
}
