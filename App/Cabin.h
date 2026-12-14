#import <Foundation/Foundation.h>
@interface Cabin : NSObject
- (BOOL)play:(NSInteger)mode;
- (void)volume:(float)volume;
- (void)stop;
@end

@interface Announcer : NSObject
- (void)departFor:(NSString *)city;
- (void)arriveAt:(NSString *)city;
- (void)stop;
@end
