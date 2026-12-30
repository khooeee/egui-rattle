#import <AppKit/AppKit.h>
#import <CoreText/CoreText.h>
#import "Painter.h"

// List the printable characters that a face covers without a fallback font.
size_t eg_glyphs(uint32_t style, uint32_t *out, size_t capacity) {
    CTFontRef font = EGFont(14, style);
    CFCharacterSetRef set = CTFontCopyCharacterSet(font);
    NSCharacterSet *control = NSCharacterSet.controlCharacterSet, *blank = NSCharacterSet.whitespaceAndNewlineCharacterSet;
    NSCharacterSet *illegal = NSCharacterSet.illegalCharacterSet;
    size_t n = 0;
    for (uint32_t c = 0x21; c < 0x20000; c++) {
        if (c >= 0xD800 && c < 0xF900) continue;
        if (!CFCharacterSetIsLongCharacterMember(set, c)) continue;
        if ([control longCharacterIsMember:c] || [blank longCharacterIsMember:c] || [illegal longCharacterIsMember:c]) continue;
        if (n < capacity) out[n] = c;
        n++;
    }
    CFRelease(set);
    CFRelease(font);
    return n;
}

// The Unicode name in lower case, or nothing for unnamed characters.
size_t eg_char_name(uint32_t c, uint8_t *out, size_t capacity) {
    @autoreleasepool {
        uint32_t code = CFSwapInt32HostToLittle(c);
        NSString *s = [[NSString alloc] initWithBytes:&code length:4 encoding:NSUTF32LittleEndianStringEncoding];
        if (!s) return 0;
        NSMutableString *name = [s mutableCopy];
        CFStringTransform((__bridge CFMutableStringRef)name, NULL, kCFStringTransformToUnicodeName, false);
        // ASCII letters stay as they are, others become \N{NAME}.
        NSRange open = [name rangeOfString:@"{"], close = [name rangeOfString:@"}"];
        if (open.location == NSNotFound || close.location == NSNotFound) return 0;
        NSUInteger start = NSMaxRange(open);
        NSString *plain = [name substringWithRange:NSMakeRange(start, close.location - start)].lowercaseString;
        const char *bytes = plain.UTF8String;
        size_t n = strlen(bytes);
        if (n <= capacity) memcpy(out, bytes, n);
        return n;
    }
}
