#import <Foundation/Foundation.h>

// A piece of text with everything that changes how it looks. Lookups borrow
// the caller's bytes, so a hit allocates nothing.
@interface EGKey : NSObject {
@public
    const uint8_t *bytes;
    size_t length;
    float size, scale;
    uint32_t style, color;
}
// A key that owns its bytes and can outlive the call.
- (EGKey *)stored;
@end
