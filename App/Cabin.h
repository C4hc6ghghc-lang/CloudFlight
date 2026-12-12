#import <Foundation/Foundation.h>
@interface Cabin : NSObject
- (BOOL)play:(NSInteger)mode;
- (void)volume:(float)volume;
- (void)stop;
@end
