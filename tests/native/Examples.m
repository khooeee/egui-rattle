#import "Native.h"
#import <objc/runtime.h>

// Linked into an example by scripts/test-examples. It hides the example's
// window, gives it empty preferences, and then uses it like a person would.
static NSMutableDictionary<NSString *, NSData *> *kept;

// Stands in for the saved preferences.
@interface EGMemory : NSObject
@end
@implementation EGMemory
- (NSData *)dataForKey:(NSString *)key { return kept[key]; }
- (void)setObject:(NSData *)value forKey:(NSString *)key { kept[key] = value; }
@end

static void isolate(void) {
    kept = [NSMutableDictionary dictionary];
    Method method = class_getInstanceMethod(NSUserDefaults.class, @selector(initWithSuiteName:));
    id (*original)(id, SEL, NSString *) = (void *)method_getImplementation(method);
    method_setImplementation(method, imp_implementationWithBlock(^id(id me, NSString *name) {
        if ([name isEqual:@"dev.egui-rattle.preferences"]) return [EGMemory new];
        return original(me, @selector(initWithSuiteName:), name);
    }));
    method_setImplementation(class_getInstanceMethod(NSWindow.class, @selector(setFrameAutosaveName:)),
                             imp_implementationWithBlock(^BOOL(id me, NSString *name) { (void)me; (void)name; return YES; }));
}

static NSString *saved(NSString *key) {
    return [[NSString alloc] initWithData:kept[key] ?: [NSData data] encoding:NSUTF8StringEncoding];
}

static BOOL shows(NSString *part) {
    for (EGControl *c in EGViewport(0).controlOrder) if ([c.accessibilityLabel containsString:part]) return YES;
    return NO;
}

static void counter(void) {
    click(@"Increment");
    click(@"Increment");
    CHECK(shows(@"Count 2"), @"The count is wrong");
}

static void todo(void) {
    click(@"What’s next?");
    for (NSString *item in @[@"Water the plants", @"Call home"]) {
        type(item);
        press(36, @"\r", 0);
        settle();
    }
    CHECK(shows(@"2 left"), @"The items were not added");
    click(@"Water the plants");
    CHECK(shows(@"1 left"), @"The item is not done");
    CHECK([saved(@"app.todo.items") isEqual:@"xWater the plants\n-Call home\n"], @"Saved %@", saved(@"app.todo.items"));
    click(@"Remove Call home");
    CHECK([saved(@"app.todo.items") isEqual:@"xWater the plants\n"] && !find(@"Call home"), @"The item is still there");
}

static void notes(EGDesktop *desktop) {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingString:@".txt"]];
    method_setImplementation(class_getInstanceMethod(NSSavePanel.class, @selector(URL)),
                             imp_implementationWithBlock(^(id me) { (void)me; return [NSURL fileURLWithPath:path]; }));
    click(@"Write something");
    type(@"First line");
    CHECK(shows(@"Untitled (edited)"), @"The change is not shown");
    // Closing asks first, and cancelling keeps the text.
    [EGViewport(0) requestClose];
    settle();
    click(@"Cancel");
    CHECK(EGViewport(0) && !shows(@"Save changes?") && shows(@"(edited)"), @"Cancelling lost something");
    click(@"Save");
    CHECK(desktop.sheet, @"No save dialog");
    desktop.sheet(NSModalResponseOK);
    settle();
    NSString *text = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
    CHECK([text isEqual:@"First line"] && !shows(@"(edited)"), @"The file has %@", text);
    CHECK([EGViewport(0).window.title isEqual:path.lastPathComponent], @"The title is %@", EGViewport(0).window.title);
    [NSFileManager.defaultManager removeItemAtPath:path error:nil];
}

static void plot(void) {
    id before = value(@"Waves");
    control(@"Waves").accessibilityValue = @5;
    settle();
    CHECK(![value(@"Waves") isEqual:before], @"The slider did not move");
    NSRect at = control(@"Chart of the wave").place;
    point(NSEventTypeLeftMouseDown, NSMidX(at), NSMidY(at), 0, 1);
    point(NSEventTypeLeftMouseDragged, NSMidX(at) + 60, NSMidY(at), 0, 1);
    point(NSEventTypeLeftMouseUp, NSMidX(at) + 60, NSMidY(at), 0, 1);
    settle();
    click(@"Animate");
}

__attribute__((constructor)) static void start(void) {
    EGDesktop *desktop = EGQuiet();
    isolate();
    if (NSProcessInfo.processInfo.arguments.count > 1) return;
    CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopDefaultMode, ^{
        settle();
        NSString *name = NSProcessInfo.processInfo.processName;
        if ([name hasPrefix:@"counter"]) counter();
        if ([name hasPrefix:@"todo"]) todo();
        if ([name hasPrefix:@"notes"]) notes(desktop);
        if ([name hasPrefix:@"plot"]) plot();
        checkTree(name);
        CHECK(!unnamed.count, @"Controls without a name: %@", unnamed);
        printf("%s passed\n", name.UTF8String);
        [NSApp terminate:nil];
    });
}
