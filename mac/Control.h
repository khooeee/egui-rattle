#import "Window.h"

// One accessible control or group. Its frame is in Rattle's points.
@interface EGControl : NSAccessibilityElement
@property (nonatomic, weak) EGView *view;
@property (nonatomic) uint32_t widget;
@property (nonatomic) BOOL focused;
@property (nonatomic) NSRect place;
// Sections, menus and tree rows. A press opens or closes them.
@property (nonatomic) BOOL expandable;
@property (nonatomic) BOOL open;
// Sliders and number fields keep their number next to the text.
@property (nonatomic) BOOL ranged;
@property (nonatomic, copy) NSString *text;
// Collects the children of a group while a frame is published.
@property (nonatomic, strong) NSMutableArray *gathered;
@property (nonatomic) uint32_t group;
- (BOOL)isEditor;
@end
