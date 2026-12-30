#import "Cache.h"
#import "Painter.h"
#import <AppKit/AppKit.h>

// App-owned faces are immutable, so text-cache keys never change meaning.
static NSMutableDictionary<NSNumber *, NSFont *> *fonts;
static NSMutableDictionary<NSNumber *, NSFont *> *sized;
static NSCache<EGKey *, NSNumber *> *widths;

uint32_t eg_font(uint32_t slot, const uint8_t *bytes, size_t length) {
    if (slot < 2 || slot > (UINT32_MAX >> 2) || !length || fonts[@(slot)]) return 0;
    NSData *data = [NSData dataWithBytes:bytes length:length];
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)data);
    if (!provider) return 0;
    CGFontRef font = CGFontCreateWithDataProvider(provider);
    CGDataProviderRelease(provider);
    if (!font) return 0;
    NSFont *face = CFBridgingRelease(CTFontCreateWithGraphicsFont(font, 14, NULL, NULL));
    CGFontRelease(font);
    if (!face) return 0;
    if (!fonts) fonts = [NSMutableDictionary dictionary];
    fonts[@(slot)] = face;
    return 1;
}

// A slot without a loaded face falls back to the system font.
uint32_t EGStyle(uint32_t weight) {
    return (weight >> 2) > 1 && !fonts[@(weight >> 2)] ? weight & 3 : weight;
}

static NSFont *makeFont(CGFloat size, uint32_t weight) {
    uint32_t slot = weight >> 2;
    CGFloat bold = (weight & 1) ? NSFontWeightSemibold : NSFontWeightRegular;
    NSFont *font = slot == 1 ? [NSFont monospacedSystemFontOfSize:size weight:bold]
                             : [NSFont systemFontOfSize:size weight:bold];
    NSFont *custom = fonts[@(slot)];
    if (custom) font = CFBridgingRelease(CTFontCreateCopyWithAttributes(
        (__bridge CTFontRef)custom, size, NULL, NULL)) ?: font;
    NSFontTraitMask traits = ((weight & 2) ? NSItalicFontMask : 0) |
                             ((custom && (weight & 1)) ? NSBoldFontMask : 0);
    if (traits) font = [NSFontManager.sharedFontManager convertFont:font toHaveTrait:traits] ?: font;
    return font;
}

CTFontRef EGFont(CGFloat size, uint32_t weight) {
    weight = EGStyle(weight);
    float points = size;
    uint32_t bits;
    memcpy(&bits, &points, 4);
    NSNumber *key = @((uint64_t)bits << 32 | weight);
    NSFont *font = sized[key];
    if (!font) {
        // Zooming can ask for many sizes. Start over instead of keeping all.
        if (!sized || sized.count >= 256) sized = [NSMutableDictionary dictionary];
        sized[key] = font = makeFont(size, weight);
    }
    return (CTFontRef)CFBridgingRetain(font);
}

CTLineRef EGLine(const uint8_t *bytes, size_t len, CGFloat size, uint32_t weight, NSColor *color) {
    NSString *s = [[NSString alloc] initWithBytes:bytes length:len encoding:NSUTF8StringEncoding];
    if (!s) return NULL;
    NSFont *font = CFBridgingRelease(EGFont(size, weight));
    NSDictionary *attrs = @{NSFontAttributeName:font, NSForegroundColorAttributeName:color};
    NSAttributedString *line = [[NSAttributedString alloc] initWithString:s attributes:attrs];
    return CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)line);
}

float eg_width(const uint8_t *bytes, size_t len, float size, uint32_t weight) {
    if (!len) return 0;
    static EGKey *probe;
    if (!probe) {
        probe = [EGKey new];
        widths = [NSCache new];
        widths.countLimit = 16384;
    }
    probe->bytes = bytes;
    probe->length = len;
    probe->size = size;
    probe->style = EGStyle(weight);
    // Long lines are rare and would fill the cache with text.
    BOOL keep = len <= 512;
    NSNumber *known = keep ? [widths objectForKey:probe] : nil;
    if (known) return known.floatValue;
    CTLineRef line = EGLine(bytes, len, size, weight, NSColor.whiteColor);
    if (!line) return 0;
    double width = CTLineGetTypographicBounds(line, NULL, NULL, NULL);
    CFRelease(line);
    if (keep) [widths setObject:@((float)width) forKey:[probe stored]];
    return width;
}

// Shape a line once and return the logical position of every byte, plus the
// end. Bytes inside a character share its start.
uint32_t eg_offsets(const uint8_t *bytes, size_t len, float size, uint32_t weight, float *out) {
    CTLineRef line = EGLine(bytes, len, size, weight, NSColor.whiteColor);
    if (!line) return 0;
    CFIndex units = CTLineGetStringRange(line).length;
    double *advance = calloc(units + 1, sizeof *advance);
    for (id item in (__bridge NSArray *)CTLineGetGlyphRuns(line)) {
        CTRunRef run = (__bridge CTRunRef)item;
        CFIndex n = CTRunGetGlyphCount(run);
        CGSize *sizes = malloc(n * sizeof *sizes);
        CFIndex *at = malloc(n * sizeof *at);
        CTRunGetAdvances(run, CFRangeMake(0, 0), sizes);
        CTRunGetStringIndices(run, CFRangeMake(0, 0), at);
        for (CFIndex i = 0; i < n; i++) if (at[i] >= 0 && at[i] < units) advance[at[i]] += sizes[i].width;
        free(sizes);
        free(at);
    }
    CFRelease(line);
    double x = 0;
    CFIndex unit = 0;
    for (size_t i = 0; i < len;) {
        uint8_t c = bytes[i];
        size_t n = c < 0x80 ? 1 : c < 0xe0 ? 2 : c < 0xf0 ? 3 : 4;
        for (size_t k = 0; k < n && i + k < len; k++) out[i+k] = x;
        for (int k = 0; k < (n == 4 ? 2 : 1) && unit < units; k++) x += advance[unit++];
        i += n;
    }
    out[len] = x;
    free(advance);
    return 1;
}
