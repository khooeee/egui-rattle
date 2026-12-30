#import <AppKit/AppKit.h>
#import <MetalKit/MetalKit.h>

// Coordinates are logical points, with the origin at the top left.
typedef struct {
    uint32_t kind, key;
    float x, y, delta;
    uint32_t modifiers, time_ms;
    uint32_t replace_at, replace_len, mark_at, mark_len;
} EGEvent;

enum { Paint, Move, Down, Up, Wheel, Key, Text, Blur, Mark };
enum { Backspace = 1, Delete, Left, Right, Home, End, Tab, Enter, Escape,
       SelectAll, Copy, Cut, UpKey, DownKey, SpaceKey, UndoKey, RedoKey };
typedef void (*Frame)(void *, EGEvent, float, float, const char *, size_t);

@interface EGView : MTKView <MTKViewDelegate, NSWindowDelegate>
@property void *state;
@property Frame frameFn;
@property (nonatomic) CGPoint pointer;
- (void)send:(EGEvent)event text:(NSString *)text;
@end
