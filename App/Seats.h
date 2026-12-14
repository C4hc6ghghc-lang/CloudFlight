#import "Glass.h"
@interface Seats : UIView <UITextFieldDelegate>
- (instancetype)initWithWidth:(CGFloat)w finish:(void(^)(void))done;
@end
