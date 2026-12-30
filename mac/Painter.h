#import <Metal/Metal.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>

typedef struct { float x, y, w, h; } EGRect;
typedef struct {
    EGRect rect, clip;
    uint32_t color;
    float radius, border, alpha, zoom;
} EGDraw;
typedef struct { float x, y; uint8_t color[4]; } EGVertex;

@interface EGPainter : NSObject
@property (nonatomic, readonly) NSUInteger uploads;
- (instancetype)initWithDevice:(id<MTLDevice>)device;
- (void)begin:(id<MTLRenderCommandEncoder>)encoder size:(CGSize)size pixels:(CGSize)pixels;
- (void)end;
@end

// The caller releases fonts and lines.
@class NSColor, NSImage;
// Straight RGBA pixels, as the portable textures expect.
NSData *EGPixels(NSImage *image, uint32_t width, uint32_t height);
CTFontRef EGFont(CGFloat size, uint32_t style);
CTLineRef EGLine(const uint8_t *bytes, size_t length, CGFloat size, uint32_t style, NSColor *color);
uint32_t EGStyle(uint32_t style);

@interface EGText : NSObject
- (instancetype)initWithDevice:(id<MTLDevice>)device;
// Emoji have colors of their own, so a line with any of them gets an RGBA
// texture with the text color drawn in. Other text only stores coverage.
- (id<MTLTexture>)textureFor:(const uint8_t *)bytes length:(size_t)length size:(float)size
                      weight:(uint32_t)weight scale:(float)scale color:(uint32_t)color;
@end
