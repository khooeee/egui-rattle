#import "Composition.h"

void eg_edit(uint32_t viewport, uint32_t key);

uint32_t EGModifiers(NSEvent *e) {
    NSEventModifierFlags f = e.modifierFlags;
    return ((f & NSEventModifierFlagShift) ? 1 : 0) |
           ((f & NSEventModifierFlagOption) ? 2 : 0) |
           ((f & NSEventModifierFlagCommand) ? 4 : 0) |
           ((f & NSEventModifierFlagControl) ? 8 : 0);
}

uint32_t EGKeyCode(uint16_t code) {
    switch (code) {
        case 51: return Backspace;
        case 117: return Delete;
        case 123: return Left;
        case 124: return Right;
        case 126: return UpKey;
        case 125: return DownKey;
        case 115: return Home;
        case 119: return End;
        case 116: return PageUpKey;
        case 121: return PageDownKey;
        case 48: return Tab;
        case 36: case 76: return Enter;
        case 53: return Escape;
        case 49: return SpaceKey;
    }
    const uint16_t functions[] = { 122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111 };
    for (uint32_t i = 0; i < 12; i++) if (functions[i] == code) return F1Key + i;
    return 0;
}

// Letters and symbols are 256 plus their lowercase character.
static uint32_t letter(NSEvent *e) {
    NSString *s = e.charactersIgnoringModifiers.lowercaseString;
    unichar c = s.length == 1 ? [s characterAtIndex:0] : 0;
    return c > 32 && c < 127 ? 256 + c : 0;
}

static uint32_t command(NSEvent *e) {
    NSString *s = e.charactersIgnoringModifiers.lowercaseString;
    if ([s isEqual:@"z"]) return (e.modifierFlags & NSEventModifierFlagShift) ? RedoKey : UndoKey;
    if ([s isEqual:@"a"]) return SelectAll;
    if ([s isEqual:@"c"]) return Copy;
    if ([s isEqual:@"x"]) return Cut;
    switch (EGKeyCode(e.keyCode)) {
        case Left: return Home;
        case Right: return End;
        case SpaceKey: return 0;
        case 0: return letter(e);
        default: return EGKeyCode(e.keyCode);
    }
}

@implementation EGView (Keyboard)
- (void)key:(NSEvent *)e down:(BOOL)down {
    uint32_t key = EGKeyCode(e.keyCode) ?: letter(e);
    if (key && !(down && e.isARepeat))
        [self send:(EGEvent){.kind=KeyState, .key=key, .delta=down, .modifiers=EGModifiers(e)} text:nil];
}
- (void)keyUp:(NSEvent *)e { [self key:e down:NO]; }
- (void)keyDown:(NSEvent *)e {
    BOOL chord = (e.modifierFlags & NSEventModifierFlagCommand) != 0;
    self.pressed = e;
    if (self.hasMarkedText) {
        if (!chord) {
            [self interpretKeyEvents:@[e]];
            return;
        }
        [self cancelComposition];
    }
    // macOS never reports the release of a key held with Command.
    if (!chord) [self key:e down:YES];
    uint32_t key;
    if (chord) {
        if ([e.charactersIgnoringModifiers.lowercaseString isEqual:@"v"]) {
            eg_edit(self.viewport, PasteKey);
            return;
        }
        key = command(e);
        if (!key) { [super keyDown:e]; return; }
    } else if ([e.characters isEqual:@" "]) {
        [self send:(EGEvent){.kind=Text, .key=SpaceKey} text:@" "];
        return;
    } else {
        key = EGKeyCode(e.keyCode);
        if (!key || key == SpaceKey) { [self interpretKeyEvents:@[e]]; return; }
    }
    [self send:(EGEvent){.kind=Key, .key=key, .modifiers=EGModifiers(e)} text:nil];
}
// An input method that is done with its text leaves keys like Return and
// Delete to the app.
- (void)doCommandBySelector:(SEL)command {
    uint32_t key = EGKeyCode(self.pressed.keyCode);
    if (key) [self send:(EGEvent){.kind=Key, .key=key, .modifiers=EGModifiers(self.pressed)} text:nil];
    else [super doCommandBySelector:command];
}
@end
