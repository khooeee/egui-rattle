#import "Control.h"

@implementation EGControl
- (BOOL)sendAction:(uint32_t)action text:(NSString *)text {
    if (!self.widget || !self.view || !self.accessibilityEnabled) return NO;
    [self.view.window makeFirstResponder:self.view];
    [self.view send:(EGEvent){.kind=Access, .key=self.widget, .modifiers=action} text:text];
    return YES;
}
- (BOOL)isEditor {
    return [self.accessibilityRole isEqual:NSAccessibilityTextFieldRole] ||
           [self.accessibilityRole isEqual:NSAccessibilityTextAreaRole];
}
- (NSRect)accessibilityFrame {
    EGView *view = self.view;
    if (!view.window) return NSZeroRect;
    return [view.window convertRectToScreen:[view convertRect:[view viewRect:self.place] toView:nil]];
}
- (BOOL)isAccessibilityFocused { return self.focused; }
- (void)setAccessibilityFocused:(BOOL)focused {
    if (focused && !self.focused) [self sendAction:0 text:nil];
}
- (BOOL)accessibilityPerformPress { return [self sendAction:self.isEditor ? 0 : 1 text:nil]; }
- (BOOL)accessibilityPerformIncrement { return [self sendAction:2 text:nil]; }
- (BOOL)accessibilityPerformDecrement { return [self sendAction:3 text:nil]; }
- (BOOL)isAccessibilityExpanded { return self.open; }
- (void)setAccessibilityExpanded:(BOOL)open {
    if (self.expandable && open != self.open) [self sendAction:1 text:nil];
}
- (NSString *)accessibilityValueDescription { return self.ranged ? self.text : nil; }
- (void)setAccessibilityValue:(id)value {
    // The host sets the value through the same property as assistive apps.
    if (self.view.nextControls) [super setAccessibilityValue:value];
    else if (self.ranged) [self sendAction:7 text:[value description]];
    else if (self.isEditor) [self replaceAll:[value description]];
}
- (BOOL)isAccessibilitySelectorAllowed:(SEL)selector {
    BOOL slider = [self.accessibilityRole isEqual:NSAccessibilitySliderRole];
    if (selector == @selector(accessibilityPerformIncrement) || selector == @selector(accessibilityPerformDecrement))
        return slider;
    if (selector == @selector(accessibilityPerformPress)) return self.widget != 0 && !slider;
    if (selector == @selector(setAccessibilityValue:))
        return self.accessibilityEnabled && ((self.ranged && slider) || self.isEditor);
    if (selector == @selector(isAccessibilityExpanded) || selector == @selector(setAccessibilityExpanded:))
        return self.expandable;
    if (selector == @selector(accessibilityMinValue) || selector == @selector(accessibilityMaxValue) ||
        selector == @selector(accessibilityValueDescription)) return self.ranged;
    if (selector == @selector(setAccessibilitySelectedTextRange:) || selector == @selector(setAccessibilitySelectedText:) ||
        selector == @selector(accessibilitySelectedTextRange) || selector == @selector(accessibilityStringForRange:) ||
        selector == @selector(accessibilityNumberOfCharacters) || selector == @selector(accessibilitySelectedText))
        return self.isEditor;
    return [super isAccessibilitySelectorAllowed:selector];
}

// The focused editor publishes its text and selection for input methods too.
- (NSString *)words { return [self.accessibilityValue isKindOfClass:NSString.class] ? self.accessibilityValue : @""; }
- (void)setText:(NSString *)text action:(uint32_t)action range:(NSRange)range {
    if (!self.isEditor || !self.widget || !self.accessibilityEnabled) return;
    [self.view.window makeFirstResponder:self.view];
    [self.view send:(EGEvent){.kind=Access, .key=self.widget, .modifiers=action,
        .replace_at=(uint32_t)range.location, .replace_len=(uint32_t)range.length} text:text];
}
- (void)replaceAll:(NSString *)text { [self setText:text action:6 range:NSMakeRange(0, self.words.length)]; }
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
- (void)setAccessibilitySelectedText:(NSString *)text {
    [self setText:text action:6 range:self.accessibilitySelectedTextRange];
}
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
