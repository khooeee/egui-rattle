#import "Window.h"

// All views and callbacks live on the AppKit main thread. The root owns the
// event loop. Closing a child only drops that viewport's input state.
static NSMutableDictionary<NSNumber *, NSWindow *> *windows;

enum { Close, Repaint, Title, ContentSize, MinSize, Position, Fullscreen, Minimized, Maximized, Resizable, OnTop, Focus };

static NSString *string(const uint8_t *bytes, size_t n) {
    return [[NSString alloc] initWithBytes:bytes length:n encoding:NSUTF8StringEncoding] ?: @"";
}

EGView *EGViewport(uint32_t identifier) {
    return (EGView *)windows[@(identifier)].contentView;
}

void EGRedrawAll(void) {
    for (NSWindow *window in windows.allValues) window.contentView.needsDisplay = YES;
}

void EGWindowClosed(uint32_t identifier) {
    EGView *view = EGViewport(identifier);
    view.frameFn = NULL;
    view.state = NULL;
    [windows removeObjectForKey:@(identifier)];
    if (identifier == 0) {
        [NSApp stop:nil];
        // The loop only notices after one more event.
        [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0
            timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:YES];
    }
    else [EGViewport(0) send:(EGEvent){.kind=ViewportClosed, .key=identifier} text:nil];
}

void EGCloseAll(void) {
    for (NSWindow *window in windows.allValues) {
        EGView *view = (EGView *)window.contentView;
        view.frameFn = NULL;
        view.state = NULL;
        window.delegate = nil;
        [window close];
    }
    windows = nil;
}

// Rattle measures from the top left of the main screen, AppKit from the bottom.
static CGFloat top(void) { return NSMaxY(NSScreen.screens.firstObject.frame); }

static void place(NSWindow *window, CGFloat x, CGFloat y) {
    [window setFrameTopLeftPoint:NSMakePoint(x, top() - y)];
}

static void resizable(NSWindow *window, BOOL on) {
    if (on) window.styleMask |= NSWindowStyleMaskResizable;
    else window.styleMask &= ~NSWindowStyleMaskResizable;
}

BOOL EGCreateWindow(uint32_t identifier, EGWindowOptions o, NSString *title, NSString *saved,
                    void *state, Frame frame, NSString *snapshot) {
    id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
    if (!gpu) return NO;
    NSSize least = NSMakeSize(MAX(120, o.min_width), MAX(80, o.min_height));
    NSRect rect = NSMakeRect(0, 0, MAX(least.width, o.width), MAX(least.height, o.height));
    NSWindow *window = [[NSWindow alloc] initWithContentRect:rect
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    resizable(window, (o.flags & 1) != 0);
    if (o.flags & 2) window.level = NSFloatingWindowLevel;
    if (o.flags & 8) {
        window.styleMask |= NSWindowStyleMaskFullSizeContentView;
        window.titlebarAppearsTransparent = YES;
        window.titleVisibility = NSWindowTitleHidden;
    }
    window.title = title;
    window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    window.releasedWhenClosed = NO;
    window.contentMinSize = least;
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
    if (!windows) windows = [NSMutableDictionary dictionary];
    windows[@(identifier)] = window;
    window.contentView = view;
    window.delegate = view;
    [window center];
    if (o.flags & 4) place(window, o.x, o.y);
    else if (identifier) [window cascadeTopLeftFromPoint:NSMakePoint(NSMinX(windows[@0].frame)+90,
                                                                    NSMaxY(windows[@0].frame)-70)];
    // An earlier position on a screen that is gone moves back into view.
    if (saved.length) [window setFrameAutosaveName:saved];
    [window makeKeyAndOrderFront:nil];
    [window makeFirstResponder:view];
    return YES;
}

// Creating or changing a native window can trigger another draw. Never call
// back into the app while Rattle has borrowed its state.
void eg_open_window(uint32_t identifier, EGWindowOptions o) {
    NSString *title = string(o.title, o.title_length), *saved = string(o.saved, o.saved_length);
    dispatch_async(dispatch_get_main_queue(), ^{
        EGView *root = EGViewport(0);
        if (!root) return;
        if (windows[@(identifier)]) [windows[@(identifier)] makeKeyAndOrderFront:nil];
        else EGCreateWindow(identifier, o, title, saved, root.state, root.frameFn, nil);
    });
}

void eg_window(uint32_t identifier, uint32_t action, float x, float y, const uint8_t *bytes, size_t length) {
    NSString *title = string(bytes, length);
    dispatch_async(dispatch_get_main_queue(), ^{
        NSWindow *window = windows[@(identifier)];
        BOOL on = x != 0;
        switch (action) {
            case Close: [window close]; break;
            case Repaint: window.contentView.needsDisplay = YES; break;
            case Title: window.title = title; break;
            case ContentSize: [window setContentSize:NSMakeSize(MAX(x, window.contentMinSize.width), MAX(y, window.contentMinSize.height))]; break;
            case MinSize: window.contentMinSize = NSMakeSize(x, y); break;
            case Position: if (window) place(window, x, y); break;
            case Fullscreen:
                if (((window.styleMask & NSWindowStyleMaskFullScreen) != 0) != on) [window toggleFullScreen:nil];
                break;
            case Minimized: if (on) [window miniaturize:nil]; else [window deminiaturize:nil]; break;
            case Maximized: if (window.zoomed != on) [window zoom:nil]; break;
            case Resizable: if (window) resizable(window, on); break;
            case OnTop: window.level = on ? NSFloatingWindowLevel : NSNormalWindowLevel; break;
            case Focus: [window makeKeyAndOrderFront:nil]; break;
        }
    });
}

void eg_window_info(uint32_t identifier, float *out, uint32_t *flags) {
    NSWindow *window = windows[@(identifier)];
    if (!window) return;
    NSSize size = window.contentView.bounds.size, screen = window.screen.frame.size;
    out[0] = NSMinX(window.frame);
    out[1] = top() - NSMaxY(window.frame);
    out[2] = size.width;
    out[3] = size.height;
    out[4] = screen.width;
    out[5] = screen.height;
    // A window with a fixed size always reports that it is zoomed.
    BOOL full = (window.styleMask & NSWindowStyleMaskFullScreen) != 0;
    BOOL zoomed = !full && (window.styleMask & NSWindowStyleMaskResizable) && window.zoomed;
    *flags = (window.keyWindow ? 1 : 0) | (full ? 2 : 0) | (window.miniaturized ? 4 : 0) | (zoomed ? 8 : 0);
}
