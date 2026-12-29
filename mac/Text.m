#import "Painter.h"
#import <AppKit/AppKit.h>
#import <CoreText/CoreText.h>

static CTLineRef makeLine(NSString *s, CGFloat size, uint32_t weight) {
    NSFont *font = [NSFont systemFontOfSize:size weight:weight ? NSFontWeightSemibold : NSFontWeightRegular];
    NSDictionary *attrs = @{NSFontAttributeName:font, NSForegroundColorAttributeName:NSColor.whiteColor};
    NSAttributedString *line = [[NSAttributedString alloc] initWithString:s attributes:attrs];
    return CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)line);
}

float eg_width(const uint8_t *bytes, size_t len, float size, uint32_t weight) {
    if (!len) return 0;
    NSString *s = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
    if (!s) return 0;
    CTLineRef line = makeLine(s, size, weight);
    double width = CTLineGetTypographicBounds(line, NULL, NULL, NULL);
    CFRelease(line);
    return width;
}

@implementation EGText {
    id<MTLDevice> _device;
    NSCache *_cache;
}
- (instancetype)initWithDevice:(id<MTLDevice>)device {
    self = [super init];
    if (self) {
        _device = device;
        _cache = [NSCache new];
        _cache.totalCostLimit = 16 * 1024 * 1024;
    }
    return self;
}
- (id<MTLTexture>)textureFor:(NSString *)text size:(CGFloat)size weight:(uint32_t)weight scale:(CGFloat)scale {
    NSArray *key = @[text, @(size), @(weight), @(scale)];
    id<MTLTexture> texture = [_cache objectForKey:key];
    if (texture) return texture;
    CTLineRef line = makeLine(text, size, weight);
    CGFloat ascent, descent;
    double width = CTLineGetTypographicBounds(line, &ascent, &descent, NULL);
    NSUInteger w = MIN(16384, ceil((width + 4) * scale));
    NSUInteger h = MIN(1024, ceil((ascent + descent + 4) * scale));
    CGColorSpaceRef space = CGColorSpaceCreateDeviceGray();
    CGContextRef ctx = CGBitmapContextCreate(NULL, w, h, 8, 0, space, (CGBitmapInfo)kCGImageAlphaNone);
    CGColorSpaceRelease(space);
    if (!ctx) { CFRelease(line); return nil; }
    CGContextScaleCTM(ctx, scale, scale);
    CGContextSetTextPosition(ctx, 2, 2 + descent);
    CTLineDraw(line, ctx);
    CFRelease(line);
    MTLTextureDescriptor *desc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm
        width:w height:h mipmapped:NO];
    desc.storageMode = MTLStorageModeShared;
    texture = [_device newTextureWithDescriptor:desc];
    [texture replaceRegion:MTLRegionMake2D(0, 0, w, h) mipmapLevel:0
                 withBytes:CGBitmapContextGetData(ctx) bytesPerRow:CGBitmapContextGetBytesPerRow(ctx)];
    CGContextRelease(ctx);
    if (texture) [_cache setObject:texture forKey:key cost:w*h];
    return texture;
}
@end
