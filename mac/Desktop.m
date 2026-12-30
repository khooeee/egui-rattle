#import "Window.h"

void eg_open(const uint8_t *bytes, size_t len) {
    NSString *s = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
    NSURL *url = s ? [NSURL URLWithString:s] : nil;
    // Links open web pages and mail only, never local files or other apps.
    if ([@[@"https", @"http", @"mailto"] containsObject:url.scheme.lowercaseString])
        [NSWorkspace.sharedWorkspace openURL:url];
}

uint32_t eg_time(void) {
    return (uint32_t)((uint64_t)(CACurrentMediaTime()*1000.0));
}

void eg_copy(const uint8_t *bytes, size_t len) {
    NSString *s = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
    if (!s) return;
    [NSPasteboard.generalPasteboard clearContents];
    [NSPasteboard.generalPasteboard setString:s forType:NSPasteboardTypeString];
}

float eg_scale(uint32_t viewport) {
    CGFloat scale = EGViewport(viewport).window.backingScaleFactor;
    return (scale > 0 ? scale : 1) * EGZoom();
}

// Queue an edit command as if the user had typed its shortcut.
void eg_edit(uint32_t viewport, uint32_t key) {
    EGView *view = EGViewport(viewport);
    if (key != PasteKey) {
        [view send:(EGEvent){.kind=Key, .key=key} text:nil];
        return;
    }
    NSString *paste = [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString];
    if (paste.length) [view send:(EGEvent){.kind=Text} text:paste];
}

void eg_capture(uint32_t viewport, uint32_t request) {
    EGView *view = EGViewport(viewport);
    // The next drawable must allow reads. Restored after the copy.
    view.framebufferOnly = NO;
    view.capturing = YES;
    view.captureRequest = request;
    dispatch_async(dispatch_get_main_queue(), ^{ view.needsDisplay = YES; });
}

// Returns the byte count. Copies RGBA pixels once the buffer is large enough.
size_t eg_captured(uint32_t viewport, uint32_t *size, uint8_t *out, size_t capacity) {
    EGView *view = EGViewport(viewport);
    id<MTLTexture> frame = view.captured;
    size_t n = frame.width * frame.height * 4;
    size[0] = (uint32_t)frame.width;
    size[1] = (uint32_t)frame.height;
    if (!n || capacity < n) return n;
    [frame getBytes:out bytesPerRow:frame.width*4
         fromRegion:MTLRegionMake2D(0, 0, frame.width, frame.height) mipmapLevel:0];
    for (size_t i = 0; i < n; i += 4) {
        uint8_t blue = out[i];
        out[i] = out[i+2];
        out[i+2] = blue;
    }
    view.captured = nil;
    return n;
}
