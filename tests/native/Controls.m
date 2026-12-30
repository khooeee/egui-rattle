#import "Native.h"

static EGControl *group(NSAccessibilityRole role) {
    NSMutableArray *next = [EGViewport(0).accessibilityChildren mutableCopy];
    while (next.count) {
        EGControl *c = next.lastObject;
        [next removeLastObject];
        if ([c.accessibilityRole isEqual:role] && c.accessibilityChildren.count) return c;
        [next addObjectsFromArray:c.accessibilityChildren ?: @[]];
    }
    CHECK(NO, @"No group with the role %@", role);
    return nil;
}

// Use each kind of control by pointer and through its accessible actions.
void checkControls(void) {
    click(@"Click me!");
    CHECK([value(@"Checkbox") intValue] == 1, @"A click did not reach the button");
    CHECK([control(@"Checkbox") accessibilityPerformPress], @"The checkbox refused a press");
    settle();
    CHECK([value(@"Checkbox") intValue] == 0, @"A press did not reach the checkbox");

    EGControl *slider = control(@"Slider");
    CHECK([slider.accessibilityMinValue isEqual:@0] && [slider.accessibilityMaxValue isEqual:@360], @"Wrong slider range");
    [slider setAccessibilityValue:@180];
    settle();
    CHECK([value(@"Slider") doubleValue] == 180, @"The slider did not take a value");
    CHECK(control(@"Slider") == slider, @"A redraw replaced the slider's object");
    [slider accessibilityPerformIncrement];
    settle();
    CHECK([value(@"Slider") doubleValue] > 180, @"The slider did not move up");

    // A menu is a group of its own while it is open.
    click(@"Take your pick");
    CHECK(control(@"Take your pick").open, @"The menu did not open");
    EGControl *menu = group(NSAccessibilityMenuRole);
    CHECK(menu.accessibilityChildren.count == 3, @"The menu has %lu items", menu.accessibilityChildren.count);
    CHECK([menu.accessibilityChildren[2] accessibilityPerformPress], @"The menu item refused a press");
    settle();
    CHECK(!control(@"Take your pick").open, @"The menu stayed open");
    CHECK([control(@"Take your pick").text isEqual:@"Third"], @"The menu item was not chosen");
    click(@"Take your pick");
    press(53, @"\e", 0);
    settle();
    CHECK(!control(@"Take your pick").open, @"Escape did not close the menu");

    // The pointer and the reading order agree on what is where.
    EGControl *button = control(@"Reset");
    NSRect frame = button.accessibilityFrame;
    CHECK([EGViewport(0) accessibilityHitTest:NSMakePoint(NSMidX(frame), NSMidY(frame))] == button, @"Wrong hit test");

    // Scrolling moves the rows, and zooming keeps the pointer on target.
    CGFloat before = NSMinY(control(@"Slider").place);
    wheel(500, 300, 60);
    settle();
    CHECK(NSMinY(control(@"Slider").place) == before - 60, @"Scrolling moved by %g", before - NSMinY(control(@"Slider").place));
    press(24, @"=", NSEventModifierFlagCommand);
    settle();
    CHECK(fabs(EGZoom() - 1.1) < 0.001, @"Command and plus did not zoom");
    CHECK(fabs(NSWidth(control(@"Reset").accessibilityFrame) - 1.1 * NSWidth(control(@"Reset").place)) < 0.01, @"Wrong zoomed frame");
    click(@"Reset");
    CHECK([value(@"Slider") doubleValue] == 42, @"The zoomed click missed");
    press(29, @"0", NSEventModifierFlagCommand);
    settle();
    CHECK(EGZoom() == 1, @"Command and zero did not restore the size");
    checkTree(@"Widget Gallery");

    page(@"Modals");
    click(@"Open User Modal");
    EGControl *dialog = group(NSAccessibilityGroupRole);
    CHECK([dialog.accessibilitySubrole isEqual:NSAccessibilityDialogSubrole], @"The dialog is not a dialog");
    CHECK(!find(@"Filter demos"), @"An open dialog does not hide the window");
    press(53, @"\e", 0);
    settle();
    CHECK(find(@"Filter demos"), @"Escape did not close the dialog");
}
