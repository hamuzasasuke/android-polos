// Mengembalikan tombol merah, kuning, hijau pada jendela Android Emulator.
// Dimuat ke proses emulator lewat DYLD_INSERT_LIBRARIES, yang memang diizinkan oleh tanda tangan Google.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>

static NSWindow *jendelaUtama(void) {
  for (NSWindow *w in NSApp.windows)
    if ([w.title hasPrefix:@"Android Emulator - "]) return w;
  return nil;
}

static void rapikan(NSWindow *w) {
  if (![w.title hasPrefix:@"Android Emulator - "] || (w.styleMask & NSWindowStyleMaskFullScreen)) return;
  NSWindowStyleMask perlu = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
  if ((w.styleMask & perlu) != perlu) w.styleMask |= perlu;
  for (NSNumber *n in @[@(NSWindowCloseButton), @(NSWindowMiniaturizeButton), @(NSWindowZoomButton)]) {
    NSButton *b = [w standardWindowButton:n.unsignedIntegerValue];
    if (b.hidden) b.hidden = NO;
    if (!b.enabled) b.enabled = YES;
  }
  // Layar penuh bawaan macOS dimatikan, karena emulator mengatur sendiri perbandingan layarnya.
  NSWindowCollectionBehavior c = w.collectionBehavior & ~(NSWindowCollectionBehaviorFullScreenPrimary | NSWindowCollectionBehaviorFullScreenAuxiliary);
  c |= NSWindowCollectionBehaviorFullScreenNone;
  if (w.collectionBehavior != c) w.collectionBehavior = c;
}

// Zoom bawaan membuat emulator crash, jadi tombol hijau mengatur ukuran jendela sendiri:
// sebesar mungkin dengan perbandingan layar tetap, dan kembali ke ukuran semula bila ditekan lagi.
static NSRect semula;
static NSRect ukuranBesar(NSWindow *w) {
  const CGFloat panel = 58;  // tempat untuk panel tombol di sisi kanan
  NSRect v = (w.screen ?: NSScreen.mainScreen).visibleFrame, isi = [w contentRectForFrameRect:w.frame];
  CGFloat judul = w.frame.size.height - isi.size.height, rasio = isi.size.width / MAX(1, isi.size.height);
  CGFloat l = MIN(v.size.width - panel, (v.size.height - judul) * rasio), t = l / rasio + judul;
  return NSIntegralRect(NSMakeRect(v.origin.x + (v.size.width - panel - l) / 2, NSMaxY(v) - t, l, t));
}
static void (*zoomAsli)(id, SEL, id);
static void zoomKami(NSWindow *w, SEL c, id pengirim) {
  if (![w.title hasPrefix:@"Android Emulator - "]) { zoomAsli(w, c, pengirim); return; }
  NSRect besar = ukuranBesar(w);
  BOOL sudah = fabs(w.frame.size.width - besar.size.width) < 12 && fabs(w.frame.size.height - besar.size.height) < 12;
  if (sudah && semula.size.width > 0) { [w setFrame:semula display:YES]; return; }
  semula = w.frame;
  [w setFrame:besar display:YES];
}
static void pasangZoom(void) {
  Class k = NSClassFromString(@"QNSWindow");
  Method m = class_getInstanceMethod(k, @selector(zoom:));
  if (!m) return;
  zoomAsli = (void (*)(id, SEL, id))method_getImplementation(m);
  class_replaceMethod(k, @selector(zoom:), (IMP)zoomKami, method_getTypeEncoding(m));
}

// Hanya untuk pengujian otomatis: menekan tombol jendela sesuai isi berkas perintah.
static void dengarkanUji(NSString *dir) {
  [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
    NSString *p = [dir stringByAppendingPathComponent:@"perintah"];
    NSString *s = [[NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!s.length) return;
    [NSFileManager.defaultManager removeItemAtPath:p error:nil];
    NSWindow *w = jendelaUtama();
    if ([s isEqual:@"merah"]) [[w standardWindowButton:NSWindowCloseButton] performClick:nil];
    if ([s isEqual:@"kuning"]) [[w standardWindowButton:NSWindowMiniaturizeButton] performClick:nil];
    if ([s isEqual:@"kembali"]) [w deminiaturize:nil];
    if ([s isEqual:@"ok"]) for (NSWindow *x in NSApp.windows) if (x != w && x.visible && x.frame.size.width > 200) [x performClose:nil];
    if ([s isEqual:@"hijau"]) [[w standardWindowButton:NSWindowZoomButton] performClick:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
      NSMutableString *o = [NSMutableString stringWithFormat:@"%@: ", s];
      for (NSWindow *x in NSApp.windows)
        if (x.visible || x.miniaturized)
          [o appendFormat:@"[%@ '%@' %@ mini=%d zoom=%d penuh=%d gaya=%lu] ", x.className, x.title, NSStringFromRect(x.frame), x.miniaturized, x.zoomed,
                          (x.styleMask & NSWindowStyleMaskFullScreen) != 0, (unsigned long)x.styleMask];
      [o writeToFile:[dir stringByAppendingPathComponent:@"jawaban"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    });
  }];
}

__attribute__((constructor)) static void mulai(void) {
  unsetenv("DYLD_INSERT_LIBRARIES");  // jangan menurun ke proses anak
  if (strncmp(getprogname(), "qemu-system", 11) != 0) {
    // Peluncur emulator menjalankan qemu dengan exec, jadi variabelnya harus diteruskan.
    const char *d = getenv("ANDROIDPOLOS_JENDELA");
    if (d && strcmp(getprogname(), "emulator") == 0) setenv("DYLD_INSERT_LIBRARIES", d, 1);
    return;
  }
  dispatch_async(dispatch_get_main_queue(), ^{
    pasangZoom();
    for (NSNotificationName n in @[NSWindowDidUpdateNotification, NSWindowDidBecomeKeyNotification, NSWindowDidBecomeMainNotification, NSWindowDidDeminiaturizeNotification, NSWindowDidChangeOcclusionStateNotification])
      [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:nil usingBlock:^(NSNotification *x) { rapikan(x.object); }];
    const char *u = getenv("ANDROIDPOLOS_UJI");
    if (u) dengarkanUji(@(u));
  });
}
