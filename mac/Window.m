#import "Composition.h"
#import "Painter.h"
#import "Snapshot.h"

void eg_edit(uint32_t viewport, uint32_t key);

static uint32_t modifiers(NSEvent *e) {
    NSEventModifierFlags f = e.modifierFlags;
    return ((f & NSEventModifierFlagShift) ? 1 : 0) |
           ((f & NSEventModifierFlagOption) ? 2 : 0) |
           ((f & NSEventModifierFlagCommand) ? 4 : 0) |
           ((f & NSEventModifierFlagControl) ? 8 : 0);
}

@interface EGView ()
@property (nonatomic, strong) EGPainter *painter;
@property (nonatomic, strong) id<MTLCommandQueue> queue;
@property (nonatomic, strong) NSMutableArray<void (^)(void)> *pending;
@property (nonatomic, strong) NSTrackingArea *tracking;
// A Control-click acts as the right button until release.
@property (nonatomic) BOOL secondary;
@end

@implementation EGView
- (instancetype)initWithFrame:(NSRect)frame device:(id<MTLDevice>)device {
    self = [super initWithFrame:frame device:device];
    if (self) {
        self.queue = [device newCommandQueue];
        self.painter = [[EGPainter alloc] initWithDevice:device];
        if (!self.painter || !self.queue) return nil;
        self.accessibilityElement = NO;
        self.accessibilityRole = NSAccessibilityGroupRole;
        self.pending = [NSMutableArray array];
        self.composition = [EGComposition new];
        self.pointer = CGPointMake(-1, -1);
        self.colorPixelFormat = MTLPixelFormatBGRA8Unorm;
        self.clearColor = MTLClearColorMake(0.045, 0.055, 0.075, 1);
        self.paused = YES;
        self.enableSetNeedsDisplay = YES;
        self.delegate = self;
        [self registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
    }
    return self;
}

- (id)accessibilityFocusedUIElement {
    for (NSAccessibilityElement *element in self.accessibilityChildren) {
        if (element.isAccessibilityFocused) return element;
    }
    return [super accessibilityFocusedUIElement];
}

- (id)accessibilityHitTest:(NSPoint)point {
    for (NSAccessibilityElement *element in self.accessibilityChildren.reverseObjectEnumerator) {
        if (NSPointInRect(point, element.accessibilityFrame)) return element;
    }
    return [super accessibilityHitTest:point];
}

- (BOOL)acceptsFirstResponder { return YES; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (self.tracking) [self removeTrackingArea:self.tracking];
    self.tracking = [[NSTrackingArea alloc] initWithRect:NSZeroRect
        options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited |
                NSTrackingCursorUpdate | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect
        owner:self userInfo:nil];
    [self addTrackingArea:self.tracking];
}

// AppKit can deliver several events before the next drawable. Preserve their
// order and call Rattle on the main thread, outside AppKit event dispatch.
- (void)send:(EGEvent)event text:(NSString *)text {
    event.viewport = self.viewport;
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
    BOOL aux = kind == AuxDown || kind == AuxUp;
    CGFloat factor = kind == Wheel && !e.hasPreciseScrollingDeltas ? 20 : 1;
    [self send:(EGEvent){.kind=kind, .x=p.x, .y=p.y,
        .key=aux ? MAX(1, (uint32_t)e.buttonNumber) : 0,
        .delta=kind == Wheel ? -e.scrollingDeltaY * factor : 0,
        .delta_x=kind == Wheel ? -e.scrollingDeltaX * factor : 0,
        .clicks=kind == Down || kind == Up ? (uint32_t)e.clickCount : 0,
        .modifiers=modifiers(e), .time_ms=(uint32_t)(uint64_t)(e.timestamp*1000.0)} text:nil];
}
- (void)mouseDown:(NSEvent *)e {
    [self cancelComposition];
    self.secondary = (e.modifierFlags & NSEventModifierFlagControl) != 0;
    [self mouse:e kind:self.secondary ? AuxDown : Down];
}
- (void)mouseUp:(NSEvent *)e { [self mouse:e kind:self.secondary ? AuxUp : Up]; self.secondary = NO; }
- (void)rightMouseDown:(NSEvent *)e { [self mouse:e kind:AuxDown]; }
- (void)rightMouseUp:(NSEvent *)e { [self mouse:e kind:AuxUp]; }
- (void)rightMouseDragged:(NSEvent *)e { [self mouse:e kind:Move]; }
- (void)otherMouseDown:(NSEvent *)e { [self mouse:e kind:AuxDown]; }
- (void)otherMouseUp:(NSEvent *)e { [self mouse:e kind:AuxUp]; }
- (void)otherMouseDragged:(NSEvent *)e { [self mouse:e kind:Move]; }
- (void)flagsChanged:(NSEvent *)e { [self send:(EGEvent){.kind=Key, .modifiers=modifiers(e)} text:nil]; }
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
            eg_edit(self.viewport, PasteKey);
            return;
        }
        if ([s isEqual:@"z"]) key = (e.modifierFlags & NSEventModifierFlagShift) ? RedoKey : UndoKey;
        if ([s isEqual:@"a"]) key = SelectAll;
        if ([s isEqual:@"c"]) key = Copy;
        if ([s isEqual:@"x"]) key = Cut;
        if (e.keyCode == 123) key = Home;
        if (e.keyCode == 124) key = End;
        if (e.keyCode == 126) key = UpKey;
        if (e.keyCode == 125) key = DownKey;
        if (e.keyCode == 51) key = Backspace;
        if (e.keyCode == 117) key = Delete;
        // Other Command chords reach the app as their letter plus 256.
        unichar c = s.length == 1 ? [s characterAtIndex:0] : 0;
        if (!key && c > 32 && c < 127) key = 256 + c;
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
            case 116: key = PageUpKey; break;
            case 121: key = PageDownKey; break;
            case 48: key = Tab; break;
            case 36: case 76: key = Enter; break;
            case 53: key = Escape; break;
            default: [self interpretKeyEvents:@[e]]; return;
        }
    }
    [self send:(EGEvent){.kind=Key, .key=key,
        .modifiers=modifiers(e)} text:nil];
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
    EGEvent paint = {.kind=Paint, .viewport=self.viewport, .x=self.pointer.x, .y=self.pointer.y};
    self.frameFn(self.state, paint, self.bounds.size.width, self.bounds.size.height, "", 0);
    [self.painter end];
    [encoder endEncoding];
    // A measurement pass can contain invisible cells. Leave the last
    // drawable on screen and keep any pending snapshot request for redraw.
    if (self.measuring) {
        [commands commit];
        return;
    }
    BOOL capture = self.snapshotPath || self.capturing;
    id<MTLTexture> frame = capture ? EGCopyFrame(drawable.texture, commands) : nil;
    [commands presentDrawable:drawable];
    if (self.capturing) {
        self.capturing = NO;
        self.framebufferOnly = YES;
        __weak EGView *weakView = self;
        [commands addCompletedHandler:^(id<MTLCommandBuffer> done) {
            dispatch_async(dispatch_get_main_queue(), ^{
                weakView.captured = done.status == MTLCommandBufferStatusCompleted ? frame : nil;
                [weakView send:(EGEvent){.kind=Screenshot, .key=weakView.captureRequest} text:nil];
            });
        }];
    }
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
- (void)windowWillClose:(NSNotification *)note { EGWindowClosed(self.viewport); }
@end
