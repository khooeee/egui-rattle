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
       AuxDown, AuxUp, Zoom, Rotate, FilesOver, FilesDropped, FilesChosen, Screenshot, KeyState,
       CloseRequested };
enum { Backspace = 1, Delete, Left, Right, Home, End, Tab, Enter, Escape,
       SelectAll, Copy, Cut, UpKey, DownKey, SpaceKey, UndoKey, RedoKey, PageUpKey, PageDownKey, PasteKey,
       F1Key = 32 };
typedef struct {
    float width, height, min_width, min_height, x, y;
    // Resizable, always on top, has a position, content under the title bar.
    uint32_t flags;
    const uint8_t *title;
    size_t title_length;
    const uint8_t *saved;
    size_t saved_length;
} EGWindowOptions;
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
// Every control in drawing order, without the groups.
@property (nonatomic, strong) NSArray *controlOrder;
@property (nonatomic, strong) NSMutableArray *nextOrder;
@property (nonatomic) CGPoint pointer;
@property (nonatomic, strong) EGComposition *composition;
@property (nonatomic) uint32_t editorID;
// The key that an input method is working on.
@property (nonatomic, strong) NSEvent *pressed;
@property (nonatomic) NSRect caret;
@property (nonatomic) uint32_t cursorKind;
// The screenshot request in progress, and the last captured frame.
@property (nonatomic) uint32_t captureRequest;
@property (nonatomic) BOOL capturing;
@property (nonatomic, strong) id<MTLTexture> captured;
- (void)send:(EGEvent)event text:(NSString *)text;
- (void)deliver;
- (void)requestClose;
@end

// Rattle's points start at the top left and get larger with the zoom.
@interface EGView (Coordinates)
- (CGSize)logicalSize;
- (CGPoint)logicalPoint:(NSPoint)inWindow;
- (NSRect)viewRect:(NSRect)rect;
@end

// Redraws when the user changes the system's appearance.
@interface EGSystem : NSObject
@end
CGFloat EGZoom(void);

uint32_t EGModifiers(NSEvent *event);
// The named key for a physical key, or zero.
uint32_t EGKeyCode(uint16_t code);

EGView *EGViewport(uint32_t identifier);
void EGRedrawAll(void);
void EGWindowClosed(uint32_t identifier);
void EGCloseAll(void);
BOOL EGCreateWindow(uint32_t identifier, EGWindowOptions options, NSString *title, NSString *saved,
                    void *state, Frame frame, NSString *snapshot);

@interface EGView (TextInput) <NSTextInputClient>
- (void)cancelComposition;
@end
