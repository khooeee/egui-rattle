#import "../../mac/Control.h"

// Checks for the real Mac host. The app loop, view and Metal layer are the
// ones that every app uses. Only the desktop around them is replaced.
#define CHECK(condition, ...) \
    do { if (!(condition)) EGFail(__FILE__, __LINE__, [NSString stringWithFormat:__VA_ARGS__]); } while (0)

void EGFail(const char *file, int line, NSString *message);

// What the app asked of the desktop.
@interface EGDesktop : NSObject
@property (nonatomic, strong) NSPasteboard *clipboard;
@property (nonatomic, strong) NSMutableArray<NSString *> *links;
@property (nonatomic, strong) NSMutableArray<NSString *> *requests;
@property (nonatomic, copy) void (^sheet)(NSModalResponse);
// Another app is active.
@property (nonatomic) BOOL away;
@end
EGDesktop *EGQuiet(void);

// Let queued work run, then draw every window until it settles.
void settle(void);

EGControl *find(NSString *label);
EGControl *control(NSString *label);
id value(NSString *label);

// Points as the app sees them, from the top left.
void point(NSEventType type, CGFloat x, CGFloat y, NSEventModifierFlags flags, NSInteger clicks);
void click(NSString *label);
void wheel(CGFloat x, CGFloat y, int down);
void press(uint16_t code, NSString *characters, NSEventModifierFlags flags);
void strike(uint16_t code);
BOOL strikeAccent(void);
void type(NSString *text);
void page(NSString *name);

extern NSMutableOrderedSet<NSString *> *unnamed;
void checkTree(NSString *where);
void checkControls(void);
void checkKeyboard(NSString *field);
void checkText(void);
void checkWindows(EGDesktop *desktop);
void checkAway(EGDesktop *desktop);
void checkPages(void);
