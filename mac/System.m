#import "Window.h"

// One zoom for every window. Rattle sees smaller points, and the painter
// scales them back up, so text stays sharp.
static CGFloat zoom = 1;

CGFloat EGZoom(void) { return zoom; }

void eg_zoom(float value) {
    if (value <= 0 || value == (float)zoom) return;
    zoom = value;
    EGRedrawAll();
}

// Bit 0 is a light appearance, bit 1 a request for less motion.
uint32_t eg_system(void) {
    NSAppearanceName name = [NSApp.effectiveAppearance
        bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
    BOOL light = ![name isEqual:NSAppearanceNameDarkAqua];
    BOOL still = NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    return (light ? 1 : 0) | (still ? 2 : 0);
}

@implementation EGSystem
- (instancetype)init {
    self = [super init];
    [NSApp addObserver:self forKeyPath:@"effectiveAppearance" options:0 context:NULL];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(redraw:)
        name:NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification object:nil];
    return self;
}
- (void)dealloc {
    [NSApp removeObserver:self forKeyPath:@"effectiveAppearance"];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
}
- (void)redraw:(NSNotification *)note { EGRedrawAll(); }
- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    EGRedrawAll();
}
@end

@implementation EGView (Coordinates)
- (CGSize)logicalSize {
    return CGSizeMake(NSWidth(self.bounds) / zoom, NSHeight(self.bounds) / zoom);
}
- (CGPoint)logicalPoint:(NSPoint)inWindow {
    CGPoint p = [self convertPoint:inWindow fromView:nil];
    return CGPointMake(p.x / zoom, (NSHeight(self.bounds) - p.y) / zoom);
}
- (NSRect)viewRect:(NSRect)r {
    return NSMakeRect(NSMinX(r) * zoom, NSHeight(self.bounds) - NSMaxY(r) * zoom, NSWidth(r) * zoom, NSHeight(r) * zoom);
}
@end
