#import <UIKit/UIKit.h>
@interface BoardingPass : UIView
- (instancetype)initWithRecord:(NSDictionary *)record width:(CGFloat)width tear:(void(^)(void))action;
@end
@interface BoardingStub : UIControl
- (instancetype)initWithRecord:(NSDictionary *)record width:(CGFloat)width pull:(void(^)(void))action;
@end
@interface Cinematic : UIView
+ (void)playIn:(UIView *)parent landing:(BOOL)landing completion:(void(^)(void))action;
@end
