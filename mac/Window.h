#import <AppKit/AppKit.h>
#import <MetalKit/MetalKit.h>

// Coordinates are logical points, with the origin at the top left.
typedef struct {
    uint32_t kind, key;
    float x, y, delta;
    uint32_t modifiers, time_ms;
} EGEvent;

enum { Paint, Move, Down, Up, Wheel, Key, Text, Blur };
enum { Backspace = 1, Delete, Left, Right, Home, End, Tab, Enter, Escape,
       SelectAll, Copy, Cut, UpKey, DownKey, SpaceKey };
typedef void (*Frame)(void *, EGEvent, float, float, const char *, size_t);

@interface EGView : MTKView <MTKViewDelegate, NSWindowDelegate>
@property void *state;
@property Frame frameFn;
@property (nonatomic) CGPoint pointer;
- (void)send:(EGEvent)event text:(NSString *)text;
@end
