#import "Painter.h"
#import <simd/simd.h>

typedef struct {
    vector_float4 rect, color;
    vector_float2 viewport;
    float radius, border;
    uint32_t kind;
    vector_float4 segment, uv;
} Params;

// One strip per primitive. The fragment shader uses point-space distances
// and pixel derivatives, so the same geometry works at both backing scales.
static NSString *const shader =
@"#include <metal_stdlib>\n"
"using namespace metal;\n"
"struct Params { float4 rect, color; float2 viewport; float radius, border; uint kind; float4 segment, uv; };\n"
"struct V { float4 pos [[position]]; float2 uv; };\n"
"vertex V eg_vertex(uint i [[vertex_id]], constant Params &p [[buffer(0)]]) {\n"
"  float2 uv = float2(i & 1, i >> 1);\n"
"  float2 at = p.rect.xy + uv * p.rect.zw;\n"
"  if (p.kind == 5 || p.kind == 2) {\n"
"    float2 d = at - p.segment.zw;\n"
"    at = p.segment.zw + float2(d.x*p.segment.x - d.y*p.segment.y, d.x*p.segment.y + d.y*p.segment.x);\n"
"  }\n"
"  float2 xy = at / p.viewport;\n"
"  return {float4(xy * float2(2,-2) + float2(-1,1),0,1), uv};\n"
"}\n"
"struct M { packed_float2 at; packed_uchar4 color; };\n"
"struct MV { float4 pos [[position]]; float4 color; };\n"
"vertex MV mesh_vertex(uint i [[vertex_id]], const device M *v [[buffer(0)]], constant Params &p [[buffer(1)]]) {\n"
"  float4 c = float4(uchar4(v[i].color)) / 255;\n"
"  c.a *= p.color.a;\n"
"  float2 xy = float2(v[i].at) / p.viewport;\n"
"  return {float4(xy * float2(2,-2) + float2(-1,1),0,1), float4(c.rgb * c.a, c.a)};\n"
"}\n"
"fragment float4 mesh_shade(MV v [[stage_in]]) { return v.color; }\n"
"float edge(constant Params &p, float2 uv, float blur) {\n"
"  float2 h = p.rect.zw * 0.5 - blur;\n"
"  float r = min(p.radius, min(h.x,h.y));\n"
"  float2 q = abs((uv - 0.5) * p.rect.zw) - h + r;\n"
"  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;\n"
"}\n"
"float box(constant Params &p, float2 uv, float blur) {\n"
"  float d = edge(p, uv, blur);\n"
"  return saturate(0.5 - d / max(fwidth(d), 0.001));\n"
"}\n"
"fragment float4 shade(V v [[stage_in]], constant Params &p [[buffer(0)]],\n"
"                      texture2d<float> tex [[texture(0)]]) {\n"
"  constexpr sampler s(filter::linear, address::clamp_to_edge);\n"
"  float4 c = p.color;\n"
"  if (p.kind == 7) return tex.sample(s, v.uv) * c.a;\n"
"  if (p.kind == 2) {\n"
"    c *= tex.sample(s, p.uv.xy + v.uv * p.uv.zw);\n"
"    if (p.radius > 0 || p.segment.y != 0) c *= box(p, v.uv, 0);\n"
"  }\n"
"  else if (p.kind == 1 || p.kind == 5) c.a *= tex.sample(s, v.uv).r;\n"
"  else if (p.kind == 3) {\n"
"    float2 v0 = p.segment.xy, line = p.segment.zw - v0;\n"
"    float2 delta = p.rect.xy + v.uv * p.rect.zw - v0;\n"
"    float t = saturate(dot(delta,line) / max(dot(line,line), 0.00001));\n"
"    float d = length(delta - t * line) - p.radius;\n"
"    c.a *= saturate(0.5 - d / max(fwidth(d), 0.001));\n"
"  }\n"
"  else {\n"
"    float blur = p.kind == 6 ? p.border : 0;\n"
"    float d = edge(p, v.uv, blur);\n"
"    if (p.kind == 6) { c.a *= 1 - smoothstep(-blur, blur, d); return float4(c.rgb * c.a, c.a); }\n"
"    float aa = max(fwidth(d), 0.001);\n"
"    c.a *= saturate(0.5 - d/aa);\n"
"    if (p.border > 0) c.a *= saturate(0.5 + (d+p.border)/aa);\n"
"  }\n"
"  return float4(c.rgb * c.a, c.a);\n"
"}\n";

@interface EGPainter ()
- (void)draw:(EGDraw)d kind:(uint32_t)kind texture:(id<MTLTexture>)texture;
- (void)text:(const uint8_t *)s length:(size_t)n draw:(EGDraw)d size:(float)size weight:(uint32_t)weight turn:(const float *)turn;
@end

// Mac views encode in sequence on the main thread.
static __weak EGPainter *active;
@implementation EGPainter {
    id<MTLRenderPipelineState> _pipeline, _mesh;
    id<MTLRenderCommandEncoder> _encoder;
    id<MTLTexture> _white;
    EGText *_text;
    NSCache<NSArray *, id<MTLTexture>> *_images;
    NSUInteger _uploads;
    CGSize _size, _pixels;
    CGFloat _scale;
    vector_float4 _uv;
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
    pd.vertexFunction = [lib newFunctionWithName:@"mesh_vertex"];
    pd.fragmentFunction = [lib newFunctionWithName:@"mesh_shade"];
    _mesh = [device newRenderPipelineStateWithDescriptor:pd error:&error];
    if (!_pipeline || !_mesh) { NSLog(@"%@", error); return nil; }
    _text = [[EGText alloc] initWithDevice:device];
    _images = [NSCache new];
    _images.totalCostLimit = 32 * 1024 * 1024;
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
    [self draw:d kind:kind texture:texture segment:(vector_float4){0,0,0,0}];
}
// Returns NO when the clip leaves nothing to draw.
- (BOOL)clip:(EGDraw)d {
    if (d.alpha <= 0) return NO;
    double sx = _scale, sy = _pixels.height / _size.height;
    double x = MAX(0, round(d.clip.x*sx)), y = MAX(0, round(d.clip.y*sy));
    double right = MIN(_pixels.width, round((d.clip.x+d.clip.w)*sx));
    double bottom = MIN(_pixels.height, round((d.clip.y+d.clip.h)*sy));
    if (right <= x || bottom <= y) return NO;
    [_encoder setScissorRect:(MTLScissorRect){x, y, right-x, bottom-y}];
    return YES;
}
- (void)draw:(EGDraw)d kind:(uint32_t)kind texture:(id<MTLTexture>)texture segment:(vector_float4)segment {
    if (d.rect.w <= 0 || d.rect.h <= 0 || ![self clip:d]) return;
    Params p = {
        {d.rect.x, d.rect.y, d.rect.w, d.rect.h},
        {(d.color >> 16 & 255)/255.f, (d.color >> 8 & 255)/255.f, (d.color & 255)/255.f, d.alpha},
        {_size.width, _size.height}, d.radius, d.border, kind, segment, _uv
    };
    [_encoder setVertexBytes:&p length:sizeof p atIndex:0];
    [_encoder setFragmentBytes:&p length:sizeof p atIndex:0];
    [_encoder setFragmentTexture:texture ?: _white atIndex:0];
    [_encoder drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
}
- (void)mesh:(EGDraw)d vertices:(const EGVertex *)v count:(size_t)n indices:(const uint32_t *)i count:(size_t)m {
    if (!n || !m || ![self clip:d]) return;
    id<MTLBuffer> vertices = [_encoder.device newBufferWithBytes:v length:n*sizeof *v options:MTLResourceStorageModeShared];
    id<MTLBuffer> indices = [_encoder.device newBufferWithBytes:i length:m*sizeof *i options:MTLResourceStorageModeShared];
    if (!vertices || !indices) return;
    Params p = {.color={1, 1, 1, d.alpha}, .viewport={_size.width, _size.height}};
    [_encoder setRenderPipelineState:_mesh];
    [_encoder setVertexBuffer:vertices offset:0 atIndex:0];
    [_encoder setVertexBytes:&p length:sizeof p atIndex:1];
    [_encoder drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:m indexType:MTLIndexTypeUInt32
                        indexBuffer:indices indexBufferOffset:0];
    [_encoder setRenderPipelineState:_pipeline];
}
- (void)text:(const uint8_t *)s length:(size_t)n draw:(EGDraw)d size:(float)size weight:(uint32_t)weight turn:(const float *)turn {
    CGFloat zoom = d.zoom > 0 ? d.zoom : 1;
    id<MTLTexture> texture = [_text textureFor:s length:n size:size weight:weight scale:_scale*zoom color:d.color];
    if (!texture) return;
    CGFloat x = (d.rect.x - 2*zoom) * _scale, y = (d.rect.y + d.rect.h/2) * _scale - texture.height/2.;
    // Snap upright text to whole pixels. A rotated line has no pixel grid.
    d.rect.x = (turn ? x : round(x)) / _scale;
    d.rect.y = (turn ? y : round(y)) / _scale;
    d.rect.w = texture.width / _scale;
    d.rect.h = texture.height / _scale;
    if (turn) [self draw:d kind:5 texture:texture segment:(vector_float4){cosf(turn[0]), sinf(turn[0]), turn[1], turn[2]}];
    else [self draw:d kind:texture.pixelFormat == MTLPixelFormatR8Unorm ? 1 : 7 texture:texture];
}
// The placement holds the visible part, then an angle and its pivot.
- (void)image:(EGDraw)d pixels:(const uint8_t *)rgba width:(uint32_t)w height:(uint32_t)h place:(const float *)at {
    NSUInteger length = (NSUInteger)w * h * 4;
    // Borrow only for lookup. The cache's keys own a stable snapshot.
    NSData *pixels = [NSData dataWithBytesNoCopy:(void *)rgba length:length freeWhenDone:NO];
    id<MTLTexture> existing = [_images objectForKey:@[@(w),@(h),pixels]];
    if (existing) { [self image:d texture:existing place:at]; return; }
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
        width:w height:h mipmapped:NO];
    td.storageMode = MTLStorageModeShared;
    id<MTLTexture> texture = [_encoder.device newTextureWithDescriptor:td];
    if (!texture) return;
    [texture replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0 withBytes:rgba bytesPerRow:4*w];
    _uploads++;
    if (length <= _images.totalCostLimit) {
        NSData *key = [NSData dataWithBytes:rgba length:length];
        [_images setObject:texture forKey:@[@(w),@(h),key] cost:length*2];
    }
    [self image:d texture:texture place:at];
}
- (void)image:(EGDraw)d texture:(id<MTLTexture>)texture place:(const float *)at {
    _uv = (vector_float4){at[0], at[1], at[2], at[3]};
    [self draw:d kind:2 texture:texture segment:(vector_float4){cosf(at[4]), sinf(at[4]), at[5], at[6]}];
}
- (NSUInteger)uploads { return _uploads; }
@end

void eg_line(EGDraw d, const float *p) {
    [active draw:d kind:3 texture:nil segment:(vector_float4){p[0],p[1],p[2],p[3]}];
}
void eg_rect(EGDraw d) { [active draw:d kind:0 texture:nil]; }
void eg_text(EGDraw d, const uint8_t *bytes, size_t n, float size, uint32_t weight) {
    if (n) [active text:bytes length:n draw:d size:size weight:weight turn:NULL];
}
void eg_rotated(EGDraw d, const uint8_t *bytes, size_t n, float size, uint32_t weight, const float *turn) {
    if (n) [active text:bytes length:n draw:d size:size weight:weight turn:turn];
}
void eg_shadow(EGDraw d) { [active draw:d kind:6 texture:nil]; }
void eg_mesh(EGDraw d, const EGVertex *v, size_t n, const uint32_t *indices, size_t count) {
    [active mesh:d vertices:v count:n indices:indices count:count];
}
void eg_image(EGDraw d, const uint8_t *bytes, uint32_t w, uint32_t h, const float *place) {
    [active image:d pixels:bytes width:w height:h place:place];
}
