#import "Native.h"

void pinch(CGFloat x, CGFloat y, CGFloat by);
void turn(CGFloat x, CGFloat y, float degrees);

// Stands in for a drag from the Finder.
@interface EGFakeDrag : NSObject
@property NSPoint draggingLocation;
@property (strong) NSPasteboard *draggingPasteboard;
@end
@implementation EGFakeDrag
@end

static BOOL shows(NSString *part) {
    for (EGControl *c in EGViewport(0).controlOrder) if ([c.accessibilityLabel containsString:part]) return YES;
    return NO;
}

static void leave(EGDesktop *desktop, BOOL away) {
    EGView *view = EGViewport(0);
    desktop.away = away;
    if (away) [view windowDidResignKey:[NSNotification notificationWithName:NSWindowDidResignKeyNotification object:view.window]];
    else [view windowDidBecomeKey:[NSNotification notificationWithName:NSWindowDidBecomeKeyNotification object:view.window]];
    settle();
}

// Typing goes on in the same place after a visit to another app.
void checkAway(EGDesktop *desktop) {
    NSString *field = @"Filter demos";
    [control(field) setAccessibilityValue:@""];
    settle();
    click(field);
    type(@"tale");
    press(123, @"\uF702", 0);
    press(123, @"\uF702", 0);
    leave(desktop, YES);
    leave(desktop, NO);
    CHECK(control(field).focused, @"The field lost the focus while another app was active");
    type(@"b");
    CHECK([value(field) isEqual:@"table"], @"Typing went on as \"%@\"", value(field));
}

void checkWindows(EGDesktop *desktop) {
    page(@"Extra Viewport");
    click(@"Keep on top");
    click(@"Open window");
    NSWindow *second = EGViewport(1).window;
    CHECK([second.title isEqual:@"Painting preview"] && second.level == NSFloatingWindowLevel, @"The second window is wrong");
    click(@"Keep on top");
    CHECK(second.level == NSNormalWindowLevel, @"The window did not leave the top level");
    [second performClose:nil];
    [EGViewport(1) requestClose];
    settle();
    CHECK(!EGViewport(1) && !control(@"Close window").accessibilityEnabled, @"The second window did not close");
    [desktop.requests removeAllObjects];
    for (NSString *name in @[@"Fill the screen", @"Full screen", @"Minimize"]) click(name);
    CHECK([desktop.requests isEqual:(@[@"zoom:", @"toggleFullScreen:", @"miniaturize:"])], @"Window requests: %@", desktop.requests);

    page(@"Files");
    click(@"Open file…");
    CHECK([desktop.requests.lastObject isEqual:@"NSOpenPanel"] && desktop.sheet, @"No file dialog");
    desktop.sheet(NSModalResponseCancel);
    settle();
    CHECK(shows(@"Cancelled."), @"Cancelling did not reach the app");
    EGFakeDrag *drag = [EGFakeDrag new];
    drag.draggingPasteboard = [NSPasteboard pasteboardWithUniqueName];
    [drag.draggingPasteboard writeObjects:@[[NSURL fileURLWithPath:@"/tmp/one.txt"], [NSURL fileURLWithPath:@"/tmp/two.txt"]]];
    EGView *view = EGViewport(0);
    drag.draggingLocation = [view convertPoint:[view viewRect:NSMakeRect(500, 220, 0, 0)].origin toView:nil];
    [view draggingEntered:(id)drag];
    settle();
    [view performDragOperation:(id)drag];
    settle();
    CHECK(shows(@"Dropped 2 items") && shows(@"/tmp/two.txt"), @"The dropped files did not arrive");

    page(@"Multi Touch");
    pinch(600, 400, 1);
    turn(600, 400, 90);
    settle();
    CHECK(shows(@"Zoom 2.00") && shows(@"Rotation -1.57"), @"The gestures did not arrive");

    page(@"Screenshot");
    click(@"Take Screenshot");
    [EGViewport(0) draw];
    [NSThread sleepForTimeInterval:0.05];
    settle();
    CHECK(!shows(@"No screenshot taken yet."), @"No screenshot");

    page(@"Widget Gallery");
    click(@"egui on GitHub");
    CHECK([desktop.links.lastObject isEqual:@"https://github.com/emilk/egui"], @"The link went to %@", desktop.links.lastObject);

    // A right click opens a page in a tab of its own.
    [control(@"Filter demos") setAccessibilityValue:@"Sliders"];
    settle();
    NSRect row = control(@"Sliders").place;
    point(NSEventTypeRightMouseDown, NSMidX(row), NSMidY(row), 0, 1);
    point(NSEventTypeRightMouseUp, NSMidX(row), NSMidY(row), 0, 1);
    settle();
    click(@"Open in new tab");
    CHECK(find(@"Close tab Sliders") && find(@"Reset"), @"The page did not open in a new tab");
    click(@"Close tab Sliders");
}
