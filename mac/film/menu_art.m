#import "../../src/hd/frame_model.h"
#import <Accelerate/Accelerate.h>
#import <ImageIO/ImageIO.h>

/* Restore the installed JPEG backgrounds before compositing the original UI.
 * Keep the unmodified .RRI files in the game data, and emit only the optional
 * 2x artwork supported by rr95's menu renderer. */
enum { W = 640, H = 480, S = FrameScale, Bitmap = kCGBitmapByteOrder32Little | kCGImageAlphaNoneSkipFirst };
static uint32_t source[H][W], tile[FrameHeight][FrameWidth];
static uint32_t enlarged[H * S][W * S], final[H * 2][W * 2];

static CGContextRef bitmap(void *bytes, size_t w, size_t h)
{
    CGColorSpaceRef rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(bytes, w, h, 8, w * 4, rgb, Bitmap);
    CGColorSpaceRelease(rgb);
    return context;
}

static BOOL read_picture(NSURL *url)
{
    CGImageSourceRef data = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    if (!data) return NO;
    CGImageRef image = CGImageSourceCreateImageAtIndex(data, 0, NULL);
    CFRelease(data);
    if (!image) return NO;
    BOOL ok = CGImageGetWidth(image) == W && CGImageGetHeight(image) == H;
    if (ok) {
        CGContextRef ctx = bitmap(source, W, H);
        if (ctx) {
            CGContextDrawImage(ctx, CGRectMake(0, 0, W, H), image);
            CGContextRelease(ctx);
        } else ok = NO;
    }
    CGImageRelease(image);
    return ok;
}

static BOOL prepare(RRFrameModel *model, NSURL *url)
{
    /* Overlap each tile by the network's receptive field. Discard the margin
     * rather than blending different predictions across faces. */
    for (int row = 0; row < 4; ++row) {
        for (int col = 0; col < 3; ++col) {
            @autoreleasepool {
                int x = col * W / 3, y = row * H / 4;
                int width = (col + 1) * W / 3 - x;
                int padX = (FrameWidth - width) / 2, padY = (FrameHeight - H / 4) / 2;
                for (int j = 0; j < FrameHeight; ++j) {
                    int v = MIN(H - 1, MAX(0, y + j - padY));
                    for (int i = 0; i < FrameWidth; ++i)
                        tile[j][i] = source[v][MIN(W - 1, MAX(0, x + i - padX))];
                }
                BOOL ok = [model render:tile[0] output:^(const uint8_t *data, size_t stride) {
                    for (int j = 0; j < H * S / 4; ++j)
                        memcpy(&enlarged[y * S + j][x * S], data + (padY * S + j) * stride + padX * S * 4,
                               width * S * 4);
                }];
                if (!ok) return NO;
            }
        }
    }
    vImage_Buffer src = {enlarged, H * S, W * S, W * S * 4};
    vImage_Buffer dest = {final, H * 2, W * 2, W * 2 * 4};
    if (vImageScale_ARGB8888(&src, &dest, NULL, kvImageHighQualityResampling) != kvImageNoError) return NO;
    CGContextRef ctx = bitmap(final, W * 2, H * 2);
    if (!ctx) return NO;
    CGImageRef image = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    if (!image) return NO;
    CGImageDestinationRef png = CGImageDestinationCreateWithURL((__bridge CFURLRef)url, CFSTR("public.png"), 1, NULL);
    BOOL ok = NO;
    if (png) {
        CGImageDestinationAddImage(png, image, NULL);
        ok = CGImageDestinationFinalize(png);
        CFRelease(png);
    }
    CGImageRelease(image);
    return ok;
}

int main(int argc, const char *argv[])
{
    @autoreleasepool {
        if (argc != 4) return 2;
        RRFrameModel *model = [[RRFrameModel alloc] initWithPackage:[NSURL fileURLWithPath:@(argv[1])]];
        if (!model) return 1;
        NSURL *images = [NSURL fileURLWithPath:@(argv[2])];
        NSURL *output = [NSURL fileURLWithPath:@(argv[3])];
        NSFileManager *fm = NSFileManager.defaultManager;
        int count = 0;
        for (NSString *folder in @[@"CHARS", @"RESTROOM"]) {
            NSURL *from = [images URLByAppendingPathComponent:folder];
            NSURL *to = [output URLByAppendingPathComponent:folder];
            if (![fm createDirectoryAtURL:to withIntermediateDirectories:YES attributes:nil error:nil]) return 1;
            for (NSString *file in [fm contentsOfDirectoryAtPath:from.path error:nil]) {
                @autoreleasepool {
                    if ([file hasPrefix:@"."] || ![file.pathExtension.uppercaseString isEqualToString:@"RRI"]) continue;
                    NSURL *url = [[to URLByAppendingPathComponent:file.stringByDeletingPathExtension]
                                  URLByAppendingPathExtension:@"png"];
                    if ([url checkResourceIsReachableAndReturnError:nil]) continue;
                    if (!read_picture([from URLByAppendingPathComponent:file])) continue;
                    if (!prepare(model, url)) return 1;
                    ++count;
                }
            }
        }
        printf("已生成 %d 张 1280×960 人物和休息室插画。\n", count);
        return 0;
    }
}
