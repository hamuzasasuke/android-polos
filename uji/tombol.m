// Hanya untuk pengujian: menekan tombol jendela Android satu per satu dan mencatat hasilnya.
#import <AppKit/AppKit.h>

static NSWindow *android(void) {
  for (NSWindow *w in NSApp.windows) if ([w.title isEqualToString:@"Android Polos"]) return w;
  return nil;
}
static void catat(NSString *s) { fprintf(stderr, "UJI %s\n", s.UTF8String); }
static void keadaan(NSString *s) {
  NSWindow *w = android();
  catat([NSString stringWithFormat:@"%@: bingkai=%@ isi=%@ kecil=%d penuh=%d tampak=%d", s, NSStringFromRect(w.frame), NSStringFromRect(w.contentView.frame),
    w.isMiniaturized, (w.styleMask & NSWindowStyleMaskFullScreen) != 0, w.isVisible]);
}
static void potret(NSString *n) {
  NSString *d = NSProcessInfo.processInfo.environment[@"UJI_HASIL"];
  [[NSFileManager defaultManager] createFileAtPath:[d stringByAppendingFormat:@"/minta-%@", n] contents:nil attributes:nil];
}
static void nanti(double t, dispatch_block_t b) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * NSEC_PER_SEC)), dispatch_get_main_queue(), b); }

__attribute__((constructor)) static void mulai(void) {
  if (![NSProcessInfo.processInfo.processName hasPrefix:@"qemu-system"]) return;
  double a = [NSProcessInfo.processInfo.environment[@"UJI_MULAI"] doubleValue];
  nanti(a, ^{
    catat([NSString stringWithFormat:@"layar=%@ menu=%@", NSStringFromRect(NSScreen.mainScreen.visibleFrame), NSApp.mainMenu.itemArray.firstObject.title]);
    for (NSWindow *w in NSApp.windows) catat([NSString stringWithFormat:@"jendela '%@' %@ tampak=%d gaya=%lu", w.title, NSStringFromRect(w.frame), w.isVisible, (unsigned long)w.styleMask]);
    for (int i = 0; i < 3; i++) { NSButton *b = [android() standardWindowButton:i]; catat([NSString stringWithFormat:@"tombol %d ada=%d aktif=%d tersembunyi=%d", i, b != nil, b.enabled, b.hidden]); }
    keadaan(@"awal"); potret(@"1-awal");
  });
  nanti(a + 8, ^{ [[android() standardWindowButton:NSWindowMiniaturizeButton] performClick:nil]; });
  nanti(a + 12, ^{ keadaan(@"kuning"); potret(@"2-kuning"); });
  nanti(a + 18, ^{ [android() deminiaturize:nil]; });
  nanti(a + 22, ^{ keadaan(@"kembali"); [android() toggleFullScreen:nil]; });
  nanti(a + 30, ^{ keadaan(@"hijau"); potret(@"3-hijau"); });
  nanti(a + 38, ^{ [android() toggleFullScreen:nil]; });
  nanti(a + 46, ^{ keadaan(@"keluar layar penuh"); potret(@"4-normal"); });
  nanti(a + 54, ^{ catat(@"menekan merah"); [[android() standardWindowButton:NSWindowCloseButton] performClick:nil]; });
  nanti(a + 58, ^{ potret(@"5-merah"); });
}
