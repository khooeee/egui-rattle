#import "Window.h"

// AppKit may query the result of an edit before the next Metal frame.
@interface EGComposition : NSObject
@property (nonatomic, copy) NSString *text;
@property (nonatomic) NSRange selection;
@property (nonatomic) NSRange mark;
- (EGEvent)update:(NSString *)string selection:(NSRange)selection
       replacing:(NSRange)range marked:(BOOL)marked;
- (void)cancel;
@end
