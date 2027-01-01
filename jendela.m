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

static void rapikan(NSWindow *w) {
  if (!milikAndroid(w)) return;
  NSWindowStyleMask perlu = NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
  if ((w.styleMask & perlu) != perlu) w.styleMask |= perlu;
  if (!(w.collectionBehavior & NSWindowCollectionBehaviorFullScreenPrimary))
    w.collectionBehavior = (w.collectionBehavior & ~(NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorFullScreenNone))
      | NSWindowCollectionBehaviorFullScreenPrimary;
  for (NSWindowButton b = NSWindowCloseButton; b <= NSWindowZoomButton; b++) {
    NSButton *t = [w standardWindowButton:b];
    if (t.hidden) t.hidden = NO;
    if (!t.enabled) t.enabled = YES;
  }
  if (![w.title isEqualToString:Nama]) w.title = Nama;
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
  }
}
