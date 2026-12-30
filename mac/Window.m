#import "Composition.h"
#import "Painter.h"
#import "Snapshot.h"

@interface EGView ()
@property (nonatomic, strong) EGPainter *painter;
@property (nonatomic, strong) id<MTLCommandQueue> queue;
@property (nonatomic, strong) NSMutableArray<void (^)(void)> *pending;
@property (nonatomic, strong) NSTrackingArea *tracking;
@property (nonatomic, copy) NSString *snapshotPath;
@end

@implementation EGView
- (instancetype)initWithFrame:(NSRect)frame device:(id<MTLDevice>)device {
    self = [super initWithFrame:frame device:device];
    if (self) {
        self.queue = [device newCommandQueue];
        self.painter = [[EGPainter alloc] initWithDevice:device];
        if (!self.painter || !self.queue) return nil;
        self.pending = [NSMutableArray array];
        self.composition = [EGComposition new];
        self.pointer = CGPointMake(-1, -1);
        self.colorPixelFormat = MTLPixelFormatBGRA8Unorm;
        self.clearColor = MTLClearColorMake(0.045, 0.055, 0.075, 1);
        self.paused = YES;
        self.enableSetNeedsDisplay = YES;
        self.delegate = self;
    }
    return self;
}

- (BOOL)acceptsFirstResponder { return YES; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.tracking) [self removeTrackingArea:self.tracking];
    self.tracking = [[NSTrackingArea alloc] initWithRect:NSZeroRect
        options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited |
                NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect
        owner:self userInfo:nil];
    [self addTrackingArea:self.tracking];
}

// AppKit can deliver several events before the next drawable. Preserve their
// order and call Rattle on the main thread, outside AppKit event dispatch.
- (void)send:(EGEvent)event text:(NSString *)text {
    __weak EGView *weakView = self;
    [self.pending addObject:^{
        EGView *view = weakView;
        if (!view.frameFn) return;
        const char *bytes = text.UTF8String ?: "";
        view.frameFn(view.state, event, view.bounds.size.width, view.bounds.size.height,
                     bytes, [text lengthOfBytesUsingEncoding:NSUTF8StringEncoding]);
    }];
    self.needsDisplay = YES;
}

- (void)mouse:(NSEvent *)e kind:(uint32_t)kind {
    CGPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    p.y = NSHeight(self.bounds) - p.y;
    self.pointer = p;
    CGFloat dy = kind == Wheel ? -e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 1 : 20) : 0;
    [self send:(EGEvent){.kind=kind, .x=p.x, .y=p.y, .delta=dy, .time_ms=(uint32_t)(uint64_t)(e.timestamp*1000.0)} text:nil];
}
- (void)mouseDown:(NSEvent *)e { [self cancelComposition]; [self mouse:e kind:Down]; }
- (void)mouseUp:(NSEvent *)e { [self mouse:e kind:Up]; }
- (void)mouseMoved:(NSEvent *)e { [self mouse:e kind:Move]; }
- (void)mouseDragged:(NSEvent *)e { [self mouse:e kind:Move]; }
- (void)mouseExited:(NSEvent *)e { [self mouse:e kind:Move]; }
- (void)scrollWheel:(NSEvent *)e { [self mouse:e kind:Wheel]; }
- (void)windowDidBecomeKey:(NSNotification *)note { self.needsDisplay = YES; }
- (void)windowDidResignKey:(NSNotification *)note {
    [self cancelComposition];
    self.pointer = CGPointMake(-1, -1);
    [self send:(EGEvent){.kind=Blur} text:nil];
}
- (void)keyDown:(NSEvent *)e {
    if (self.hasMarkedText) {
        if (e.keyCode == 53) { [self cancelComposition]; return; }
        if (!(e.modifierFlags & NSEventModifierFlagCommand)) {
            [self interpretKeyEvents:@[e]];
            return;
        }
        [self cancelComposition];
    }
    uint32_t key = 0;
    if (e.modifierFlags & NSEventModifierFlagCommand) {
        NSString *s = e.charactersIgnoringModifiers.lowercaseString;
        if ([s isEqual:@"v"]) {
            NSString *paste = [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString];
            if (paste.length) [self send:(EGEvent){.kind=Text} text:paste];
            return;
        }
        if ([s isEqual:@"z"]) key = (e.modifierFlags & NSEventModifierFlagShift) ? RedoKey : UndoKey;
        if ([s isEqual:@"a"]) key = SelectAll;
        if ([s isEqual:@"c"]) key = Copy;
        if ([s isEqual:@"x"]) key = Cut;
        if (e.keyCode == 123) key = Home;
        if (e.keyCode == 124) key = End;
        if (!key) { [super keyDown:e]; return; }
    } else if ([e.characters isEqual:@" "]) {
        [self send:(EGEvent){.kind=Text, .key=SpaceKey} text:@" "];
        return;
    } else {
        switch (e.keyCode) {
            case 51: key = Backspace; break;
            case 117: key = Delete; break;
            case 123: key = Left; break;
            case 124: key = Right; break;
            case 126: key = UpKey; break;
            case 125: key = DownKey; break;
            case 115: key = Home; break;
            case 119: key = End; break;
            case 48: key = Tab; break;
            case 36: case 76: key = Enter; break;
            case 53: key = Escape; break;
            default: [self interpretKeyEvents:@[e]]; return;
        }
    }
    [self send:(EGEvent){.kind=Key, .key=key,
        .modifiers=(e.modifierFlags & NSEventModifierFlagShift) != 0} text:nil];
}
- (void)insertText:(id)text {
    [self insertText:text replacementRange:NSMakeRange(NSNotFound, 0)];
}

- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {
    self.needsDisplay = YES;
}
- (void)drawInMTKView:(MTKView *)view {
    if (!self.frameFn || !self.bounds.size.width || !self.bounds.size.height) return;
    NSArray *batch = self.pending;
    self.pending = [NSMutableArray array];
    for (void (^deliver)(void) in batch) deliver();
    MTLRenderPassDescriptor *pass = view.currentRenderPassDescriptor;
    id<CAMetalDrawable> drawable = view.currentDrawable;
    if (!pass || !drawable) return;
    id<MTLCommandBuffer> commands = [self.queue commandBuffer];
    id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
    [self.painter begin:encoder size:view.bounds.size pixels:view.drawableSize];
    EGEvent paint = {.kind=Paint, .x=self.pointer.x, .y=self.pointer.y};
    self.frameFn(self.state, paint, self.bounds.size.width, self.bounds.size.height, "", 0);
    [self.painter end];
    [encoder endEncoding];
    id<MTLTexture> frame = self.snapshotPath ? EGCopyFrame(drawable.texture, commands) : nil;
    [commands presentDrawable:drawable];
    [commands commit];
    if (self.snapshotPath) {
        [commands waitUntilCompleted];
        if (commands.status != MTLCommandBufferStatusCompleted || !EGWritePNG(frame, self.snapshotPath)) {
            fprintf(stderr, "Could not write the app frame to %s\n", self.snapshotPath.fileSystemRepresentation);
            exit(1);
        }
        printf("Saved %lux%lu app frame to %s\n", frame.width, frame.height,
               self.snapshotPath.fileSystemRepresentation);
        exit(0);
    }
}
- (void)windowWillClose:(NSNotification *)note { [NSApp stop:nil]; }
@end

void eg_open(const uint8_t *bytes, size_t len) {
    NSString *s = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
    NSURL *url = s ? [NSURL URLWithString:s] : nil;
    if ([url.scheme isEqual:@"https"] &&
        ([url.host isEqual:@"docs.rs"] || [url.host isEqual:@"github.com"])) {
        [NSWorkspace.sharedWorkspace openURL:url];
    }
}

uint32_t eg_time(void) {
    return (uint32_t)((uint64_t)(CACurrentMediaTime()*1000.0));
}

void eg_repaint(void) {
    // Draws caused by input and animation can interleave. Keep at most one
    // scheduled wakeup for the single main-thread window.
    static BOOL scheduled;
    if (scheduled || !NSApp.keyWindow) return;
    scheduled = YES;
    __weak NSView *view = NSApp.keyWindow.contentView;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC/30), dispatch_get_main_queue(), ^{
        scheduled = NO;
        [view setNeedsDisplay:YES];
    });
}

void eg_copy(const uint8_t *bytes, size_t len) {
    NSString *s = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
    if (!s) return;
    [NSPasteboard.generalPasteboard clearContents];
    [NSPasteboard.generalPasteboard setString:s forType:NSPasteboardTypeString];
}

int32_t eg_run(void *state, Frame frame, const uint8_t *bytes, size_t len) {
    @autoreleasepool {
        NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
        BOOL snapshot = args.count > 1 && [args[1] isEqual:@"--snapshot"];
        if (snapshot && (args.count != 3 || !args[2].length)) {
            fprintf(stderr, "Usage: gallery --snapshot output.png\n");
            return 2;
        }
        id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
        if (!gpu) return 1;
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSString *title = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
        if (!title.length) title = @"egui-rattle";
        NSMenu *bar = [NSMenu new];
        NSMenuItem *item = [bar addItemWithTitle:@"" action:nil keyEquivalent:@""];
        item.submenu = [NSMenu new];
        [item.submenu addItemWithTitle:[@"Quit " stringByAppendingString:title] action:@selector(terminate:) keyEquivalent:@"q"];
        NSApp.mainMenu = bar;
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 740, 800)
            styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                      NSWindowStyleMaskResizable | NSWindowStyleMaskMiniaturizable
            backing:NSBackingStoreBuffered defer:NO];
        window.title = title;
        window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
        window.releasedWhenClosed = NO;
        window.contentMinSize = NSMakeSize(480, 360);
        EGView *view = [[EGView alloc] initWithFrame:window.contentView.bounds device:gpu];
        if (!view) return 2;
        if (snapshot) {
            // Read only our first Metal frame, even when the desktop is unavailable.
            view.snapshotPath = args[2];
            view.framebufferOnly = NO;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 10*NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                fprintf(stderr, "Timed out waiting for the app drawable\n");
                exit(1);
            });
        }
        view.state = state;
        view.frameFn = frame;
        window.contentView = view;
        window.delegate = view;
        [window center];
        [window makeKeyAndOrderFront:nil];
        [window makeFirstResponder:view];
        [NSApp activate];
        [NSApp run];
        view.frameFn = NULL;
        view.state = NULL;
        return 0;
    }
}
