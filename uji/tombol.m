// Hanya untuk pengujian: menjalankan perintah dari berkas <UJI_HASIL>/perintah pada jendela Android.
#import <AppKit/AppKit.h>
#import <execinfo.h>
#import <signal.h>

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
      if ([s hasPrefix:@"klik-"])
        for (NSTitlebarAccessoryViewController *c in w.titlebarAccessoryViewControllers)
          for (NSButton *b in c.view.subviews)
            if ([[b.toolTip stringByReplacingOccurrencesOfString:@" " withString:@""] isEqual:[s substringFromIndex:5]]) { fprintf(stderr, "UJI diklik %s\n", s.UTF8String); [b performClick:nil]; }
      if ([s isEqual:@"zoom"]) [w zoom:nil];
      if ([s isEqual:@"besar"]) [w setFrame:NSMakeRect(60, 100, 1440, 928) display:YES];
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ catat([@"setelah " stringByAppendingString:s]); });
    }];
    [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
  });
}
