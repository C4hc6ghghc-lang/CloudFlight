#import "Glass.h"

// Also allow building against the older SDK for the portable device build.
// No new UIKit class is loaded until the device supports it.
#if !__has_include(<UIKit/UIGlassEffect.h>)
@interface UIVisualEffect (CloudFlightGlassAPI)
+ (instancetype)effectWithStyle:(NSInteger)style;
- (void)setInteractive:(BOOL)value;
- (void)setTintColor:(UIColor *)value;
@end
#endif

@implementation Glass {
    UIVisualEffectView *_material;
    CAGradientLayer *_light, *_rim;
    CAShapeLayer *_outline;
    CGFloat _elasticity;
}
+ (instancetype)title:(NSString *)title symbol:(NSString *)symbol action:(void (^)(void))action {
    Glass *g = [[Glass alloc] initWithFrame:CGRectZero];
    g.isAccessibilityElement = YES;
    g.accessibilityTraits = UIAccessibilityTraitButton;
    g.accessibilityLabel = title;
    g->_material = [[UIVisualEffectView alloc] initWithEffect:nil];
    g->_material.userInteractionEnabled = NO;
    g->_material.clipsToBounds = YES;
    [g addSubview:g->_material];
    g->_light = [CAGradientLayer layer];
    g->_light.locations = @[@0,@0.48,@1];
    g->_light.startPoint = CGPointMake(.32,0);
    g->_light.endPoint = CGPointMake(.68,1);
    [g.layer addSublayer:g->_light];
    g->_rim = [CAGradientLayer layer];
    g->_rim.startPoint = CGPointMake(.15,0);
    g->_rim.endPoint = CGPointMake(.85,1);
    g->_outline = [CAShapeLayer layer];
    g->_outline.strokeColor = White.CGColor;
    g->_outline.fillColor = nil;
    g->_rim.mask = g->_outline;
    [g.layer addSublayer:g->_rim];
    g.caption = [UILabel new];
    g.caption.text = title;
    g.caption.font = font(15,UIFontWeightSemibold);
    g.caption.textColor = White;
    g.caption.adjustsFontSizeToFitWidth = YES;
    g.caption.minimumScaleFactor = .65;
    [g addSubview:g.caption];
    g.glyph = [[UIImageView alloc] initWithImage:symbol ? [UIImage systemImageNamed:symbol] : nil];
    g.glyph.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightMedium];
    g.glyph.contentMode = UIViewContentModeCenter;
    g.glyph.tintColor = White;
    [g addSubview:g.glyph];
    g.layer.shadowColor = rgb(0x030C24,1).CGColor;
    g.layer.shadowOffset = CGSizeMake(0,4);
    g.layer.shadowRadius = 9;
    [g addAction:[UIAction actionWithHandler:^(__kindof UIAction *sender){
        if ([Prefs boolForKey:@"haptic"]) [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        action();
    }] forControlEvents:UIControlEventTouchUpInside];
    [g refresh];
    return g;
}
- (void)refresh {
    CGFloat s = [Prefs doubleForKey:@"shine"], d = [Prefs doubleForKey:@"density"];
    _elasticity = [Prefs doubleForKey:@"elastic"];
    BOOL solid = UIAccessibilityIsReduceTransparencyEnabled();
    BOOL clear = [Prefs boolForKey:@"clear"];
    unsigned base = self.destructive ? 0xA82B47 : self.accent ? 0x285677 : self.chosen ? 0x34556D : 0x0A1420;
    CGFloat opacity=[Prefs doubleForKey:@"opacity"];
    CGFloat amount=opacity*d*(self.accent||self.destructive||self.chosen ? 1 : .64);
    UIColor *tint = solid?rgb(base,1):(amount>.001?rgb(base,amount):nil);
    if(!solid&&opacity<.1)clear=YES;
    s*=opacity;
    self.caption.textColor=self.glyph.tintColor=self.chosen?rgb(0xA8EBFF,1):White;
    _material.alpha=1;
    UIVisualEffect *effect = nil;
    if (!solid) {
#if __has_include(<UIKit/UIGlassEffect.h>)
        if (@available(iOS 26.0,*)) {
            UIGlassEffect *glass = [UIGlassEffect effectWithStyle:clear ? UIGlassEffectStyleClear : UIGlassEffectStyleRegular];
            glass.interactive = YES;
            glass.tintColor = tint;
#else
        if (NSClassFromString(@"UIGlassEffect")) {
            UIVisualEffect *glass = [NSClassFromString(@"UIGlassEffect") effectWithStyle:clear ? 1 : 0];
            [glass setInteractive:YES];
            [glass setTintColor:tint];
#endif
            effect = glass;
        }
    }
    _material.backgroundColor = effect ? UIColor.clearColor : tint;
    _material.effect = effect ?: (solid ? nil : [UIBlurEffect effectWithStyle:clear ? UIBlurEffectStyleSystemUltraThinMaterialDark : UIBlurEffectStyleSystemThinMaterialDark]);
#if __has_include(<UIKit/UIGlassEffect.h>)
    if (@available(iOS 26.0,*)) _material.cornerConfiguration = UICornerConfiguration.capsuleConfiguration;
#endif
    if(!effect&&!solid&&opacity<.15)_material.effect=nil;
    _light.colors = @[(id)ink(.24*s).CGColor,(id)ink(.02*s).CGColor,(id)rgb(0x9EDFFF,.14*s).CGColor];
    _rim.colors = @[(id)ink(.77*s).CGColor,(id)ink(.2*s).CGColor,(id)ink(.07*s).CGColor,(id)ink(.45*s).CGColor];
    _outline.lineWidth = self.chosen ? 1.65 : .45+.65*s;
    self.layer.shadowOpacity = .23*s;
    self.accessibilityTraits = UIAccessibilityTraitButton | (self.chosen ? UIAccessibilityTraitSelected : 0);
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    _material.frame = _light.frame = _rim.frame = self.bounds;
    _material.layer.cornerRadius = _light.cornerRadius = h/2;
    _outline.frame = self.bounds;
    _outline.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds,.8,.8) cornerRadius:h/2].CGPath;
    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds cornerRadius:h/2].CGPath;
    CGFloat icon = self.glyph.image ? 24 : 0;
    CGFloat gap = icon && self.caption.text.length ? 7 : 0;
    CGFloat width = MIN(self.caption.intrinsicContentSize.width,MAX(0,w-icon-gap-12));
    CGFloat x = (w-icon-gap-width)/2;
    self.glyph.frame = CGRectMake(x,0,icon,h);
    self.caption.frame = CGRectMake(x+icon+gap,0,width,h);
}
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    if (UIAccessibilityIsReduceMotionEnabled()) return;
    CGFloat scale = highlighted ? 1-.075*_elasticity : 1;
    [UIView animateWithDuration:highlighted?.11:.38 delay:0 usingSpringWithDamping:.95-.36*_elasticity initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{
        self.transform = CGAffineTransformMakeScale(scale,scale);
    } completion:nil];
}
@end
