#import "../mac/Painter.h"
#include <assert.h>
#include <stdio.h>

void eg_rect(EGDraw d);
void eg_text(EGDraw d, const uint8_t *bytes, size_t n, float size, uint32_t weight);
void eg_image(EGDraw d, const uint8_t *bytes, uint32_t w, uint32_t h);

int main(void) {
    @autoreleasepool {
        id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
        assert(gpu && "Metal device required for the renderer tests");
        EGPainter *painter = [[EGPainter alloc] initWithDevice:gpu];
        assert(painter);
        id<MTLCommandQueue> queue = [gpu newCommandQueue];
        for (int scale=1; scale<=2; scale++) {
            int w=160*scale, h=64*scale;
            MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                width:w height:h mipmapped:NO];
            td.usage = MTLTextureUsageRenderTarget;
            td.storageMode = MTLStorageModeShared;
            id<MTLTexture> out = [gpu newTextureWithDescriptor:td];
            MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
            pass.colorAttachments[0].texture = out;
            pass.colorAttachments[0].loadAction = MTLLoadActionClear;
            pass.colorAttachments[0].clearColor = MTLClearColorMake(0,0,0,0);
            pass.colorAttachments[0].storeAction = MTLStoreActionStore;
            id<MTLCommandBuffer> commands = [queue commandBuffer];
            id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
            [painter begin:encoder size:CGSizeMake(160,64) pixels:CGSizeMake(w,h)];
            eg_rect((EGDraw){{0,0,32,32}, {0,0,24,32}, 0xff0000, 8, 0, 1});
            EGDraw text = {{32,0,128,32}, {32,0,128,32}, 0xffffff, 0, 0, 1};
            eg_text(text, (const uint8_t *)"Rattle", 6, 16, 1);
            uint8_t green[] = {0,255,0,255};
            eg_image((EGDraw){{0,32,32,32}, {0,0,160,64}, 0xffffff,0,0,1}, green,1,1);
            [painter end];
            [encoder endEncoding];
            [commands commit];
            [commands waitUntilCompleted];
            assert(commands.status == MTLCommandBufferStatusCompleted);
            uint8_t pixels[128][320][4];
            [out getBytes:pixels bytesPerRow:sizeof pixels[0] fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
            assert(!pixels[0][0][3] && !pixels[16*scale][24*scale][3]);
            assert(pixels[16*scale][16*scale][2] == 255);
            assert(pixels[48*scale][16*scale][1] == 255);
            int ink=0, partial=0;
            for (int y=0; y<32*scale; y++) for (int x=0; x<w; x++) {
                int a = pixels[y][x][3];
                if (x>=32*scale && a) ink++;
                if (x<24*scale && a && a<255) partial++;
            }
            assert(ink>100 && partial>0);
            printf("Metal %dx passed on %s\n", scale, gpu.name.UTF8String);
        }
    }
}
