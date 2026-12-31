#import "Native.h"

// Keys that go through the Mac's own keyboard handling, into an empty field
// that has the focus. Leaves the field empty.
void checkKeyboard(NSString *field) {
    EGView *view = EGViewport(0);
    [view.inputContext activate];

    // Which letters these are depends on the keyboard layout.
    strike(4);
    strike(34);
    CHECK([value(field) length] == 2, @"Two typed letters gave \"%@\"", value(field));
    strike(51);
    strike(51);
    CHECK([value(field) isEqual:@""], @"Delete left \"%@\"", value(field));

    if (strikeAccent()) {
        CHECK(view.hasMarkedText, @"The accent was gone before its letter");
        strike(14);
        CHECK([value(field) isEqual:@"é"], @"Option-E, E gave \"%@\"", value(field));
        // macOS finishes the accent and leaves these keys to the app.
        strikeAccent();
        strike(51);
        CHECK([value(field) isEqual:@"é"], @"Option-E, Delete gave \"%@\"", value(field));
        strikeAccent();
        strike(123);
        strike(14);
        CHECK([value(field) isEqual:@"ée´"], @"Option-E, Left, E gave \"%@\"", value(field));
    } else puts("Accents skipped, this keyboard layout has no accent on Option-E");

    [view.inputContext deactivate];
    settle();
    [control(field) setAccessibilityValue:@""];
    settle();
}
