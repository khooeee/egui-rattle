#import "Window.h"

// Quitting closes the first window, so the app can still ask to save.
@interface EGApp : NSObject <NSApplicationDelegate>
@property (nonatomic, strong) EGSystem *system;
@end
@implementation EGApp
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)app {
    EGView *root = EGViewport(0);
    if (!root) return NSTerminateNow;
    [root requestClose];
    return NSTerminateCancel;
}
@end

void eg_present(uint32_t identifier, uint32_t light, uint32_t delay, uint32_t measuring) {
    EGView *view = EGViewport(identifier);
    // Skip at most one consecutive frame, even if the layout keeps changing.
    view.measuring = measuring && !view.measuring;
    NSAppearanceName name = light ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua;
    if (![view.window.appearance.name isEqual:name]) view.window.appearance = [NSAppearance appearanceNamed:name];
    if (delay == UINT32_MAX) return;
    // Animations run at up to 60 frames per second. The earliest wake wins.
    int64_t wait = MAX((int64_t)delay * NSEC_PER_MSEC, (int64_t)NSEC_PER_SEC/60);
    CFTimeInterval at = CACurrentMediaTime() + (double)wait/NSEC_PER_SEC;
    if (view.wakeAt && view.wakeAt <= at) return;
    view.wakeAt = at;
    __weak EGView *weakView = view;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, wait), dispatch_get_main_queue(), ^{
        EGView *strong = weakView;
        if (strong.wakeAt != at) return;
        strong.wakeAt = 0;
        strong.needsDisplay = YES;
    });
}

static void add(NSMenu *menu, NSString *title, SEL action, NSString *key, NSEventModifierFlags flags) {
    NSMenuItem *item = [menu addItemWithTitle:title action:action keyEquivalent:key];
    item.keyEquivalentModifierMask = NSEventModifierFlagCommand | flags;
}

static void menus(NSString *title) {
    NSMenu *bar = [NSMenu new], *app = [NSMenu new], *window = [[NSMenu alloc] initWithTitle:@"Window"];
    [bar addItemWithTitle:@"" action:nil keyEquivalent:@""].submenu = app;
    [bar addItemWithTitle:@"Window" action:nil keyEquivalent:@""].submenu = window;
    add(app, [@"Hide " stringByAppendingString:title], @selector(hide:), @"h", 0);
    add(app, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagOption);
    [app addItem:NSMenuItem.separatorItem];
    add(app, [@"Quit " stringByAppendingString:title], @selector(terminate:), @"q", 0);
    add(window, @"Close Window", @selector(performClose:), @"w", 0);
    add(window, @"Minimize", @selector(performMiniaturize:), @"m", 0);
    [window addItemWithTitle:@"Zoom" action:@selector(performZoom:) keyEquivalent:@""];
    add(window, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", NSEventModifierFlagControl);
    NSApp.mainMenu = bar;
    NSApp.windowsMenu = window;
}

int32_t eg_run(void *state, Frame frame, EGWindowOptions options) {
    @autoreleasepool {
        NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
        BOOL snapshot = args.count > 1 && [args[1] isEqual:@"--snapshot"];
        if (snapshot && (args.count != 3 || !args[2].length)) {
            fprintf(stderr, "Usage: gallery --snapshot output.png\n");
            return 2;
        }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSString *title = [[NSString alloc] initWithBytes:options.title length:options.title_length encoding:NSUTF8StringEncoding];
        if (!title.length) title = @"egui-rattle";
        // A snapshot always has the size that the app asked for.
        NSString *saved = snapshot ? nil : [[NSString alloc] initWithBytes:options.saved length:options.saved_length
                                                                  encoding:NSUTF8StringEncoding];
        menus(title);
        EGApp *delegate = [EGApp new];
        NSApp.delegate = delegate;
        delegate.system = [EGSystem new];
        if (!EGCreateWindow(0, options, title, saved, state, frame, snapshot ? args[2] : nil)) return 1;
        [NSApp activate];
        [NSApp run];
        EGCloseAll();
        NSApp.delegate = nil;
        return 0;
    }
}
