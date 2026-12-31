#import "Native.h"

// Runs inside the real event loop, started before the app begins.
void eg_test_native(void) {
    EGDesktop *desktop = EGQuiet();
    CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopDefaultMode, ^{
        settle();
        if (!getenv("PART") || !strcmp(getenv("PART"), "0")) {
            checkControls();
            printf("Pointer, keyboard, menus, dialogs and accessible actions passed\n");
            checkText();
            printf("Typing, clipboard, composing and text selection passed\n");
            checkAway(desktop);
            checkWindows(desktop);
            printf("Windows, files, gestures, screenshots and links passed\n");
        }
        checkPages();
        // The app refuses the first request to quit.
        [NSApp terminate:nil];
        settle();
        CHECK(EGViewport(0), @"The app could not stay open");
        [NSApp terminate:nil];
    });
}
