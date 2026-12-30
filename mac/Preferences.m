#import <Foundation/Foundation.h>

static NSUserDefaults *preferences(void) {
    static NSUserDefaults *settings;
    if (!settings) settings = [[NSUserDefaults alloc] initWithSuiteName:@"dev.egui-rattle.preferences"];
    return settings;
}

static NSString *name(const uint8_t *key, size_t len) {
    NSString *s = [[NSString alloc] initWithBytes:key length:len encoding:NSUTF8StringEncoding];
    return [@"app." stringByAppendingString:s];
}

size_t eg_read(const uint8_t *key, size_t len, uint8_t *dst, size_t capacity) {
    NSData *value = [preferences() dataForKey:name(key,len)];
    if (!value) return SIZE_MAX;
    if (value.length && value.length <= capacity) memcpy(dst, value.bytes, value.length);
    return value.length;
}

void eg_save(const uint8_t *key, size_t len, const uint8_t *bytes, size_t length) {
    [preferences() setObject:[NSData dataWithBytes:bytes length:length] forKey:name(key,len)];
}
