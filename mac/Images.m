#import "Painter.h"
#import <AppKit/AppKit.h>

enum { MaxSide = 4096 };

// Straight RGBA pixels, as the portable textures expect.
static NSData *pixelsOf(NSImage *image, uint32_t w, uint32_t h) {
    NSMutableData *data = [NSMutableData dataWithLength:(NSUInteger)w * h * 4];
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(data.mutableBytes, w, h, 8, w * 4, space,
                                             (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (!ctx) return nil;
    CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithCGContext:ctx flipped:NO];
    [image drawInRect:NSMakeRect(0, 0, w, h) fromRect:NSZeroRect operation:NSCompositingOperationCopy fraction:1];
    [NSGraphicsContext restoreGraphicsState];
    CGContextRelease(ctx);
    uint8_t *p = data.mutableBytes;
    for (NSUInteger i = 0; i < data.length; i += 4) {
        uint32_t a = p[i+3];
        if (!a || a == 255) continue;
        for (int c = 0; c < 3; c++) p[i+c] = MIN(255, (p[i+c] * 255 + a/2) / a);
    }
    return data;
}

static NSData *decoded;

// Decode once, then let the caller copy the pixels into its own buffer.
size_t eg_decode(const uint8_t *bytes, size_t length, uint32_t width, uint32_t height, uint32_t *size) {
    @autoreleasepool {
        decoded = nil;
        NSImage *image = [[NSImage alloc] initWithData:[NSData dataWithBytes:bytes length:length]];
        if (!image.isValid) return 0;
        double w = image.size.width, h = image.size.height;
        for (NSImageRep *rep in image.representations) {
            // A vector image has no pixels of its own.
            if (rep.pixelsWide > w) { w = rep.pixelsWide; h = rep.pixelsHigh; }
        }
        if (width && height) { w = width; h = height; }
        double fit = MIN(1, MaxSide / MAX(1, MAX(w, h)));
        size[0] = MAX(1, round(w * fit));
        size[1] = MAX(1, round(h * fit));
        decoded = pixelsOf(image, size[0], size[1]);
        return decoded.length;
    }
}

void eg_decoded(uint8_t *out, size_t capacity) {
    if (decoded.length <= capacity) memcpy(out, decoded.bytes, decoded.length);
    decoded = nil;
}

void eg_copy_image(const uint8_t *rgba, uint32_t w, uint32_t h) {
    NSBitmapImageRep *image = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:w pixelsHigh:h
        bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace
        bitmapFormat:NSBitmapFormatAlphaNonpremultiplied bytesPerRow:4*w bitsPerPixel:32];
    if (!image.bitmapData) return;
    memcpy(image.bitmapData, rgba, (size_t)w * h * 4);
    NSData *png = [image representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    if (!png) return;
    [NSPasteboard.generalPasteboard clearContents];
    [NSPasteboard.generalPasteboard setData:png forType:NSPasteboardTypePNG];
}
