#import "Cache.h"

@implementation EGKey {
    NSData *_owned;
}
- (NSUInteger)hash {
    uint64_t h = 0xcbf29ce484222325 ^ length;
    size_t i = 0;
    for (; i + 8 <= length; i += 8) {
        uint64_t word;
        memcpy(&word, bytes + i, 8);
        h = (h ^ word) * 0x100000001b3;
        h ^= h >> 29;
    }
    for (; i < length; i++) h = (h ^ bytes[i]) * 0x100000001b3;
    uint32_t a, b;
    memcpy(&a, &size, 4);
    memcpy(&b, &scale, 4);
    h = (h ^ ((uint64_t)a << 32 | b)) * 0x100000001b3;
    h = (h ^ ((uint64_t)style << 32 | color)) * 0x100000001b3;
    return h ^ h >> 32;
}
- (BOOL)isEqual:(id)other {
    EGKey *k = other;
    return length == k->length && size == k->size && scale == k->scale && style == k->style &&
           color == k->color && !memcmp(bytes, k->bytes, length);
}
- (EGKey *)stored {
    EGKey *k = [EGKey new];
    k->_owned = [NSData dataWithBytes:bytes length:length];
    k->bytes = k->_owned.bytes;
    k->length = length;
    k->size = size;
    k->scale = scale;
    k->style = style;
    k->color = color;
    return k;
}
@end
