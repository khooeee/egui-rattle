#import "Native.h"

static NSString *const FIELD = @"Write something here";

// Typing, selecting, copying and composing in a real text field.
void checkText(void) {
    page(@"Widget Gallery");
    wheel(500, 300, -900);
    settle();
    click(FIELD);
    EGView *view = EGViewport(0);
    EGControl *field = control(FIELD);
    CHECK(field.focused && view.accessibilityFocusedUIElement == field, @"The field did not take the focus");
    // Which letters these are depends on the keyboard layout.
    strike(4);
    strike(34);
    settle();
    CHECK([value(FIELD) length] == 2, @"Two typed letters gave \"%@\"", value(FIELD));
    press(51, @"\x7f", 0);
    press(51, @"\x7f", 0);
    type(@"Hello 🙂");
    CHECK([value(FIELD) isEqual:@"Hello 🙂"], @"Typed text is \"%@\"", value(FIELD));
    press(51, @"\x7f", 0);
    press(123, @"\uF702", NSEventModifierFlagOption);
    type(@"dear ");
    CHECK([value(FIELD) isEqual:@"dear Hello "], @"Editing keys left \"%@\"", value(FIELD));

    press(0, @"a", NSEventModifierFlagCommand);
    press(7, @"x", NSEventModifierFlagCommand);
    settle();
    CHECK([value(FIELD) isEqual:@""], @"Cut left \"%@\"", value(FIELD));
    CHECK([[NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString] isEqual:@"dear Hello "], @"Nothing was cut");
    press(9, @"v", NSEventModifierFlagCommand);
    settle();
    CHECK([value(FIELD) isEqual:@"dear Hello "], @"Paste gave \"%@\"", value(FIELD));
    press(6, @"z", NSEventModifierFlagCommand);
    settle();
    CHECK([value(FIELD) isEqual:@""], @"Undo gave \"%@\"", value(FIELD));

    // An input method marks its text, changes it, then commits it.
    [view setMarkedText:@"に" selectedRange:NSMakeRange(1, 0) replacementRange:NSMakeRange(NSNotFound, 0)];
    [view setMarkedText:@"にほん" selectedRange:NSMakeRange(3, 0) replacementRange:NSMakeRange(NSNotFound, 0)];
    settle();
    CHECK(view.hasMarkedText && view.markedRange.length == 3, @"The marked text was lost");
    NSRect caret = [view firstRectForCharacterRange:view.markedRange actualRange:NULL];
    CHECK(NSIntersectsRect(caret, field.accessibilityFrame), @"The input method's window would open elsewhere");
    type(@"日本");
    CHECK(!view.hasMarkedText && [value(FIELD) isEqual:@"日本"], @"Composing gave \"%@\"", value(FIELD));

    // Assistive apps select and replace text directly.
    [field setAccessibilitySelectedTextRange:NSMakeRange(1, 1)];
    settle();
    CHECK([field.accessibilitySelectedText isEqual:@"本"], @"Selected \"%@\"", field.accessibilitySelectedText);
    [field setAccessibilitySelectedText:@"光"];
    settle();
    CHECK([value(FIELD) isEqual:@"日光"], @"Replacing gave \"%@\"", value(FIELD));
    [field setAccessibilityValue:@"Done"];
    settle();
    CHECK([value(FIELD) isEqual:@"Done"], @"Setting the value gave \"%@\"", value(FIELD));

    // Text in labels can be selected by dragging and copied.
    NSRect label = control(@"Welcome to the widget gallery!").place;
    point(NSEventTypeLeftMouseDown, NSMinX(label) + 1, NSMidY(label), 0, 1);
    point(NSEventTypeLeftMouseDragged, NSMaxX(label) + 40, NSMidY(label), 0, 1);
    point(NSEventTypeLeftMouseUp, NSMaxX(label) + 40, NSMidY(label), 0, 1);
    press(8, @"c", NSEventModifierFlagCommand);
    settle();
    NSString *copied = [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString];
    CHECK([copied isEqual:@"Welcome to the widget gallery!"], @"Copied \"%@\" from a label", copied);
}
