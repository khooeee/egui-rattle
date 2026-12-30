#import "Window.h"

// The order matches the portable Cursor enum.
static NSCursor *cursorFor(uint32_t kind) {
    NSCursorFrameResizeDirections both = NSCursorFrameResizeDirectionsAll;
    switch (kind) {
        case 1: return NSCursor.IBeamCursor;
        case 2: return NSCursor.pointingHandCursor;
        case 3: return NSCursor.crosshairCursor;
        case 4: return NSCursor.openHandCursor;
        case 5: return NSCursor.closedHandCursor;
        case 6: return [NSCursor frameResizeCursorFromPosition:NSCursorFrameResizePositionRight inDirections:both];
        case 7: return [NSCursor frameResizeCursorFromPosition:NSCursorFrameResizePositionBottom inDirections:both];
        case 8: return NSCursor.operationNotAllowedCursor;
        case 9: return NSCursor.dragCopyCursor;
        case 10: return NSCursor.contextualMenuCursor;
        case 11: return NSCursor.IBeamCursorForVerticalLayout;
        case 12: return NSCursor.zoomInCursor;
        case 13: return NSCursor.zoomOutCursor;
        case 14: return [NSCursor frameResizeCursorFromPosition:NSCursorFrameResizePositionBottomRight inDirections:both];
        case 15: return [NSCursor frameResizeCursorFromPosition:NSCursorFrameResizePositionBottomLeft inDirections:both];
        case 16: return NSCursor.dragLinkCursor;
        default: return NSCursor.arrowCursor;
    }
}

void eg_cursor(uint32_t viewport, uint32_t kind) {
    EGView *view = EGViewport(viewport);
    if (view.cursorKind == kind) return;
    view.cursorKind = kind;
    // Never change the pointer while another window or app owns it.
    if (view.window.isKeyWindow && NSPointInRect(view.pointer, view.bounds)) [cursorFor(kind) set];
}

@implementation EGView (Pointer)
- (void)cursorUpdate:(NSEvent *)e { [cursorFor(self.cursorKind) set]; }

- (void)gesture:(NSEvent *)e kind:(uint32_t)kind delta:(float)delta {
    CGPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    p.y = NSHeight(self.bounds) - p.y;
    self.pointer = p;
    [self send:(EGEvent){.kind=kind, .x=p.x, .y=p.y, .delta=delta} text:nil];
}
- (void)magnifyWithEvent:(NSEvent *)e {
    [self gesture:e kind:Zoom delta:MAX(0.1, 1 + e.magnification)];
}
- (void)smartMagnifyWithEvent:(NSEvent *)e { [self gesture:e kind:Zoom delta:2]; }
// AppKit counts counterclockwise degrees. The canvas has y pointing down.
- (void)rotateWithEvent:(NSEvent *)e { [self gesture:e kind:Rotate delta:-e.rotation * M_PI / 180]; }
@end
