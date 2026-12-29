#import "frame_model.h"
#include <stdatomic.h>
#include "mac_film.h"

/* After publication only the movie decoder thread uses this model. */
static RRFrameModel *model;
static atomic_bool ready;
static bool trace;

void rr_film_prepare(void)
{
    trace = getenv("RR95_TRACE") != NULL;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        @autoreleasepool {
            NSString *path = NSProcessInfo.processInfo.arguments.firstObject;
            NSString *contents = path.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent;
            NSURL *package = [NSURL fileURLWithPath:[contents stringByAppendingPathComponent:@"Resources/RideFilm.mlpackage"]];
            model = [[RRFrameModel alloc] initWithPackage:package];
            atomic_store(&ready, model != nil);
            if (trace && model) fprintf(stderr, "HD film: ready (320x192 -> 1280x768)\n");
        }
    });
}

bool rr_film_frame(const uint32_t *pixels, uint32_t rows, bool first, void (*send)(const void *, size_t))
{
    /* A playback stall only affects this clip. Keep the loaded model for
     * the next clip, but never retry a failed prediction on a broken model. */
    static unsigned slow, frames;
    if (first) slow = frames = 0;
    if (slow >= 4 || !atomic_load(&ready)) return false;
    @autoreleasepool {
        uint64_t start = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
        /* The 15 showroom films are 20 lines shorter. Extend their edge
         * rows, then crop the margin after inference to preserve framing. */
        if (rows > FrameHeight || !rows) return false;
        const uint32_t margin = (FrameHeight - rows) / 2;
        if (margin) {
            static uint32_t padded[FrameHeight][FrameWidth];
            for (int j = 0; j < FrameHeight; ++j) {
                int y = MIN((int)rows - 1, MAX(0, j - (int)margin));
                memcpy(padded[j], pixels + y * FrameWidth, sizeof padded[j]);
            }
            pixels = padded[0];
        }
        BOOL ok = [model render:pixels output:^(const uint8_t *base, size_t stride) {
            enum { width = FrameWidth * FrameScale, line = width * 4 };
            const uint32_t height = rows * FrameScale;
            base += margin * FrameScale * stride;
            const uint32_t header[] = {12 + line * height, 4, width, height};
            send(header, sizeof header);
            if (stride == line) send(base, line * height);
            else for (uint32_t y = 0; y < height; ++y) send(base + y * stride, line);
        }];
        if (!ok) {
            if (trace) fprintf(stderr, "HD film: prediction failed, using shader\n");
            atomic_store(&ready, false);
            return false;
        }

        /* Leave room in the original 15 fps budget for playback on slower
         * machines. One slow first inference or a transient stall is fine. */
        uint64_t elapsed = clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - start;
        slow = elapsed > 54000000 ? slow + 1 : 0;
        if (trace && (frames++ % 60 == 0 || slow >= 4))
            fprintf(stderr, "HD film: %u frames, %.1f ms%s\n", frames, elapsed / 1.e6,
                    slow >= 4 ? ", using shader" : "");
        return true;
    }
}
