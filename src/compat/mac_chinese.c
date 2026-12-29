#include "gdi_internal.h"

#include <CoreGraphics/CoreGraphics.h>
#include <CoreText/CoreText.h>
#include <limits.h>
#include <math.h>

/* Measure and rasterize the same shaped line in device pixels. The game can
 * supply a byte-limited prefix that ends inside the last UTF-8 character. */
static CFAttributedStringRef mac_run(const char *text, int length, int height)
{
    if (!text || length <= 0 || height <= 0) return NULL;
    CFStringRef string = NULL;
    for (int trim = 0; trim <= 3 && trim < length && !string; ++trim) {
        string = CFStringCreateWithBytes(NULL, (const UInt8 *)text, length - trim, kCFStringEncodingUTF8, false);
    }
    if (!string) return NULL;

    CTFontRef font = CTFontCreateWithName(CFSTR("PingFangSC-Semibold"), 0.66 * height, NULL);
    if (!font) {
        CFRelease(string);
        return NULL;
    }
    const void *keys[] = {kCTFontAttributeName, kCTForegroundColorFromContextAttributeName};
    const void *values[] = {font, kCFBooleanTrue};
    CFDictionaryRef attrs = CFDictionaryCreate(NULL, keys, values, 2, &kCFTypeDictionaryKeyCallBacks,
                                               &kCFTypeDictionaryValueCallBacks);
    CFAttributedStringRef run = attrs ? CFAttributedStringCreate(NULL, string, attrs) : NULL;
    if (attrs) CFRelease(attrs);
    CFRelease(font);
    CFRelease(string);
    return run;
}

static CTLineRef mac_line(const char *text, int length, int height)
{
    CFAttributedStringRef run = mac_run(text, length, height);
    if (!run) return NULL;
    CTLineRef line = CTLineCreateWithAttributedString(run);
    CFRelease(run);
    return line;
}

/* Core Text chooses a line break around punctuation and Latin words.
 * Convert its UTF-16 break index back to the game's bytes. */
int rr_mac_fit(const char *text, int length, int height, int width)
{
    if (width <= 0) return 0;
    CFAttributedStringRef run = mac_run(text, length, height);
    if (!run) return 0;
    CTTypesetterRef setter = CTTypesetterCreateWithAttributedString(run);
    CFIndex bytes = 0;
    if (setter) {
        CFIndex count = CTTypesetterSuggestLineBreak(setter, 0, width);
        CFStringGetBytes(CFAttributedStringGetString(run), CFRangeMake(0, count),
                         kCFStringEncodingUTF8, 0, false, NULL, 0, &bytes);
        CFRelease(setter);
    }
    CFRelease(run);
    return (int)bytes;
}

int rr_mac_width(const char *text, int length, int height)
{
    CTLineRef line = mac_line(text, length, height);
    if (!line) return 0;
    double width = CTLineGetTypographicBounds(line, NULL, NULL, NULL);
    CFRelease(line);
    return width > 0 && width < INT_MAX ? (int)ceil(width) : 0;
}

void rr_mac_draw(GdiDC *dc, RRGdiPoint origin, const char *text, int length, int height, const RRGdiRect *limit)
{
    if (!dc || !dc->state.bitmap) return;
    CTLineRef line = mac_line(text, length, height);
    if (!line) return;
    CGFloat ascent, descent;
    double advance = CTLineGetTypographicBounds(line, &ascent, &descent, NULL);
    if (!(advance > 0 && advance < INT_MAX)) goto done;
    int width = (int)ceil(advance);
    if (limit) {
        if (limit->left >= limit->right || limit->top >= limit->bottom) goto done;
        if (width > (int64_t)limit->right - limit->left) origin.x = limit->left;
        int64_t room = (int64_t)limit->right - origin.x;
        if (room <= 0) goto done;
        if (room < width) width = (int)room;
    }
    if ((int64_t)width * height > 64 * 1024 * 1024 || origin.x > INT_MAX - width ||
        origin.y > INT_MAX - height) goto done;
    RRGdiRect area = {origin.x, origin.y, origin.x + width, origin.y + height};
    if (area.right <= 0 || area.bottom <= 0 || area.left >= dc->state.bitmap->width ||
        area.top >= dc->state.bitmap->height) goto done;

    CGContextRef ctx = CGBitmapContextCreate(NULL, width, height, 8, 0, NULL, kCGImageAlphaOnly);
    if (!ctx) goto done;
    CGContextSetShouldSmoothFonts(ctx, false);
    CGContextSetShouldAntialias(ctx, true);
    CGContextSetGrayFillColor(ctx, 1, 1);
    if (width < advance) CGContextScaleCTM(ctx, width / advance, 1);
    CGContextSetTextPosition(ctx, 0, (height - ascent + descent) * 0.5);
    CTLineDraw(line, ctx);

    /* GDI expects four-bit coverage. Indexed and 16-bit surfaces treat any
     * nonzero value as opaque, so threshold before passing them the mask. */
    bool gray = dc->state.bitmap->bpp >= 24 &&
                (!dc->state.font || dc->state.font->log.quality != RR_GDI_NONANTIALIASED_QUALITY);
    uint8_t *mask = CGBitmapContextGetData(ctx);
    int stride = (int)CGBitmapContextGetBytesPerRow(ctx);
    for (int y = 0; y < height; ++y) {
        uint8_t *row = mask + (size_t)y * stride;
        for (int x = 0; x < width; ++x)
            row[x] = gray ? row[x] >> 4 : (row[x] >= 112 ? 15 : 0);
    }
    gdi_put_coverage(dc, &area, mask, stride, gray, dc->state.text_color, limit);
    CGContextRelease(ctx);
done:
    CFRelease(line);
}
