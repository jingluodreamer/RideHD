#import <Foundation/Foundation.h>

enum { FrameWidth = 320, FrameHeight = 192, FrameScale = 4 };

@interface RRFrameModel : NSObject
- (instancetype)initWithPackage:(NSURL *)package;
- (BOOL)render:(const uint32_t *)xrgb output:(void (^)(const uint8_t *, size_t))output;
@end
