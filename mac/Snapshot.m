#import "Snapshot.h"
#import <AppKit/AppKit.h>

id<MTLTexture> EGCopyFrame(id<MTLTexture> source, id<MTLCommandBuffer> commands) {
    MTLTextureDescriptor *desc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:source.pixelFormat
        width:source.width height:source.height mipmapped:NO];
    desc.storageMode = MTLStorageModeShared;
    id<MTLTexture> copy = [source.device newTextureWithDescriptor:desc];
    if (!copy) return nil;
    id<MTLBlitCommandEncoder> blit = [commands blitCommandEncoder];
    if (!blit) return nil;
    [blit copyFromTexture:source toTexture:copy];
    [blit endEncoding];
    return copy;
}

BOOL EGWritePNG(id<MTLTexture> frame, NSString *path) {
    if (frame.pixelFormat != MTLPixelFormatBGRA8Unorm) return NO;
    NSUInteger w = frame.width, h = frame.height;
    NSBitmapImageRep *image = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL pixelsWide:w pixelsHigh:h bitsPerSample:8
        samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace
        bitmapFormat:0 bytesPerRow:4*w bitsPerPixel:32];
    if (!image.bitmapData) return NO;
    [frame getBytes:image.bitmapData bytesPerRow:image.bytesPerRow
         fromRegion:MTLRegionMake2D(0, 0, w, h) mipmapLevel:0];
    // The renderer stores BGRA. The bitmap's PNG encoder expects RGBA bytes.
    uint8_t *pixels = image.bitmapData;
    for (NSUInteger i = 0; i < w*h; i++) {
        uint8_t b = pixels[i*4];
        pixels[i*4] = pixels[i*4+2];
        pixels[i*4+2] = b;
    }
    NSData *png = [image representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    return [png writeToFile:path atomically:YES];
}
