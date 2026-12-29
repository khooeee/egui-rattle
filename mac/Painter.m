#import "Painter.h"
#import <simd/simd.h>

typedef struct {
    vector_float4 rect, color;
    vector_float2 viewport;
    float radius, border;
    uint32_t kind;
} Params;

// One strip per primitive. The fragment shader uses point-space distances
// and pixel derivatives, so the same geometry works at both backing scales.
static NSString *const shader =
@"#include <metal_stdlib>\n"
"using namespace metal;\n"
"struct Params { float4 rect, color; float2 viewport; float radius, border; uint kind; };\n"
"struct V { float4 pos [[position]]; float2 uv; };\n"
"vertex V eg_vertex(uint i [[vertex_id]], constant Params &p [[buffer(0)]]) {\n"
"  float2 uv = float2(i & 1, i >> 1);\n"
"  float2 xy = (p.rect.xy + uv * p.rect.zw) / p.viewport;\n"
"  return {float4(xy * float2(2,-2) + float2(-1,1),0,1), uv};\n"
"}\n"
"fragment float4 shade(V v [[stage_in]], constant Params &p [[buffer(0)]],\n"
"                      texture2d<float> tex [[texture(0)]]) {\n"
"  constexpr sampler s(filter::linear, address::clamp_to_edge);\n"
"  float4 c = p.color;\n"
"  if (p.kind == 2) c *= tex.sample(s, v.uv);\n"
"  else if (p.kind == 1) c.a *= tex.sample(s, v.uv).r;\n"
"  else {\n"
"    float2 h = p.rect.zw * 0.5;\n"
"    float r = min(p.radius, min(h.x,h.y));\n"
"    float2 q = abs((v.uv - 0.5) * p.rect.zw) - h + r;\n"
"    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;\n"
"    float aa = max(fwidth(d), 0.001);\n"
"    c.a *= saturate(0.5 - d/aa);\n"
"    if (p.border > 0) c.a *= saturate(0.5 + (d+p.border)/aa);\n"
"  }\n"
"  return float4(c.rgb * c.a, c.a);\n"
"}\n";

@interface EGPainter ()
- (void)draw:(EGDraw)d kind:(uint32_t)kind texture:(id<MTLTexture>)texture;
- (void)text:(NSString *)s draw:(EGDraw)d size:(float)size weight:(uint32_t)weight;
@end

// A single window encodes synchronously on the main thread.
static __weak EGPainter *active;
@implementation EGPainter {
    id<MTLRenderPipelineState> _pipeline;
    id<MTLRenderCommandEncoder> _encoder;
    id<MTLTexture> _white;
    EGText *_text;
    CGSize _size, _pixels;
    CGFloat _scale;
}
- (instancetype)initWithDevice:(id<MTLDevice>)device {
    self = [super init];
    if (!self) return nil;
    NSError *error = nil;
    id<MTLLibrary> lib = [device newLibraryWithSource:shader options:nil error:&error];
    if (!lib) { NSLog(@"%@", error); return nil; }
    MTLRenderPipelineDescriptor *pd = [MTLRenderPipelineDescriptor new];
    pd.vertexFunction = [lib newFunctionWithName:@"eg_vertex"];
    pd.fragmentFunction = [lib newFunctionWithName:@"shade"];
    MTLRenderPipelineColorAttachmentDescriptor *a = pd.colorAttachments[0];
    a.pixelFormat = MTLPixelFormatBGRA8Unorm;
    a.blendingEnabled = YES;
    a.sourceRGBBlendFactor = a.sourceAlphaBlendFactor = MTLBlendFactorOne;
    a.destinationRGBBlendFactor = a.destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
    _pipeline = [device newRenderPipelineStateWithDescriptor:pd error:&error];
    if (!_pipeline) { NSLog(@"%@", error); return nil; }
    _text = [[EGText alloc] initWithDevice:device];
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm
        width:1 height:1 mipmapped:NO];
    td.storageMode = MTLStorageModeShared;
    _white = [device newTextureWithDescriptor:td];
    uint8_t white = 255;
    [_white replaceRegion:MTLRegionMake2D(0, 0, 1, 1) mipmapLevel:0 withBytes:&white bytesPerRow:1];
    return self;
}
- (void)begin:(id<MTLRenderCommandEncoder>)encoder size:(CGSize)size pixels:(CGSize)pixels {
    _size = size;
    _pixels = pixels;
    _scale = pixels.width / size.width;
    _encoder = encoder;
    [encoder setRenderPipelineState:_pipeline];
    active = self;
}
- (void)end { active = nil; _encoder = nil; }

- (void)draw:(EGDraw)d kind:(uint32_t)kind texture:(id<MTLTexture>)texture {
    if (d.rect.w <= 0 || d.rect.h <= 0 || d.alpha <= 0) return;
    double sx = _scale, sy = _pixels.height / _size.height;
    double x = MAX(0, round(d.clip.x*sx)), y = MAX(0, round(d.clip.y*sy));
    double right = MIN(_pixels.width, round((d.clip.x+d.clip.w)*sx));
    double bottom = MIN(_pixels.height, round((d.clip.y+d.clip.h)*sy));
    if (right <= x || bottom <= y) return;
    [_encoder setScissorRect:(MTLScissorRect){x, y, right-x, bottom-y}];
    Params p = {
        {d.rect.x, d.rect.y, d.rect.w, d.rect.h},
        {(d.color >> 16 & 255)/255.f, (d.color >> 8 & 255)/255.f, (d.color & 255)/255.f, d.alpha},
        {_size.width, _size.height}, d.radius, d.border, kind
    };
    [_encoder setVertexBytes:&p length:sizeof p atIndex:0];
    [_encoder setFragmentBytes:&p length:sizeof p atIndex:0];
    [_encoder setFragmentTexture:texture ?: _white atIndex:0];
    [_encoder drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
}
- (void)text:(NSString *)s draw:(EGDraw)d size:(float)size weight:(uint32_t)weight {
    id<MTLTexture> texture = [_text textureFor:s size:size weight:weight scale:_scale];
    if (!texture) return;
    d.rect.x = round((d.rect.x - 2) * _scale) / _scale;
    d.rect.y = round((d.rect.y + d.rect.h/2) * _scale - texture.height/2.) / _scale;
    d.rect.w = texture.width / _scale;
    d.rect.h = texture.height / _scale;
    [self draw:d kind:1 texture:texture];
}
- (void)image:(EGDraw)d pixels:(const uint8_t *)rgba width:(uint32_t)w height:(uint32_t)h {
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
        width:w height:h mipmapped:NO];
    td.storageMode = MTLStorageModeShared;
    id<MTLTexture> texture = [_encoder.device newTextureWithDescriptor:td];
    if (!texture) return;
    [texture replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0 withBytes:rgba bytesPerRow:4*w];
    [self draw:d kind:2 texture:texture];
}
@end

void eg_rect(EGDraw d) { [active draw:d kind:0 texture:nil]; }
void eg_text(EGDraw d, const uint8_t *bytes, size_t n, float size, uint32_t weight) {
    NSString *s = [[NSString alloc] initWithBytes:bytes length:n encoding:NSUTF8StringEncoding];
    if (s.length) [active text:s draw:d size:size weight:weight];
}
void eg_image(EGDraw d, const uint8_t *bytes, uint32_t w, uint32_t h) {
    [active image:d pixels:bytes width:w height:h];
}
