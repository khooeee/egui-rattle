#import "Painter.h"
#import <AppKit/AppKit.h>
#import <CoreText/CoreText.h>

// App-owned faces are immutable, so text-cache keys never change meaning.
static NSMutableDictionary<NSNumber *, NSFont *> *fonts;

uint32_t eg_font(uint32_t slot, const uint8_t *bytes, size_t length) {
    if (slot < 2 || slot > (UINT32_MAX >> 2) || !length || fonts[@(slot)]) return 0;
    NSData *data = [NSData dataWithBytes:bytes length:length];
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)data);
    if (!provider) return 0;
    CGFontRef font = CGFontCreateWithDataProvider(provider);
    CGDataProviderRelease(provider);
    if (!font) return 0;
    NSFont *face = CFBridgingRelease(CTFontCreateWithGraphicsFont(font, 14, NULL, NULL));
    CGFontRelease(font);
    if (!face) return 0;
    if (!fonts) fonts = [NSMutableDictionary dictionary];
    fonts[@(slot)] = face;
    return 1;
}

static CTLineRef makeLine(NSString *s, CGFloat size, uint32_t weight) {
    uint32_t slot = weight >> 2;
    CGFloat bold = (weight & 1) ? NSFontWeightSemibold : NSFontWeightRegular;
    NSFont *font = slot == 1 ? [NSFont monospacedSystemFontOfSize:size weight:bold]
                             : [NSFont systemFontOfSize:size weight:bold];
    NSFont *custom = fonts[@(slot)];
    if (custom) font = CFBridgingRelease(CTFontCreateCopyWithAttributes(
        (__bridge CTFontRef)custom, size, NULL, NULL)) ?: font;
    NSFontTraitMask traits = ((weight & 2) ? NSItalicFontMask : 0) |
                             ((custom && (weight & 1)) ? NSBoldFontMask : 0);
    if (traits) font = [NSFontManager.sharedFontManager convertFont:font toHaveTrait:traits] ?: font;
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
    if ((weight >> 2) > 1 && !fonts[@(weight >> 2)]) weight &= 3;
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
