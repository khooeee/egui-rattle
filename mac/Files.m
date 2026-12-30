#import "Window.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSString *string(const uint8_t *bytes, size_t n) {
    return [[NSString alloc] initWithBytes:bytes length:n encoding:NSUTF8StringEncoding] ?: @"";
}

// File names can contain any character except NUL and a slash.
static NSString *joined(NSArray<NSURL *> *urls) {
    NSMutableArray *paths = [NSMutableArray array];
    for (NSURL *url in urls) if (url.path.length) [paths addObject:url.path];
    return [paths componentsJoinedByString:@"\0"];
}

static void present(EGView *view, NSSavePanel *panel, uint32_t request) {
    __weak EGView *weakView = view;
    [panel beginSheetModalForWindow:view.window completionHandler:^(NSModalResponse response) {
        BOOL ok = response == NSModalResponseOK;
        NSArray *urls = !ok ? @[] : [panel isKindOfClass:NSOpenPanel.class] ? ((NSOpenPanel *)panel).URLs : @[panel.URL];
        [weakView send:(EGEvent){.kind=FilesChosen, .key=request} text:joined(urls)];
    }];
}

// A sheet runs its own event loop, so wait until Rattle returns its state.
void eg_open_panel(uint32_t viewport, uint32_t request, uint32_t flags,
                   const uint8_t *title, size_t n, const uint8_t *types, size_t m) {
    NSString *heading = string(title, n), *list = string(types, m);
    dispatch_async(dispatch_get_main_queue(), ^{
        EGView *view = EGViewport(viewport);
        if (!view) return;
        NSOpenPanel *panel = [NSOpenPanel openPanel];
        panel.message = heading;
        panel.allowsMultipleSelection = (flags & 1) != 0;
        panel.canChooseDirectories = (flags & 2) != 0;
        panel.canChooseFiles = !(flags & 2);
        NSMutableArray *allowed = [NSMutableArray array];
        for (NSString *extension in [list componentsSeparatedByString:@"\0"]) {
            UTType *type = extension.length ? [UTType typeWithFilenameExtension:extension] : nil;
            if (type) [allowed addObject:type];
        }
        if (allowed.count) panel.allowedContentTypes = allowed;
        present(view, panel, request);
    });
}

void eg_save_panel(uint32_t viewport, uint32_t request, const uint8_t *name, size_t n) {
    NSString *file = string(name, n);
    dispatch_async(dispatch_get_main_queue(), ^{
        EGView *view = EGViewport(viewport);
        if (!view) return;
        NSSavePanel *panel = [NSSavePanel savePanel];
        panel.nameFieldStringValue = file;
        present(view, panel, request);
    });
}

@implementation EGView (Files)
- (void)files:(id<NSDraggingInfo>)info kind:(uint32_t)kind {
    CGPoint p = [self convertPoint:info.draggingLocation fromView:nil];
    p.y = NSHeight(self.bounds) - p.y;
    self.pointer = p;
    NSArray *urls = [info.draggingPasteboard readObjectsForClasses:@[NSURL.class]
        options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
    [self send:(EGEvent){.kind=kind, .x=p.x, .y=p.y} text:joined(urls)];
}
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)info {
    [self files:info kind:FilesOver];
    return NSDragOperationCopy;
}
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)info {
    CGPoint p = [self convertPoint:info.draggingLocation fromView:nil];
    CGPoint last = self.pointer;
    // AppKit repeats this while the pointer rests.
    if (hypot(p.x - last.x, NSHeight(self.bounds) - p.y - last.y) >= 1) [self files:info kind:FilesOver];
    return NSDragOperationCopy;
}
- (void)draggingExited:(id<NSDraggingInfo>)info {
    self.pointer = CGPointMake(-1, -1);
    [self send:(EGEvent){.kind=FilesOver, .x=-1, .y=-1} text:nil];
}
- (BOOL)performDragOperation:(id<NSDraggingInfo>)info {
    [self files:info kind:FilesDropped];
    return YES;
}
@end
