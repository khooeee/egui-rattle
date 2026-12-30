#import "../mac/Painter.h"
#import "../mac/Snapshot.h"
#import "../mac/Composition.h"
#include <assert.h>
#include <stdio.h>

static id<MTLTexture> render(int width, int height, int scale, void (^draw)(void)) {
    static EGPainter *painter;
    static id<MTLCommandQueue> queue;
    if (!painter) {
        id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
        assert(gpu && "Metal device required for the renderer tests");
        painter = [[EGPainter alloc] initWithDevice:gpu];
        queue = [gpu newCommandQueue];
        assert(painter && queue);
    }
    int w = width*scale, h = height*scale;
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
        width:w height:h mipmapped:NO];
    td.usage = MTLTextureUsageRenderTarget;
    td.storageMode = MTLStorageModePrivate;
    id<MTLTexture> out = [queue.device newTextureWithDescriptor:td];
    assert(out);
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = out;
    pass.colorAttachments[0].loadAction = MTLLoadActionClear;
    pass.colorAttachments[0].clearColor = MTLClearColorMake(0,0,0,0);
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLCommandBuffer> commands = [queue commandBuffer];
    id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
    [painter begin:encoder size:CGSizeMake(width,height) pixels:CGSizeMake(w,h)];
    draw();
    if (width==160) assert(painter.uploads==1);
    [painter end];
    [encoder endEncoding];
    id<MTLTexture> frame = EGCopyFrame(out, commands);
    [commands commit];
    [commands waitUntilCompleted];
    assert(frame && commands.status == MTLCommandBufferStatusCompleted);
    return frame;
}

static void composition(void) {
    EGComposition *c = [EGComposition new];
    c.text = @"🙂cat";
    c.selection = NSMakeRange(5, 0);
    NSRange none = NSMakeRange(NSNotFound, 0);
    EGEvent e = [c update:@"n" selection:NSMakeRange(1, 0) replacing:NSMakeRange(2, 3) marked:YES];
    assert(e.kind == Mark && e.replace_at == 3 && e.replace_len == 3);
    assert([c.text isEqual:@"🙂n"] && NSEqualRanges(c.mark, NSMakeRange(2, 1)));
    e = [c update:@"🙂こ" selection:NSMakeRange(2, 1) replacing:c.mark marked:YES];
    assert(e.replace_at == 0 && e.mark_at == 2 && e.mark_len == 1);
    assert(NSEqualRanges(c.selection, NSMakeRange(4, 1)));
    [c cancel];
    assert([c.text isEqual:@"🙂cat"] && c.mark.location == NSNotFound);
    [c update:@"ねこ" selection:none replacing:none marked:YES];
    e = [c update:@"猫" selection:none replacing:none marked:NO];
    assert(e.kind == Text && e.replace_at == 0 && [c.text isEqual:@"🙂猫"]);
    assert(c.selection.location == 3 && !c.mark.length);
    printf("Native composition passed\n");
}

void eg_test_metal(void *state, Frame frame) {
    @autoreleasepool {
        composition();
        extern uint32_t eg_font(uint32_t, const uint8_t *, size_t);
        NSData *data = [NSData dataWithContentsOfFile:@"/System/Library/Fonts/Supplemental/Arial.ttf"];
        if (data.length) {
            assert(eg_font(2, data.bytes, data.length));
            assert(!eg_font(2, data.bytes, data.length));
            printf("Loaded a custom font from memory\n");
        }
    }
    for (int scale=1; scale<=2; scale++) {
        @autoreleasepool {
            int w=160*scale, h=64*scale;
            id<MTLTexture> out = render(160, 64, scale, ^{
                EGEvent e = {Paint, 71, Left, 12.5, 7.25, -3.5, 1, 1023, 2, 3, 4, 5, 3, -0.75};
                frame(state, e, 160, 64, "Rattle", 6);
            });
            uint8_t pixels[128][320][4];
            [out getBytes:pixels bytesPerRow:sizeof pixels[0] fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
            assert(!pixels[0][0][3] && !pixels[16*scale][24*scale][3]);
            assert(pixels[16*scale][16*scale][2] == 255);
            assert(pixels[48*scale][16*scale][1] == 255);
            assert(pixels[46*scale][40*scale][1] == 255);
            assert(pixels[48*scale][70*scale][0] == 255);
            assert(pixels[48*scale][106*scale][2] == 255);
            int ink=0, partial=0;
            for (int y=0; y<32*scale; y++) for (int x=0; x<w; x++) {
                int a = pixels[y][x][3];
                if (x>=32*scale && a) ink++;
                if (x<24*scale && a && a<255) partial++;
            }
            assert(ink>100 && partial>0);
            printf("Metal %dx passed on %s\n", scale, out.device.name.UTF8String);
        }
    }
}

void eg_test_gallery(const void *canvas, void (*paint)(const void *), uint32_t width, uint32_t height,
                     const char *name, size_t len, int scale, uint32_t background, uint32_t surface) {
    @autoreleasepool {
        NSString *label = [[NSString alloc] initWithBytes:name length:len encoding:NSUTF8StringEncoding];
        NSString *path = [NSString stringWithFormat:@".build/%@-%dx.png", label, scale];
        id<MTLTexture> out = render(width, height, scale, ^{ paint(canvas); });
        BOOL saved = EGWritePNG(out, path);
        assert(saved);
        // Round-trip the PNG to catch swaps between BGRA, RGBA and ARGB.
        NSBitmapImageRep *image = [NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:path]];
        assert(image.pixelsWide == width*scale && image.pixelsHigh == height*scale);
        NSUInteger pixel[4];
        [image getPixel:pixel atX:0 y:0];
        assert((pixel[0] << 16 | pixel[1] << 8 | pixel[2]) == background && pixel[3] == 255);
        // Check the panel fill, and require content in the page body
        // distinct from the dock background (even with an empty log).
        [image getPixel:pixel atX:12*scale y:100*scale];
        assert((pixel[0] << 16 | pixel[1] << 8 | pixel[2]) == surface);
        int empty[3] = {surface >> 16 & 255, surface >> 8 & 255, surface & 255};
        int painted = 0;
        for (uint32_t y=82; y<height-16 && painted<25; y+=3) {
            for (uint32_t x=245; x<width-18; x+=3) {
                [image getPixel:pixel atX:x*scale y:y*scale];
                for (int c=0; c<3; c++) if (abs((int)pixel[c] - empty[c]) > 45) { painted++; break; }
            }
        }
        assert(painted>=25);
        printf("Checked %s\n", path.fileSystemRepresentation);
    }
}

void eg_test_pixels(const void *canvas, void (*paint)(const void *), uint32_t w, uint32_t h,
                    const uint32_t (*probes)[7], size_t count) {
    for (int scale=1; scale<=2; scale++) {
        @autoreleasepool {
            id<MTLTexture> out = render(w, h, scale, ^{ paint(canvas); });
            for (size_t i=0; i<count; i++) {
                const uint32_t *p = probes[i];
                uint8_t got[4];
                [out getBytes:got bytesPerRow:4*w*scale fromRegion:MTLRegionMake2D(p[0]*scale,p[1]*scale,1,1) mipmapLevel:0];
                int rgba[4] = {got[2], got[1], got[0], got[3]};
                for (int c=0; c<4; c++) {
                    if (abs(rgba[c] - (int)p[2+c]) > (int)p[6]) {
                        fprintf(stderr, "%dx pixel (%u,%u) is %d,%d,%d,%d instead of %u,%u,%u,%u\n", scale, p[0], p[1],
                                rgba[0], rgba[1], rgba[2], rgba[3], p[2], p[3], p[4], p[5]);
                        abort();
                    }
                }
            }
        }
    }
}
