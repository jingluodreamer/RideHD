#import "frame_model.h"
#import <CoreML/CoreML.h>
#import <CoreVideo/CoreVideo.h>

/* A serial, fixed-size model for both Cinepak playback and offline menu
 * preparation. Keep the IOSurface alive through its feature provider. */
@implementation RRFrameModel {
    MLModel *_model;
    MLDictionaryFeatureProvider *_input;
}

- (instancetype)initWithPackage:(NSURL *)package
{
    self = [super init];
    if (!self || ![package checkResourceIsReachableAndReturnError:nil]) return nil;
    NSError *error = nil;
    NSURL *compiled = [MLModel compileModelAtURL:package error:&error];
    if (compiled) {
        MLModelConfiguration *config = [MLModelConfiguration new];
        config.computeUnits = MLComputeUnitsCPUAndNeuralEngine;
        _model = [MLModel modelWithContentsOfURL:compiled configuration:config error:&error];
        [[NSFileManager defaultManager] removeItemAtURL:compiled error:nil];
    }
    if (!_model) {
        if (error) fprintf(stderr, "HD film: %s\n", error.localizedDescription.UTF8String);
        return nil;
    }
    CVPixelBufferRef buffer = NULL;
    NSDictionary *options = @{(id)kCVPixelBufferIOSurfacePropertiesKey: @{}};
    if (CVPixelBufferCreate(NULL, FrameWidth, FrameHeight, kCVPixelFormatType_32BGRA,
                            (__bridge CFDictionaryRef)options, &buffer) != kCVReturnSuccess) return nil;
    MLFeatureValue *source = [MLFeatureValue featureValueWithPixelBuffer:buffer];
    CVPixelBufferRelease(buffer);
    _input = [[MLDictionaryFeatureProvider alloc] initWithDictionary:@{@"source": source} error:&error];
    return _input ? self : nil;
}

- (BOOL)render:(const uint32_t *)xrgb output:(void (^)(const uint8_t *, size_t))output
{
    CVPixelBufferRef buffer = [_input featureValueForName:@"source"].imageBufferValue;
    if (CVPixelBufferLockBaseAddress(buffer, 0) != kCVReturnSuccess) return NO;
    uint8_t *base = CVPixelBufferGetBaseAddress(buffer);
    size_t stride = CVPixelBufferGetBytesPerRow(buffer);
    for (int y = 0; y < FrameHeight; ++y) {
        uint32_t *row = (uint32_t *)(base + y * stride);
        for (int x = 0; x < FrameWidth; ++x) row[x] = *xrgb++ | 0xff000000u;
    }
    CVPixelBufferUnlockBaseAddress(buffer, 0);

    __attribute__((objc_precise_lifetime)) id<MLFeatureProvider> result =
        [_model predictionFromFeatures:_input error:nil];
    CVPixelBufferRef frame = [result featureValueForName:@"output"].imageBufferValue;
    if (!frame || CVPixelBufferGetWidth(frame) != FrameWidth * FrameScale ||
        CVPixelBufferGetHeight(frame) != FrameHeight * FrameScale ||
        CVPixelBufferGetPixelFormatType(frame) != kCVPixelFormatType_32BGRA ||
        CVPixelBufferLockBaseAddress(frame, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess) return NO;
    output(CVPixelBufferGetBaseAddress(frame), CVPixelBufferGetBytesPerRow(frame));
    CVPixelBufferUnlockBaseAddress(frame, kCVPixelBufferLock_ReadOnly);
    return YES;
}
@end
