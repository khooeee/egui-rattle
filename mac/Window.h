#import <AppKit/AppKit.h>
#import <MetalKit/MetalKit.h>

// Coordinates are logical points, with the origin at the top left.
typedef struct {
    uint32_t kind, viewport, key;
    float x, y, delta;
    uint32_t modifiers, time_ms;
    uint32_t replace_at, replace_len, mark_at, mark_len;
} EGEvent;

enum { Paint, Move, Down, Up, Wheel, Key, Text, Blur, Mark, ViewportClosed };
enum { Backspace = 1, Delete, Left, Right, Home, End, Tab, Enter, Escape,
       SelectAll, Copy, Cut, UpKey, DownKey, SpaceKey, UndoKey, RedoKey };
typedef void (*Frame)(void *, EGEvent, float, float, const char *, size_t);

@class EGComposition;
@interface EGView : MTKView <MTKViewDelegate, NSWindowDelegate>
@property void *state;
@property Frame frameFn;
@property (nonatomic) uint32_t viewport;
@property (nonatomic) BOOL scheduled;
@property (nonatomic, copy) NSString *snapshotPath;
@property (nonatomic) CGPoint pointer;
@property (nonatomic, strong) EGComposition *composition;
@property (nonatomic) uint32_t editorID;
@property (nonatomic) NSRect caret;
- (void)send:(EGEvent)event text:(NSString *)text;
@end

EGView *EGViewport(uint32_t identifier);
void EGWindowClosed(uint32_t identifier);

@interface EGView (TextInput) <NSTextInputClient>
- (void)cancelComposition;
@end
