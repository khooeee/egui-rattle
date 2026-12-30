#import "Cache.h"
#import "Painter.h"
#import <AppKit/AppKit.h>

static BOOL hasEmoji(CTLineRef line) {
    for (id run in (__bridge NSArray *)CTLineGetGlyphRuns(line)) {
        NSDictionary *attrs = (__bridge NSDictionary *)CTRunGetAttributes((__bridge CTRunRef)run);
        CTFontRef font = (__bridge CTFontRef)attrs[NSFontAttributeName];
        if (font && (CTFontGetSymbolicTraits(font) & kCTFontTraitColorGlyphs)) return YES;
    }
    return NO;
}

@implementation EGText {
    id<MTLDevice> _device;
    NSCache<EGKey *, id> *_cache;
    EGKey *_probe;
}
- (instancetype)initWithDevice:(id<MTLDevice>)device {
    self = [super init];
    if (self) {
        _device = device;
        _cache = [NSCache new];
        _cache.totalCostLimit = 16 * 1024 * 1024;
        _probe = [EGKey new];
    }
    return self;
}
- (id<MTLTexture>)textureFor:(const uint8_t *)bytes length:(size_t)length size:(float)size
                      weight:(uint32_t)weight scale:(float)scale color:(uint32_t)color {
    EGKey *probe = _probe;
    probe->bytes = bytes;
    probe->length = length;
    probe->size = size;
    probe->style = EGStyle(weight);
    probe->scale = scale;
    // Coverage is shared by every color. Zero never collides with a real
    // color, because those carry a marker in the top byte.
    probe->color = 0;
    id cached = [_cache objectForKey:probe];
    BOOL emoji = cached == NSNull.null;
    if (cached && !emoji) return cached;
    NSColor *ink = NSColor.whiteColor;
    CTLineRef line = NULL;
    if (!emoji) {
        line = EGLine(bytes, length, size, weight, ink);
        if (!line) return nil;
        emoji = hasEmoji(line);
        if (emoji) [_cache setObject:NSNull.null forKey:[probe stored] cost:64];
    }
    if (emoji) {
        if (line) CFRelease(line);
        probe->color = color | 0x1000000;
        cached = [_cache objectForKey:probe];
        if (cached) return cached;
        ink = [NSColor colorWithSRGBRed:(color >> 16 & 255)/255. green:(color >> 8 & 255)/255. blue:(color & 255)/255. alpha:1];
        line = EGLine(bytes, length, size, weight, ink);
    }
    if (!line) return nil;
    CGFloat ascent, descent;
    double width = CTLineGetTypographicBounds(line, &ascent, &descent, NULL);
    NSUInteger w = MIN(16384, ceil((width + 4) * scale));
    NSUInteger h = MIN(1024, ceil((ascent + descent + 4) * scale));
    CGColorSpaceRef space = emoji ? CGColorSpaceCreateWithName(kCGColorSpaceSRGB) : CGColorSpaceCreateDeviceGray();
    CGContextRef ctx = CGBitmapContextCreate(NULL, w, h, 8, 0, space,
        (CGBitmapInfo)(emoji ? kCGImageAlphaPremultipliedLast : kCGImageAlphaNone));
    CGColorSpaceRelease(space);
    if (!ctx) { CFRelease(line); return nil; }
    CGContextScaleCTM(ctx, scale, scale);
    CGContextSetTextPosition(ctx, 2, 2 + descent);
    CTLineDraw(line, ctx);
    CFRelease(line);
    MTLTextureDescriptor *desc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:
        emoji ? MTLPixelFormatRGBA8Unorm : MTLPixelFormatR8Unorm
        width:w height:h mipmapped:NO];
    desc.storageMode = MTLStorageModeShared;
    id<MTLTexture> texture = [_device newTextureWithDescriptor:desc];
    [texture replaceRegion:MTLRegionMake2D(0, 0, w, h) mipmapLevel:0
                 withBytes:CGBitmapContextGetData(ctx) bytesPerRow:CGBitmapContextGetBytesPerRow(ctx)];
    CGContextRelease(ctx);
    if (texture) [_cache setObject:texture forKey:[probe stored] cost:w*h*(emoji ? 4 : 1)];
    return texture;
}
@end
