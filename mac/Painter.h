#import <Metal/Metal.h>
#import <CoreGraphics/CoreGraphics.h>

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

@interface EGText : NSObject
- (instancetype)initWithDevice:(id<MTLDevice>)device;
- (id<MTLTexture>)textureFor:(NSString *)text size:(CGFloat)size weight:(uint32_t)weight scale:(CGFloat)scale;
@end
