// Jendela tiruan dengan susunan yang sama seperti emulator, untuk menguji jendela.m di versi macOS mana pun.
#import <AppKit/AppKit.h>
@interface QNSWindow : NSWindow
@end
@implementation QNSWindow
@end
@interface QNSPanel : NSPanel
@end
@implementation QNSPanel
- (void)sendEvent:(NSEvent *)e { if (e.type == NSEventTypeLeftMouseDown) fprintf(stderr, "PANEL menerima sendEvent\n"); [super sendEvent:e]; }
@end
@interface Isi : NSView
@end
@implementation Isi
- (void)mouseDown:(NSEvent *)e { fprintf(stderr, "ISI mouseDown y=%.0f\n", 506 - e.locationInWindow.y); }
- (void)mouseUp:(NSEvent *)e { fprintf(stderr, "ISI mouseUp\n"); }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
@end
int main(void) {
  @autoreleasepool {
    NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular;
    NSWindow *w = [[QNSWindow alloc] initWithContentRect:NSMakeRect(100, 200, 1000, 600) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    w.title = @"Android Emulator - polos:5554"; [w makeKeyAndOrderFront:nil];
    NSPanel *p = [[QNSPanel alloc] initWithContentRect:NSMakeRect(1100, 300, 54, 506) styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    p.hidesOnDeactivate = NO; p.contentView = [Isi new]; [w addChildWindow:p ordered:NSWindowAbove]; [p orderFront:nil];
    [a activateIgnoringOtherApps:YES]; [a run];
  }
}
