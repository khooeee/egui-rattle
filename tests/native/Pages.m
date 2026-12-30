#import "Native.h"

static uint32_t seed;
static uint32_t roll(uint32_t below) {
    seed ^= seed << 13;
    seed ^= seed >> 17;
    seed ^= seed << 5;
    return seed % below;
}

// One random action on the open page, as a hurried user might do it.
static void act(void) {
    CGFloat x = 240 + roll(770), y = 60 + roll(685);
    static const uint16_t keys[] = {123, 124, 125, 126, 48, 49, 36, 51, 116, 121, 115, 119};
    switch (roll(8)) {
        case 0: case 1: case 2:
            point(NSEventTypeMouseMoved, x, y, 0, 0);
            point(NSEventTypeLeftMouseDown, x, y, 0, 1 + roll(3));
            if (roll(2)) point(NSEventTypeLeftMouseDragged, 240 + roll(770), 60 + roll(685), 0, 1);
            point(NSEventTypeLeftMouseUp, x, y, 0, 1);
            break;
        case 3:
            point(NSEventTypeRightMouseDown, x, y, 0, 1);
            point(NSEventTypeRightMouseUp, x, y, 0, 1);
            break;
        case 4: wheel(x, y, (int)roll(600) - 300); break;
        case 5: [EGViewport(0) insertText:@[@"a", @"7", @"é", @"🙂", @"-", @"."][roll(6)]]; break;
        default: {
            uint16_t code = keys[roll(12)];
            NSEventModifierFlags flags[] = {0, 0, NSEventModifierFlagShift, NSEventModifierFlagOption};
            press(code, code == 49 ? @" " : @"\uF700", flags[roll(4)]);
        }
    }
}

// Leave menus, dialogs and text fields before the next page.
static void leave(NSString *name) {
    for (int i = 0; i < 6 && !find(@"Filter demos"); i++) {
        press(53, @"\e", 0);
        settle();
    }
    CHECK(find(@"Filter demos"), @"%@: stuck in a dialog", name);
}

static int setting(const char *name, int usual) {
    const char *text = getenv(name);
    return text ? atoi(text) : usual;
}

// Several copies of the test can share the pages between them.
void checkPages(void) {
    int rounds = setting("ROUNDS", 60), part = setting("PART", 0), parts = setting("PARTS", 1);
    [control(@"Filter demos") setAccessibilityValue:@""];
    settle();
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    // Only the visible part of the list is accessible, so scroll through it.
    for (int i = 0; i < 12; i++) {
        for (EGControl *c in EGViewport(0).controlOrder)
            if (NSMaxX(c.place) < 230 && NSHeight(c.place) == 26 && ![names containsObject:c.accessibilityLabel])
                [names addObject:c.accessibilityLabel];
        wheel(100, 400, 200);
        settle();
    }
    CHECK(names.count == 45, @"Found %lu pages", names.count);
    for (NSString *name in names) {
        if ((int)[names indexOfObject:name] % parts != part) continue;
        page(name);
        checkTree(name);
        seed = 0x9e3779b9u ^ (uint32_t)[names indexOfObject:name] * 2654435761u ^ (uint32_t)rounds * 40503u;
        for (int i = 0; i < rounds; i++) {
            act();
            // Input often arrives faster than frames.
            if (i % 3 == 2) [EGViewport(0) draw];
        }
        settle();
        checkTree(name);
        leave(name);
    }
    CHECK(!unnamed.count, @"Controls without a name:\n%@", [unnamed.array componentsJoinedByString:@"\n"]);
    printf("Random input on every page passed, part %d of %d\n", part + 1, parts);
}
