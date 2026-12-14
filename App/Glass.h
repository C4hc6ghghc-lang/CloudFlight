#import <UIKit/UIKit.h>
#define Prefs NSUserDefaults.standardUserDefaults
#define White UIColor.whiteColor
#define Foreground UIColor.labelColor
static inline UIColor *ink(CGFloat a) { return [Foreground colorWithAlphaComponent:a]; }
static inline UIColor *rgb(unsigned n,CGFloat a) { return [UIColor colorWithRed:(n>>16)/255.0 green:((n>>8)&255)/255.0 blue:(n&255)/255.0 alpha:a]; }
static inline UIFont *font(CGFloat size,UIFontWeight weight) {return [UIFont systemFontOfSize:size weight:weight];}
@interface Glass : UIButton
@property(nonatomic,strong) UILabel *caption;
@property(nonatomic,strong) UIImageView *glyph;
@property(nonatomic) BOOL accent;
@property(nonatomic) BOOL destructive;
@property(nonatomic) BOOL chosen;
+ (instancetype)title:(NSString *)title symbol:(NSString *)symbol action:(void (^)(void))action;
- (void)refresh;
@end
