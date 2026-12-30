#import "Window.h"
#import "Painter.h"

@interface EGControl : NSAccessibilityElement
@property (nonatomic, weak) EGView *view;
@property (nonatomic) uint32_t widget;
@property (nonatomic) BOOL focused;
@end

@implementation EGControl
- (BOOL)sendAction:(uint32_t)action {
    if (!self.widget || !self.view || !self.accessibilityEnabled) return NO;
    [self.view.window makeFirstResponder:self.view];
    [self.view send:(EGEvent){.kind=Access, .key=self.widget, .modifiers=action} text:nil];
    return YES;
}
- (BOOL)isAccessibilityFocused { return self.focused; }
- (void)setAccessibilityFocused:(BOOL)focused {
    if (focused && !self.focused) [self sendAction:0];
}
- (BOOL)accessibilityPerformPress {
    BOOL editing = [self.accessibilityRole isEqual:NSAccessibilityTextFieldRole] ||
                   [self.accessibilityRole isEqual:NSAccessibilityTextAreaRole];
    return [self sendAction:editing ? 0 : 1];
}
- (BOOL)accessibilityPerformIncrement { return [self sendAction:2]; }
- (BOOL)accessibilityPerformDecrement { return [self sendAction:3]; }
- (BOOL)isAccessibilitySelectorAllowed:(SEL)selector {
    if (selector == @selector(accessibilityPerformIncrement) ||
        selector == @selector(accessibilityPerformDecrement))
        return [self.accessibilityRole isEqual:NSAccessibilitySliderRole];
    if (selector == @selector(accessibilityPerformPress)) return self.widget != 0;
    if (selector == @selector(setAccessibilitySelectedTextRange:) || selector == @selector(setAccessibilitySelectedText:) ||
        selector == @selector(accessibilitySelectedTextRange) || selector == @selector(accessibilityStringForRange:) ||
        selector == @selector(accessibilityNumberOfCharacters) || selector == @selector(accessibilitySelectedText))
        return [self.accessibilityRole isEqual:NSAccessibilityTextFieldRole] ||
               [self.accessibilityRole isEqual:NSAccessibilityTextAreaRole];
    return [super isAccessibilitySelectorAllowed:selector];
}
@end

// The focused editor publishes its text and selection for input methods too.
@implementation EGControl (Editing)
- (BOOL)isEditor {
    return [self.accessibilityRole isEqual:NSAccessibilityTextFieldRole] ||
           [self.accessibilityRole isEqual:NSAccessibilityTextAreaRole];
}
- (NSString *)words { return [self.accessibilityValue isKindOfClass:NSString.class] ? self.accessibilityValue : @""; }
- (void)setText:(NSString *)text action:(uint32_t)action range:(NSRange)range {
    if (!self.isEditor || !self.widget || !self.accessibilityEnabled) return;
    [self.view.window makeFirstResponder:self.view];
    [self.view send:(EGEvent){.kind=Access, .key=self.widget, .modifiers=action,
        .replace_at=(uint32_t)range.location, .replace_len=(uint32_t)range.length} text:text];
}
- (NSInteger)accessibilityNumberOfCharacters { return self.words.length; }
- (NSRange)accessibilitySelectedTextRange {
    NSRange range = self.focused && self.isEditor ? self.view.selectedRange : NSMakeRange(0, 0);
    return range.location == NSNotFound ? NSMakeRange(0, 0) : range;
}
- (void)setAccessibilitySelectedTextRange:(NSRange)range { [self setText:nil action:4 range:range]; }
- (NSString *)accessibilityStringForRange:(NSRange)range {
    NSUInteger n = self.words.length;
    if (range.location > n) return nil;
    return [self.words substringWithRange:NSMakeRange(range.location, MIN(range.length, n - range.location))];
}
- (NSString *)accessibilitySelectedText { return [self accessibilityStringForRange:self.accessibilitySelectedTextRange]; }
- (void)setAccessibilitySelectedText:(NSString *)text { [self setText:text action:6 range:NSMakeRange(0, 0)]; }
- (NSRange)accessibilityVisibleCharacterRange { return NSMakeRange(0, self.words.length); }
- (NSInteger)accessibilityLineForIndex:(NSInteger)index {
    NSString *before = [self accessibilityStringForRange:NSMakeRange(0, index)];
    return [before componentsSeparatedByString:@"\n"].count - 1;
}
- (NSInteger)accessibilityInsertionPointLineNumber {
    return [self accessibilityLineForIndex:self.accessibilitySelectedTextRange.location];
}
- (NSRect)accessibilityFrameForRange:(NSRange)range {
    if (!self.focused || !self.isEditor) return self.accessibilityFrame;
    return [self.view firstRectForCharacterRange:range actualRange:NULL];
}
@end

static NSAccessibilityRole roleName(uint32_t kind) {
    switch (kind) {
        case 2: return NSAccessibilityCheckBoxRole;
        case 3: return NSAccessibilityTextFieldRole;
        case 4: return NSAccessibilitySliderRole;
        case 5: return NSAccessibilityLinkRole;
        case 6: return NSAccessibilityRadioButtonRole;
        case 7: return NSAccessibilityTextAreaRole;
        case 8: return NSAccessibilityStaticTextRole;
        case 9: return NSAccessibilityPopUpButtonRole;
        case 10: return NSAccessibilityRadioButtonRole;
        case 11: return NSAccessibilityImageRole;
        default: return NSAccessibilityButtonRole;
    }
}

// Keep existing objects alive across repaints for VoiceOver's navigation cursor.
void eg_access_begin(uint32_t identifier) {
    EGView *view = EGViewport(identifier);
    view.nextControls = [NSMutableDictionary dictionary];
    view.nextChildren = [NSMutableArray array];
}

void eg_access(uint32_t identifier, uint32_t widget, uint32_t kind, uint32_t row, uint32_t flags,
               EGRect rect, const uint8_t *label, size_t n, const uint8_t *value, size_t m) {
    EGView *view = EGViewport(identifier);
    NSNumber *key = widget ? @(widget) : @(UINT32_MAX + (uint64_t)view.nextChildren.count + 1);
    EGControl *control = view.controls[key];
    if (!control || ![control.accessibilityRole isEqual:roleName(kind)]) {
        control = [EGControl new];
        control.view = view;
        control.widget = widget;
        control.accessibilityParent = view;
        control.accessibilityRole = roleName(kind);
        control.accessibilityElement = YES;
        if (kind == 10) control.accessibilitySubrole = NSAccessibilityTabButtonSubrole;
    }
    control.accessibilityFrameInParentSpace =
        NSMakeRect(rect.x, NSHeight(view.bounds)-rect.y-rect.h, rect.w, rect.h);
    control.accessibilityLabel = [[NSString alloc] initWithBytes:label length:n encoding:NSUTF8StringEncoding];
    control.accessibilityEnabled = (flags & 1) != 0;
    NSString *text = [[NSString alloc] initWithBytes:value length:m encoding:NSUTF8StringEncoding];
    id val = (kind == 2 || kind == 6 || kind == 10) ? (id)@(text.intValue) : text;
    BOOL changed = control.accessibilityValue && ![control.accessibilityValue isEqual:val];
    control.accessibilityValue = val;
    BOOL focused = (flags & 2) != 0;
    BOOL gained = focused && !control.focused;
    control.focused = focused;
    // A row precedes its visible cells. Keep the controls independently
    // navigable and associate them with the row for accessibility clients.
    control.accessibilityLinkedUIElements = nil;
    EGControl *owner = row ? view.nextControls[@(row)] : nil;
    if (owner && owner != control) {
        NSArray *linked = owner.accessibilityLinkedUIElements ?: @[];
        owner.accessibilityLinkedUIElements = [linked arrayByAddingObject:control];
    }
    view.nextControls[key] = control;
    [view.nextChildren addObject:control];
    if (gained) NSAccessibilityPostNotification(control, NSAccessibilityFocusedUIElementChangedNotification);
    if (changed) NSAccessibilityPostNotification(control, NSAccessibilityValueChangedNotification);
}

void eg_access_end(uint32_t identifier) {
    EGView *view = EGViewport(identifier);
    BOOL changed = ![view.accessibilityChildren isEqualToArray:view.nextChildren];
    view.controls = view.nextControls;
    view.accessibilityChildren = view.nextChildren;
    view.nextControls = nil;
    view.nextChildren = nil;
    if (changed) NSAccessibilityPostNotification(view, NSAccessibilityLayoutChangedNotification);
}
