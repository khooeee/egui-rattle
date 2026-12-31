#import "Native.h"

void EGFail(const char *file, int line, NSString *message) {
    for (EGControl *c in EGViewport(0).controlOrder)
        printf("visible %s \"%s\" = %s\n", c.accessibilityRole.UTF8String, c.accessibilityLabel.UTF8String,
               [[c.accessibilityValue description] UTF8String]);
    fflush(stdout);
    fprintf(stderr, "%s:%d: %s\n", file, line, message.UTF8String);
    exit(1);
}

void settle(void) {
    for (int i = 0; i < 4; i++) {
        while (CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0, true) == kCFRunLoopRunHandledSource) {}
        for (uint32_t id = 0; id < 3; id++) [EGViewport(id) draw];
    }
}

EGControl *find(NSString *label) {
    // The text or link next to a control often repeats its name.
    EGControl *text = nil;
    for (EGControl *c in EGViewport(0).controlOrder) {
        if (![c.accessibilityLabel isEqual:label]) continue;
        if (![@[NSAccessibilityStaticTextRole, NSAccessibilityLinkRole] containsObject:c.accessibilityRole]) return c;
        text = c;
    }
    return text;
}

EGControl *control(NSString *label) {
    EGControl *c = find(label);
    CHECK(c, @"Missing control \"%@\"", label);
    return c;
}

id value(NSString *label) { return control(label).accessibilityValue; }

void point(NSEventType type, CGFloat x, CGFloat y, NSEventModifierFlags flags, NSInteger clicks) {
    EGView *view = EGViewport(0);
    NSPoint at = [view convertPoint:[view viewRect:NSMakeRect(x, y, 0, 0)].origin toView:nil];
    NSEvent *e = [NSEvent mouseEventWithType:type location:at modifierFlags:flags timestamp:CACurrentMediaTime()
        windowNumber:view.window.windowNumber context:nil eventNumber:0 clickCount:clicks pressure:1];
    switch (type) {
        case NSEventTypeLeftMouseDown: [view mouseDown:e]; break;
        case NSEventTypeLeftMouseUp: [view mouseUp:e]; break;
        case NSEventTypeLeftMouseDragged: [view mouseDragged:e]; break;
        case NSEventTypeRightMouseDown: [view rightMouseDown:e]; break;
        case NSEventTypeRightMouseUp: [view rightMouseUp:e]; break;
        default: [view mouseMoved:e];
    }
}

void click(NSString *label) {
    NSRect at = control(label).place;
    point(NSEventTypeMouseMoved, NSMidX(at), NSMidY(at), 0, 0);
    point(NSEventTypeLeftMouseDown, NSMidX(at), NSMidY(at), 0, 1);
    point(NSEventTypeLeftMouseUp, NSMidX(at), NSMidY(at), 0, 1);
    settle();
}

// A scroll event has no public constructor for its position. This stands in
// for the few parts of NSEvent that the view reads.
@interface EGFakeEvent : NSObject
@property NSPoint locationInWindow;
@property CGFloat scrollingDeltaX, scrollingDeltaY, magnification;
@property float rotation;
@property BOOL hasPreciseScrollingDeltas;
@property NSEventModifierFlags modifierFlags;
@property NSTimeInterval timestamp;
@property NSInteger buttonNumber, clickCount;
@end
@implementation EGFakeEvent
@end

static NSEvent *gesture(CGFloat x, CGFloat y, void (^fill)(EGFakeEvent *)) {
    EGView *view = EGViewport(0);
    EGFakeEvent *e = [EGFakeEvent new];
    e.locationInWindow = [view convertPoint:[view viewRect:NSMakeRect(x, y, 0, 0)].origin toView:nil];
    e.timestamp = CACurrentMediaTime();
    e.hasPreciseScrollingDeltas = YES;
    fill(e);
    return (NSEvent *)e;
}

void wheel(CGFloat x, CGFloat y, int down) {
    [EGViewport(0) scrollWheel:gesture(x, y, ^(EGFakeEvent *e) { e.scrollingDeltaY = -down; })];
}
void pinch(CGFloat x, CGFloat y, CGFloat by) {
    [EGViewport(0) magnifyWithEvent:gesture(x, y, ^(EGFakeEvent *e) { e.magnification = by; })];
}
void turn(CGFloat x, CGFloat y, float degrees) {
    [EGViewport(0) rotateWithEvent:gesture(x, y, ^(EGFakeEvent *e) { e.rotation = degrees; })];
}

void press(uint16_t code, NSString *characters, NSEventModifierFlags flags) {
    EGView *view = EGViewport(0);
    for (NSNumber *kind in @[@(NSEventTypeKeyDown), @(NSEventTypeKeyUp)]) {
        NSEvent *e = [NSEvent keyEventWithType:kind.unsignedIntegerValue location:NSZeroPoint modifierFlags:flags
            timestamp:CACurrentMediaTime() windowNumber:view.window.windowNumber context:nil characters:characters
            charactersIgnoringModifiers:characters isARepeat:NO keyCode:code];
        if (e.type == NSEventTypeKeyDown) [view keyDown:e];
        else [view keyUp:e];
    }
}

static NSEvent *keyboard(uint16_t code, BOOL down, CGEventFlags flags) {
    CGEventRef e = CGEventCreateKeyboardEvent(NULL, code, down);
    CGEventSetFlags(e, flags);
    NSEvent *event = [NSEvent eventWithCGEvent:e];
    CFRelease(e);
    return event;
}

// A key as the keyboard sends it. Unlike the events above, macOS looks up its
// letter and passes it on in a string that it soon empties. Needs an active
// input context.
void strike(uint16_t code) {
    [EGViewport(0) keyDown:keyboard(code, YES, 0)];
    [EGViewport(0) keyUp:keyboard(code, NO, 0)];
    settle();
}

// Option-E waits for the letter under the accent. Returns no if this
// keyboard layout has something else on that key.
BOOL strikeAccent(void) {
    const uint16_t option = 58, e = 14;
    NSEvent *press = keyboard(e, YES, kCGEventFlagMaskAlternate);
    if (press.characters.length) return NO;
    EGView *view = EGViewport(0);
    [view flagsChanged:keyboard(option, YES, kCGEventFlagMaskAlternate)];
    [view keyDown:press];
    settle();
    [view keyUp:keyboard(e, NO, kCGEventFlagMaskAlternate)];
    [view flagsChanged:keyboard(option, NO, 0)];
    settle();
    return YES;
}

// Committed text arrives this way from every keyboard and input method. The
// string is only valid during the call.
void type(NSString *text) {
    NSMutableString *passing = [text mutableCopy];
    [EGViewport(0) insertText:passing];
    passing.string = @"";
    settle();
}

void page(NSString *name) {
    [control(@"Filter demos") setAccessibilityValue:name];
    settle();
    EGControl *row = nil;
    // The list comes first, whatever width the sidebar has.
    for (EGControl *c in EGViewport(0).controlOrder.reverseObjectEnumerator)
        if ([c.accessibilityLabel isEqual:name] && [c.accessibilityRole isEqual:NSAccessibilityButtonRole]) row = c;
    CHECK(row, @"No page \"%@\" in the list", name);
    CHECK([row accessibilityPerformPress], @"Could not open \"%@\"", name);
    settle();
}

NSMutableOrderedSet<NSString *> *unnamed;

// What an assistive app expects of any window. Controls without a name are
// collected, so one run finds them all.
void checkTree(NSString *where) {
    if (!unnamed) unnamed = [NSMutableOrderedSet orderedSet];
    EGView *view = EGViewport(0);
    NSUInteger focused = 0;
    for (EGControl *c in view.controlOrder) {
        if (!c.accessibilityLabel.length)
            [unnamed addObject:[NSString stringWithFormat:@"%@: %@ at %.0f, %.0f", where, c.accessibilityRole, NSMinX(c.place),
                                         NSMinY(c.place)]];
        CHECK(!NSIsEmptyRect(c.accessibilityFrame), @"%@: \"%@\" has no frame", where, c.accessibilityLabel);
        focused += c.focused;
        id parent = c, child = nil;
        for (int depth = 0; parent != view; depth++) {
            child = parent;
            parent = [parent accessibilityParent];
            CHECK(parent && depth < 20, @"%@: \"%@\" is not in the window", where, c.accessibilityLabel);
            CHECK([[parent accessibilityChildren] containsObject:child], @"%@: \"%@\" is missing from its group", where,
                  c.accessibilityLabel);
        }
    }
    CHECK(focused < 2, @"%@: %lu controls have the focus", where, focused);
}
