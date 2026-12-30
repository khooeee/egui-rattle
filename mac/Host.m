#import "Window.h"

// All views and callbacks live on the AppKit main thread. The root owns the
// event loop. Closing a child only drops that viewport's input state.
static NSMutableDictionary<NSNumber *, NSWindow *> *windows;

EGView *EGViewport(uint32_t identifier) {
    return (EGView *)windows[@(identifier)].contentView;
}

void EGWindowClosed(uint32_t identifier) {
    EGView *view = EGViewport(identifier);
    view.frameFn = NULL;
    view.state = NULL;
    [windows removeObjectForKey:@(identifier)];
    if (identifier == 0) [NSApp stop:nil];
    else [EGViewport(0) send:(EGEvent){.kind=ViewportClosed, .key=identifier} text:nil];
}

static BOOL createWindow(uint32_t identifier, NSString *title, void *state, Frame frame, NSString *snapshot, NSSize size) {
    id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
    if (!gpu) return NO;
    NSRect rect = NSMakeRect(0, 0, MAX(480, size.width), MAX(360, size.height));
    NSWindow *window = [[NSWindow alloc] initWithContentRect:rect
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                  NSWindowStyleMaskResizable | NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    window.title = title;
    window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    window.releasedWhenClosed = NO;
    window.contentMinSize = NSMakeSize(480, 360);
    EGView *view = [[EGView alloc] initWithFrame:window.contentView.bounds device:gpu];
    if (!view) return NO;
    if (snapshot) {
        view.snapshotPath = snapshot;
        view.framebufferOnly = NO;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 10*NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            fprintf(stderr, "Timed out waiting for the app drawable\n");
            exit(1);
        });
    }
    view.viewport = identifier;
    view.state = state;
    view.frameFn = frame;
    windows[@(identifier)] = window;
    window.contentView = view;
    window.delegate = view;
    [window center];
    if (identifier) [window cascadeTopLeftFromPoint:NSMakePoint(NSMinX(windows[@0].frame)+90,
                                                               NSMaxY(windows[@0].frame)-70)];
    [window makeKeyAndOrderFront:nil];
    [window makeFirstResponder:view];
    return YES;
}

void eg_window(uint32_t identifier, uint32_t action, const uint8_t *bytes, size_t length) {
    NSString *title = [[NSString alloc] initWithBytes:bytes length:length encoding:NSUTF8StringEncoding];
    // Creating or closing a native window can trigger another draw. Never
    // call back into the app while Rattle has borrowed its state.
    dispatch_async(dispatch_get_main_queue(), ^{
        EGView *root = EGViewport(0);
        if (!root) return;
        NSWindow *window = windows[@(identifier)];
        if (action == 1) [window close];
        else if (action == 2) [window.contentView setNeedsDisplay:YES];
        else if (window) [window makeKeyAndOrderFront:nil];
        else createWindow(identifier, title, root.state, root.frameFn, nil, NSMakeSize(560,480));
    });
}

void eg_present(uint32_t identifier, uint32_t light, uint32_t delay, uint32_t measuring) {
    EGView *view = EGViewport(identifier);
    // Skip at most one consecutive frame, even if the layout keeps changing.
    view.measuring = measuring && !view.measuring;
    NSAppearanceName name = light ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua;
    if (![view.window.appearance.name isEqual:name]) view.window.appearance = [NSAppearance appearanceNamed:name];
    if (delay == UINT32_MAX) return;
    // Animations run at up to 30 frames per second. The earliest wake wins.
    int64_t wait = MAX((int64_t)delay * NSEC_PER_MSEC, (int64_t)NSEC_PER_SEC/30);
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

int32_t eg_run(void *state, Frame frame, const uint8_t *bytes, size_t len, uint32_t width, uint32_t height) {
    @autoreleasepool {
        NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
        BOOL snapshot = args.count > 1 && [args[1] isEqual:@"--snapshot"];
        if (snapshot && (args.count != 3 || !args[2].length)) {
            fprintf(stderr, "Usage: gallery --snapshot output.png\n");
            return 2;
        }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSString *title = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
        if (!title.length) title = @"egui-rattle";
        NSMenu *bar = [NSMenu new];
        NSMenuItem *item = [bar addItemWithTitle:@"" action:nil keyEquivalent:@""];
        item.submenu = [NSMenu new];
        [item.submenu addItemWithTitle:@"Close Window" action:@selector(performClose:) keyEquivalent:@"w"];
        [item.submenu addItemWithTitle:[@"Quit " stringByAppendingString:title] action:@selector(terminate:) keyEquivalent:@"q"];
        NSApp.mainMenu = bar;
        windows = [NSMutableDictionary dictionary];
        if (!createWindow(0, title, state, frame, snapshot ? args[2] : nil, NSMakeSize(width, height))) return 1;
        [NSApp activate];
        [NSApp run];
        for (NSWindow *window in windows.allValues) {
            EGView *view = (EGView *)window.contentView;
            view.frameFn = NULL;
            view.state = NULL;
            window.delegate = nil;
            [window close];
        }
        windows = nil;
        return 0;
    }
}
