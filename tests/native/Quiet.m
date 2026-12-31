#import "Native.h"
#import <objc/runtime.h>

@implementation EGDesktop
@end

static void replace(Class type, SEL name, id block) {
    Method method = class_getInstanceMethod(type, name);
    CHECK(method, @"No method %@", NSStringFromSelector(name));
    method_setImplementation(method, imp_implementationWithBlock(block));
}

// The test never shows a window, takes the keyboard, or touches the user's
// clipboard, browser and files.
EGDesktop *EGQuiet(void) {
    EGDesktop *desktop = [EGDesktop new];
    desktop.links = [NSMutableArray array];
    desktop.requests = [NSMutableArray array];
    NSPasteboard *board = [NSPasteboard pasteboardWithUniqueName];
    desktop.clipboard = board;
    replace(object_getClass(NSPasteboard.class), @selector(generalPasteboard), ^(id type) { (void)type; return board; });
    replace(NSWorkspace.class, @selector(openURL:), ^BOOL(id me, NSURL *url) {
        (void)me;
        [desktop.links addObject:url.absoluteString];
        return YES;
    });
    replace(NSApplication.class, @selector(setActivationPolicy:), ^BOOL(id me, NSInteger policy) {
        (void)me; (void)policy;
        return YES;
    });
    replace(NSApplication.class, @selector(activate), ^(id me) { (void)me; });
    replace(NSWindow.class, @selector(isKeyWindow), ^BOOL(id me) { (void)me; return !desktop.away; });
    replace(NSCursor.class, @selector(set), ^(id me) { (void)me; });
    replace(NSSavePanel.class, @selector(beginSheetModalForWindow:completionHandler:),
            ^(NSSavePanel *me, NSWindow *window, void (^done)(NSModalResponse)) {
        (void)window;
        [desktop.requests addObject:NSStringFromClass(me.class)];
        desktop.sheet = done;
    });
    for (NSString *name in @[@"makeKeyAndOrderFront:", @"miniaturize:", @"deminiaturize:", @"zoom:", @"toggleFullScreen:"])
        replace(NSWindow.class, NSSelectorFromString(name), ^(id me, id sender) {
            (void)me; (void)sender;
            [desktop.requests addObject:name];
        });
    return desktop;
}
