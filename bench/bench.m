#import "../mac/Painter.h"
#import "../mac/Snapshot.h"
#import <QuartzCore/QuartzCore.h>
#include <mach/mach.h>

double eg_seconds(void) { return CACurrentMediaTime(); }

// The same figure as Activity Monitor's Memory column.
double eg_footprint(void) {
    task_vm_info_data_t info;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) != KERN_SUCCESS) return 0;
    return info.phys_footprint / 1048576.0;
}

// Median milliseconds to encode one frame on the CPU, without the GPU wait.
double eg_bench_render(const void *canvas, void (*paint)(const void *), uint32_t w, uint32_t h, uint32_t frames) {
    static EGPainter *painter;
    static id<MTLCommandQueue> queue;
    if (!painter) {
        id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
        painter = [[EGPainter alloc] initWithDevice:gpu];
        queue = [gpu newCommandQueue];
    }
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
        width:w*2 height:h*2 mipmapped:NO];
    td.usage = MTLTextureUsageRenderTarget;
    td.storageMode = MTLStorageModePrivate;
    id<MTLTexture> out = [queue.device newTextureWithDescriptor:td];
    NSMutableArray<NSNumber *> *times = [NSMutableArray array];
    for (uint32_t i = 0; i < frames; i++) @autoreleasepool {
        MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
        pass.colorAttachments[0].texture = out;
        pass.colorAttachments[0].loadAction = MTLLoadActionClear;
        pass.colorAttachments[0].storeAction = MTLStoreActionStore;
        id<MTLCommandBuffer> commands = [queue commandBuffer];
        double start = CACurrentMediaTime();
        id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
        [painter begin:encoder size:CGSizeMake(w, h) pixels:CGSizeMake(w*2, h*2)];
        paint(canvas);
        [painter end];
        [encoder endEncoding];
        [times addObject:@((CACurrentMediaTime() - start) * 1000)];
        [commands commit];
        [commands waitUntilCompleted];
    }
    [times sortUsingSelector:@selector(compare:)];
    return times[frames / 2].doubleValue;
}
