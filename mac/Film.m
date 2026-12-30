#import "Painter.h"
#import <AppKit/AppKit.h>
#import <ImageIO/ImageIO.h>

// Two hundred million bytes hold any reasonable animation.
enum { MaxSide = 2048, MaxBytes = 200000000 };

static CGImageSourceRef film;
static size_t filmWidth, filmHeight;

static uint32_t delay(size_t index) {
    NSDictionary *all = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(film, index, NULL));
    // GIF, WebP and animated PNG each keep the time in a dictionary of their own.
    for (NSDictionary *part in all.allValues) {
        if (![part isKindOfClass:NSDictionary.class]) continue;
        NSNumber *time = part[@"UnclampedDelayTime"] ?: part[@"DelayTime"];
        if (time) return (uint32_t)MAX(0, MIN(60000, round(time.doubleValue * 1000)));
    }
    return 0;
}

// Returns the number of frames. Read each one, then close the film.
size_t eg_film_open(const uint8_t *bytes, size_t length, uint32_t *size) {
    @autoreleasepool {
        film = CGImageSourceCreateWithData((__bridge CFDataRef)[NSData dataWithBytes:bytes length:length], NULL);
        size_t count = film ? CGImageSourceGetCount(film) : 0;
        CGImageRef first = count ? CGImageSourceCreateImageAtIndex(film, 0, NULL) : NULL;
        if (!first) return 0;
        double w = CGImageGetWidth(first), h = CGImageGetHeight(first), fit = MIN(1, MaxSide / MAX(w, h));
        CGImageRelease(first);
        size[0] = (uint32_t)(filmWidth = MAX(1, round(w * fit)));
        size[1] = (uint32_t)(filmHeight = MAX(1, round(h * fit)));
        return MIN(count, MAX(1, MaxBytes / (filmWidth * filmHeight * 4)));
    }
}

uint32_t eg_film_frame(size_t index, uint8_t *out) {
    @autoreleasepool {
        CGImageRef frame = CGImageSourceCreateImageAtIndex(film, index, NULL);
        if (!frame) return 0;
        NSData *pixels = EGPixels([[NSImage alloc] initWithCGImage:frame size:NSZeroSize], (uint32_t)filmWidth, (uint32_t)filmHeight);
        CGImageRelease(frame);
        if (pixels.length == filmWidth * filmHeight * 4) memcpy(out, pixels.bytes, pixels.length);
        return delay(index);
    }
}

void eg_film_close(void) {
    if (film) CFRelease(film);
    film = NULL;
}
