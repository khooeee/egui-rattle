#import <AppKit/AppKit.h>
#import <MetalKit/MetalKit.h>

// Coordinates are logical points, with the origin at the top left.
typedef struct {
    uint32_t kind, viewport, key;
    float x, y, delta;
    uint32_t modifiers, time_ms;
    uint32_t replace_at, replace_len, mark_at, mark_len;
    uint32_t clicks;
    float delta_x;
} EGEvent;

enum { Paint, Move, Down, Up, Wheel, Key, Text, Blur, Mark, ViewportClosed, Access,
       AuxDown, AuxUp, Zoom, Rotate, FilesOver, FilesDropped, FilesChosen, Screenshot, KeyState };
enum { Backspace = 1, Delete, Left, Right, Home, End, Tab, Enter, Escape,
       SelectAll, Copy, Cut, UpKey, DownKey, SpaceKey, UndoKey, RedoKey, PageUpKey, PageDownKey, PasteKey,
       F1Key = 32 };
typedef void (*Frame)(void *, EGEvent, float, float, const char *, size_t);

@class EGComposition;
@interface EGView : MTKView <MTKViewDelegate, NSWindowDelegate>
@property void *state;
@property Frame frameFn;
@property (nonatomic) uint32_t viewport;
@property (nonatomic) CFTimeInterval wakeAt;
@property (nonatomic) BOOL measuring;
@property (nonatomic, copy) NSString *snapshotPath;
@property (nonatomic, strong) NSDictionary *controls;
@property (nonatomic, strong) NSMutableDictionary *nextControls;
@property (nonatomic, strong) NSMutableArray *nextChildren;
@property (nonatomic) CGPoint pointer;
@property (nonatomic, strong) EGComposition *composition;
@property (nonatomic) uint32_t editorID;
@property (nonatomic) NSRect caret;
@property (nonatomic) uint32_t cursorKind;
// The screenshot request in progress, and the last captured frame.
@property (nonatomic) uint32_t captureRequest;
@property (nonatomic) BOOL capturing;
@property (nonatomic, strong) id<MTLTexture> captured;
- (void)send:(EGEvent)event text:(NSString *)text;
@end

uint32_t EGModifiers(NSEvent *event);
// The named key for a physical key, or zero.
uint32_t EGKeyCode(uint16_t code);

EGView *EGViewport(uint32_t identifier);
void EGWindowClosed(uint32_t identifier);

@interface EGView (TextInput) <NSTextInputClient>
- (void)cancelComposition;
@end
