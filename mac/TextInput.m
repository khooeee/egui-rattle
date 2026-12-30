#import "Composition.h"
#import "Painter.h"

typedef struct {
    uint32_t owner, start, end, marked_start, marked_end;
    EGRect caret;
} EGTextInput;

static NSString *plain(id text) {
    return [text isKindOfClass:NSAttributedString.class] ? [text string] : text;
}

@implementation EGView (TextInput)
- (NSRange)selectedRange {
    return self.editorID ? self.composition.selection : NSMakeRange(NSNotFound, 0);
}
- (NSRange)markedRange { return self.composition.mark; }
- (BOOL)hasMarkedText { return self.markedRange.length != 0; }
- (NSArray *)validAttributesForMarkedText { return @[]; }

- (void)insertText:(id)value replacementRange:(NSRange)range {
    NSString *s = plain(value);
    EGEvent event = [self.composition update:s selection:NSMakeRange(0, 0) replacing:range marked:NO];
    [self send:event text:s];
}

- (void)setMarkedText:(id)value selectedRange:(NSRange)selected replacementRange:(NSRange)range {
    NSString *s = plain(value);
    EGEvent event = [self.composition update:s selection:selected replacing:range marked:YES];
    [self send:event text:s];
}

- (void)unmarkText {
    if (!self.hasMarkedText) return;
    NSString *s = [self.composition.text substringWithRange:self.markedRange];
    [self insertText:s replacementRange:NSMakeRange(NSNotFound, 0)];
}

- (void)cancelComposition {
    if (!self.hasMarkedText) return;
    [self.composition cancel];
    [self send:(EGEvent){.kind=Mark} text:@""];
    [self.inputContext discardMarkedText];
}

- (NSAttributedString *)attributedSubstringForProposedRange:(NSRange)range actualRange:(NSRangePointer)actual {
    NSString *s = self.composition.text;
    if (!self.editorID || range.location > s.length) {
        if (actual) *actual = NSMakeRange(NSNotFound, 0);
        return nil;
    }
    range.length = MIN(range.length, s.length - range.location);
    if (actual) *actual = range;
    return [[NSAttributedString alloc] initWithString:[s substringWithRange:range]];
}

- (NSRect)firstRectForCharacterRange:(NSRange)range actualRange:(NSRangePointer)actual {
    if (actual) *actual = self.selectedRange;
    if (!self.editorID) return NSZeroRect;
    NSRect rect = self.caret;
    rect.origin.y = NSHeight(self.bounds) - NSMaxY(rect);
    return [self.window convertRectToScreen:[self convertRect:rect toView:nil]];
}

- (NSUInteger)characterIndexForPoint:(NSPoint)point {
    NSRect rect = [self firstRectForCharacterRange:self.selectedRange actualRange:NULL];
    return NSPointInRect(point, NSInsetRect(rect, -4, 0)) ? self.selectedRange.location : NSNotFound;
}
@end

// Only synchronize after draining the queued events. Replaying intermediate
// frames here would overwrite newer text already supplied by the input method.
void eg_text_input(uint32_t identifier, const EGTextInput *state, const uint8_t *bytes, size_t len) {
    EGView *view = EGViewport(identifier);
    if (![view isKindOfClass:EGView.class]) return;
    EGComposition *c = view.composition;
    if (c.mark.length && state->marked_start == state->marked_end) {
        [c cancel];
        [view.inputContext discardMarkedText];
    }
    view.editorID = state->owner;
    c.text = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding] ?: @"";
    c.selection = NSMakeRange(state->start, state->end - state->start);
    c.mark = state->marked_start == state->marked_end ? NSMakeRange(NSNotFound, 0)
        : NSMakeRange(state->marked_start, state->marked_end - state->marked_start);
    EGRect r = state->caret;
    NSRect rect = NSMakeRect(r.x, r.y, r.w, r.h);
    if (!NSEqualRects(view.caret, rect)) {
        view.caret = rect;
        [view.inputContext invalidateCharacterCoordinates];
    }
}
