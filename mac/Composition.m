#import "Composition.h"

static NSRange bounded(NSRange range, NSUInteger length) {
    NSUInteger start = MIN(length, range.location);
    return NSMakeRange(start, MIN(range.length, length - start));
}

@implementation EGComposition {
    NSString *_before;
    NSRange _original;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _text = @"";
        _mark = NSMakeRange(NSNotFound, 0);
    }
    return self;
}

- (void)cancel {
    if (_before) {
        self.text = _before;
        self.selection = _original;
        _before = nil;
    }
    self.mark = NSMakeRange(NSNotFound, 0);
}

- (EGEvent)update:(NSString *)string selection:(NSRange)selection
       replacing:(NSRange)range marked:(BOOL)marked {
    EGEvent event = {.kind=marked ? Mark : Text};
    if (marked && !string.length) {
        [self cancel];
        return event;
    }

    // Rattle still owns the original selection until commit. AppKit sees
    // successive revisions replacing the previous preview at that selection.
    if (self.mark.length) {
        range = self.mark;
    } else if (range.location == NSNotFound) {
        range = self.selection;
    } else {
        range = bounded(range, self.text.length);
        event.replace_at = (uint32_t)range.location + 1;
        event.replace_len = (uint32_t)range.length;
    }
    if (marked && !self.mark.length) {
        _before = self.text;
        _original = range;
    }
    range = bounded(range, self.text.length);
    self.text = [self.text stringByReplacingCharactersInRange:range withString:string];
    if (marked) {
        selection = bounded(selection, string.length);
        self.mark = NSMakeRange(range.location, string.length);
        self.selection = NSMakeRange(range.location + selection.location, selection.length);
        event.mark_at = (uint32_t)selection.location;
        event.mark_len = (uint32_t)selection.length;
    } else {
        _before = nil;
        self.mark = NSMakeRange(NSNotFound, 0);
        self.selection = NSMakeRange(range.location + string.length, 0);
    }
    return event;
}
@end
