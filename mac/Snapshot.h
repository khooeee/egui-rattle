#import <Metal/Metal.h>

// Encode a copy before presenting the drawable. Read it after GPU completion.
id<MTLTexture> EGCopyFrame(id<MTLTexture> source, id<MTLCommandBuffer> commands);
BOOL EGWritePNG(id<MTLTexture> frame, NSString *path);
