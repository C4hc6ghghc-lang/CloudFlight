#import "Glass.h"

#if !__has_include(<UIKit/UIGlassEffect.h>)
@interface UIButtonConfiguration (GlassCompatibility)
+ (instancetype)clearGlassButtonConfiguration;
+ (instancetype)glassButtonConfiguration;
@end
#endif

@implementation Glass {
    UIView *_marker;
}
+ (instancetype)title:(NSString *)title symbol:(NSString *)symbol action:(void (^)(void))action {
    Glass *g = [[Glass alloc] initWithFrame:CGRectZero];
    g.isAccessibilityElement = YES;
    g.accessibilityTraits = UIAccessibilityTraitButton;
    g.accessibilityLabel = title;
    [g refresh];
    g->_marker=[UIView new];
    g->_marker.backgroundColor=Foreground;
    g->_marker.userInteractionEnabled=NO;
    g->_marker.layer.cornerRadius=1.6;
    [g addSubview:g->_marker];
    g.caption = [UILabel new];
    g.caption.text = title;
    g.caption.font = font(15,UIFontWeightSemibold);
    g.caption.textColor = Foreground;
    g.caption.adjustsFontSizeToFitWidth = YES;
    g.caption.minimumScaleFactor = .65;
    [g addSubview:g.caption];
    g.glyph = [[UIImageView alloc] initWithImage:symbol ? [UIImage systemImageNamed:symbol] : nil];
    g.glyph.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightMedium];
    g.glyph.contentMode = UIViewContentModeCenter;
    g.glyph.tintColor = Foreground;
    [g addSubview:g.glyph];
    [g addAction:[UIAction actionWithHandler:^(__kindof UIAction *sender){
        if ([Prefs boolForKey:@"haptic"]) [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        action();
    }] forControlEvents:UIControlEventTouchUpInside];
    [g refresh];
    return g;
}
- (void)refresh {
    // UIKit owns the material, highlights and touch animation. No tint, mask,
    // gradient, extra blur, alpha overlay or custom rim on top of the glass.
    BOOL clear=[Prefs boolForKey:@"nativeClear"];
    UIButtonConfiguration *style=nil;
#if __has_include(<UIKit/UIGlassEffect.h>)
    if (@available(iOS 26.0,*)) {
        style=clear?UIButtonConfiguration.clearGlassButtonConfiguration:UIButtonConfiguration.glassButtonConfiguration;
    }
#else
    if([UIButtonConfiguration respondsToSelector:@selector(clearGlassButtonConfiguration)])
        style=clear?UIButtonConfiguration.clearGlassButtonConfiguration:UIButtonConfiguration.glassButtonConfiguration;
#endif
    if(!style){
        style=UIButtonConfiguration.plainButtonConfiguration;
        style.background.backgroundColor=ink(UIAccessibilityIsReduceTransparencyEnabled()?.22:(clear?.045:.12));
    }
    style.cornerStyle=UIButtonConfigurationCornerStyleCapsule;
    style.contentInsets=NSDirectionalEdgeInsetsZero;
    self.configuration=style;
    self.caption.textColor=self.glyph.tintColor=self.destructive?UIColor.systemRedColor:Foreground;
    self.accessibilityTraits = UIAccessibilityTraitButton | (self.chosen ? UIAccessibilityTraitSelected : 0);
    _marker.hidden=!self.chosen;
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if(!self.caption||!self.glyph)return;
    [self bringSubviewToFront:self.caption];
    [self bringSubviewToFront:self.glyph];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    _marker.frame=CGRectMake((w-3.2)/2,h-8,3.2,3.2);
    [self bringSubviewToFront:_marker];
    CGFloat icon = self.glyph.image ? 24 : 0;
    CGFloat gap = icon && self.caption.text.length ? 7 : 0;
    CGFloat width = MIN(self.caption.intrinsicContentSize.width,MAX(0,w-icon-gap-12));
    CGFloat x = (w-icon-gap-width)/2;
    self.glyph.frame = CGRectMake(x,0,icon,h);
    self.caption.frame = CGRectMake(x+icon+gap,0,width,h);
}
@end
