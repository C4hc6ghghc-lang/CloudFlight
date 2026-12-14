#import "Pass.h"
#import "Navigation.h"
#import "Glass.h"
#import "Window.h"
#import <AVFoundation/AVFoundation.h>
#import "Schedule.h"

static UILabel *type(UIView *parent,NSString *string,CGRect rect,CGFloat size,BOOL bold){
    UILabel *l=[[UILabel alloc] initWithFrame:rect];l.text=string;
    l.font=[UIFont monospacedSystemFontOfSize:size weight:bold?UIFontWeightBold:UIFontWeightMedium];
    l.textColor=rgb(0x111417,1);l.adjustsFontSizeToFitWidth=YES;l.minimumScaleFactor=.48;
    [parent addSubview:l];return l;
}
static NSString *stamp(NSDate *d){
    if(![d isKindOfClass:NSDate.class])return @"—";
    NSDateFormatter *f=[NSDateFormatter new];f.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    f.dateFormat=@"yyyy.MM.dd  HH:mm:ss";return [f stringFromDate:d];
}
static NSString *flightID(NSDictionary *r){
    return [r[@"number"] length]?r[@"number"]:@"专注航程";
}
static UIView *paper(CGRect frame){
    UIView *p=[[UIView alloc] initWithFrame:frame];p.backgroundColor=rgb(0xF4F3EE,1);
    p.layer.cornerRadius=11;p.clipsToBounds=YES;return p;
}
static NSString *localString(NSDate *d,NSString *code,NSString *format){
    if(![d isKindOfClass:NSDate.class])return @"—";
    NSDateFormatter *f=[NSDateFormatter new];f.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    f.timeZone=airportZone(code);f.dateFormat=format;return [[f stringFromDate:d] uppercaseString];
}
@interface TicketStock : UIView
@property(nonatomic) BOOL stub;
@end
@implementation TicketStock
- (void)drawRect:(CGRect)r {
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
    CGContextRef c=UIGraphicsGetCurrentContext();
    [rgb(0xFBFAF5,1) setFill];UIRectFill(r);
    if(!_stub){
        [rgb(0x102738,1) setFill];UIRectFill(CGRectMake(0,0,w,51));
        [rgb(0x1C455D,.052) setStroke];
        for(int n=0;n<33;n++){
            UIBezierPath *curve=[UIBezierPath bezierPath];
            [curve moveToPoint:CGPointMake(-10,125+n*1.55)];
            [curve addCurveToPoint:CGPointMake(w+5,121+n*1.6) controlPoint1:CGPointMake(w*.34,68+n*3.1) controlPoint2:CGPointMake(w*.6,211-n*2.5)];
            curve.lineWidth=.55;[curve stroke];
        }
        for(int j=0;j<3;j++){
            [rgb(0xE1C99E,1-j*.23) setFill];
            UIBezierPath *mark=[UIBezierPath bezierPath];
            CGFloat dy=j*6;
            [mark moveToPoint:CGPointMake(13,18+dy)];
            [mark addLineToPoint:CGPointMake(23,18+dy)];
            [mark addLineToPoint:CGPointMake(42-j*5,10+dy)];
            [mark addLineToPoint:CGPointMake(24,22+dy)];[mark closePath];[mark fill];
        }
        [rgb(0x132A3E,.21) setFill];
        for(NSNumber *y in @[@110,@219,@298])UIRectFill(CGRectMake(16,y.doubleValue,w-32,.56));
    }
    uint32_t s=319;
    [rgb(0x533916,.055) setFill];
    for(int i=0;i<w*h*.16;i++){
        s=1664525*s+1013904223;CGFloat x=(s>>12)%((int)w*2)*.5;
        s=1664525*s+1013904223;CGFloat y=(s>>12)%((int)h*2)*.5;
        CGContextFillRect(c,CGRectMake(x,y,.5,.5));
    }
    CGFloat dash[]={3,3};
    CGContextSetLineDash(c,0,dash,2);CGContextSetLineWidth(c,1);
    CGContextSetStrokeColorWithColor(c,rgb(0x101F2F,.46).CGColor);
    CGFloat y=_stub?0:h-.6;
    CGContextMoveToPoint(c,9,y);CGContextAddLineToPoint(c,w-9,y);CGContextStrokePath(c);
    CGContextSetBlendMode(c,kCGBlendModeClear);
    for(NSNumber *edge in @[@0,@(w)])CGContextFillEllipseInRect(c,CGRectMake(edge.doubleValue-9,y-9,18,18));
}
@end
static TicketStock *stock(CGRect f,BOOL stub){
    TicketStock *v=[[TicketStock alloc] initWithFrame:f];v.opaque=NO;v.stub=stub;v.layer.cornerRadius=12;
    v.layer.maskedCorners=stub?kCALayerMinXMaxYCorner|kCALayerMaxXMaxYCorner:kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner;
    v.clipsToBounds=YES;return v;
}
static UILabel *tagline(UIView *p,NSString *s,CGRect frame){
    UILabel *label=type(p,s,frame,10,NO);label.textColor=rgb(0x455D68,1);return label;
}
@interface BoardingPass () <UIGestureRecognizerDelegate>
@end
@implementation BoardingPass {
    TicketStock *_stub;
    CAGradientLayer *_crease;
    void (^_action)(void);
    NSInteger _steps;
}
- (instancetype)initWithRecord:(NSDictionary *)r width:(CGFloat)w tear:(void (^)(void))action{
    BOOL archived=[r[@"torn"] boolValue];
    if(!(self=[super initWithFrame:CGRectMake(0,0,w,archived?379:477)]))return nil;
    self.layer.shadowColor=UIColor.blackColor.CGColor;self.layer.shadowRadius=12;
    self.layer.shadowOpacity=.16;self.layer.shadowOffset=CGSizeMake(0,7);
    _action=[action copy];
    UIView *p=stock(CGRectMake(0,0,w,379),NO);[self addSubview:p];
    NSString *flight=flightID(r),*a=r[@"a"]?:@"—",*b=r[@"b"]?:@"—";
    BOOL timed=[r[@"scheduled"] boolValue];
    NSString *line=r[@"airline"]?:@"CLOUD FLIGHT";
    NSString *day=localString(r[@"start"]?:r[@"date"],a,@"dd MMM yy");
    NSArray *cities=[r[@"route"] componentsSeparatedByString:@" → "];
    CGFloat x=16;
    type(p,line,CGRectMake(48,4,w*.57-41,26),17,YES).textColor=White;
    type(p,timed?@"SCHEDULE  /  计划时刻":@"FOCUS  /  自选航线",CGRectMake(49,28,w*.58-44,16),10,YES).textColor=rgb(0xD6C7AA,1);
    UILabel *right=type(p,timed?@"BOARDING PASS":@"FLIGHT LOG",CGRectMake(w*.625,5,w*.375-x,22),12,YES);
    right.textColor=White;right.textAlignment=NSTextAlignmentRight;
    right=type(p,timed?@"登 机 牌":@"飞 行 记 录",CGRectMake(w*.625,25,w*.375-x,19),11,YES);
    right.textColor=White;right.textAlignment=NSTextAlignmentRight;
    tagline(p,timed?@"航班  FLIGHT":@"航线  ROUTE",CGRectMake(x,59,w*.53,14));
    type(p,timed?flight:[NSString stringWithFormat:@"%@ / %@",a,b],CGRectMake(x,75,w*.54,28),21,YES);
    tagline(p,@"出发日期  DATE",CGRectMake(w*.56,59,w*.44-x,14)).textAlignment=NSTextAlignmentRight;
    type(p,day,CGRectMake(w*.56,75,w*.44-x,28),16,YES).textAlignment=NSTextAlignmentRight;
    for(int k=0;k<2;k++){
        CGFloat xx=k?w*.59:x;
        NSTextAlignment align=k?NSTextAlignmentRight:NSTextAlignmentLeft;
        tagline(p,k?@"抵达  TO":@"出发  FROM",CGRectMake(xx,119,w*.41-x,15)).textAlignment=align;
        type(p,k?b:a,CGRectMake(xx,135,w*.41-x,52),42,YES).textAlignment=align;
        type(p,k?cities.lastObject:cities.firstObject,CGRectMake(xx,186,w*.41-x,21),14,YES).textAlignment=align;
        NSString *time=localString(k?r[@"date"]:r[@"start"],k?b:a,@"HH:mm");
        NSString *date=localString(k?r[@"date"]:r[@"start"],k?b:a,@"dd MMM");
        type(p,time,CGRectMake(xx,228,w*.41-x,32),25,YES).textAlignment=align;
        tagline(p,date,CGRectMake(xx,265,w*.41-x,18)).textAlignment=align;
    }
    UIImageView *glyph=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"airplane"]];
    glyph.frame=CGRectMake(w/2-13,147,26,23);glyph.tintColor=rgb(0x132D3C,1);[p addSubview:glyph];
    type(p,[NSString stringWithFormat:@"%.0f KM",[r[@"km"] doubleValue]],CGRectMake(w*.393,182,w*.214,24),10,YES).textAlignment=NSTextAlignmentCenter;
    NSString *duration=[NSString stringWithFormat:@"%02ldh %02ldm",(long)[r[@"minutes"] integerValue]/60,(long)[r[@"minutes"] integerValue]%60];
    tagline(p,timed?@"计划时长":@"预计时长",CGRectMake(w*.37,231,w*.26,18)).textAlignment=NSTextAlignmentCenter;
    type(p,duration,CGRectMake(w*.36,253,w*.28,22),13,YES).textAlignment=NSTextAlignmentCenter;
    BOOL named=[r[@"passenger"] length]&&![r[@"passenger"] isEqual:@"GUEST / TRAVELER"];
    tagline(p,named?@"旅客姓名  PASSENGER":@"航程  JOURNEY",CGRectMake(x,306,w*.58,14));
    type(p,named?[r[@"passenger"] uppercaseString]:(timed?@"计划航班":@"自主专注"),CGRectMake(x,324,w*.55,20),14,YES);
    tagline(p,@"时间  TIME",CGRectMake(w*.64,306,w*.36-x,14)).textAlignment=NSTextAlignmentRight;
    type(p,@"LOCAL",CGRectMake(w*.64,324,w*.36-x,20),13,YES).textAlignment=NSTextAlignmentRight;
    tagline(p,@"专注纪念  /  不可乘机     NOT VALID FOR TRAVEL",CGRectMake(x,350,w-2*x,18)).textAlignment=NSTextAlignmentCenter;
    if(!archived){
        _stub=stock(CGRectMake(0,379,w,98),YES);[self addSubview:_stub];
        type(_stub,[NSString stringWithFormat:@"%@   /   %@",flight,day],CGRectMake(x,9,w*.64,21),12,YES);
        type(_stub,[NSString stringWithFormat:@"%@  →  %@",a,b],CGRectMake(x,32,w*.62,28),19,YES);
        type(_stub,line,CGRectMake(x,63,w*.6,20),12,NO);
        tagline(_stub,@"DEP",CGRectMake(w-94,12,73,18)).textAlignment=NSTextAlignmentRight;
        type(_stub,localString(r[@"start"],a,@"HH:mm"),CGRectMake(w-105,31,86,35),24,YES).textAlignment=NSTextAlignmentRight;
        tagline(_stub,@"专注纪念",CGRectMake(w-94,64,73,18)).textAlignment=NSTextAlignmentRight;
        _crease=[CAGradientLayer layer];_crease.frame=_stub.bounds;
        _crease.colors=@[(id)rgb(0x000000,.34).CGColor,(id)rgb(0xFFFFFF,.28).CGColor,(id)UIColor.clearColor.CGColor];
        _crease.locations=@[@0,@.16,@.5];_crease.opacity=0;[_stub.layer addSublayer:_crease];
        if(action){
            UIPanGestureRecognizer *drag=[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(tear:)];
            drag.delegate=self;[_stub addGestureRecognizer:drag];
            _stub.isAccessibilityElement=YES;_stub.accessibilityLabel=@"下拉撕票并收藏";
            _stub.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc] initWithName:@"撕票" actionHandler:^BOOL(UIAccessibilityCustomAction *a){action();return YES;}]];
        }
    }
    return self;
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    if(![gesture isKindOfClass:UIPanGestureRecognizer.class])return YES;
    CGPoint v=[(UIPanGestureRecognizer *)gesture velocityInView:self];
    return v.y>fabs(v.x)*.4;
}
- (void)tear:(UIPanGestureRecognizer *)pan{
    CGFloat d=MAX(0,[pan translationInView:self].y);
    CGFloat f=MIN(1,d/78);
    if(pan.state==UIGestureRecognizerStateChanged){
        CGFloat dir=[pan locationInView:self].x>self.bounds.size.width*.5?1:-1;
        [CATransaction begin];[CATransaction setDisableActions:YES];
        CATransform3D t=CATransform3DIdentity;t.m34=-1./650;
        t=CATransform3DTranslate(t,0,d*.72,0);
        t=CATransform3DRotate(t,dir*.21*f,0,0,1);
        _stub.layer.transform=CATransform3DRotate(t,-.48*f,1,0,0);
        _crease.opacity=f;[CATransaction commit];
        if((NSInteger)(f*5)>_steps && [Prefs boolForKey:@"haptic"]){
            _steps=f*5;[[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleRigid] impactOccurredWithIntensity:.5];
        }
    }else if(pan.state==UIGestureRecognizerStateEnded&&d>49){
        _stub.userInteractionEnabled=NO;
        if([Prefs boolForKey:@"haptic"])[[UIImpactFeedbackGenerator new] impactOccurred];
        [UIView animateWithDuration:.31 animations:^{
            self->_stub.layer.transform=CATransform3DTranslate(self->_stub.layer.transform,25,230,5);
            self->_stub.alpha=0;
        } completion:^(BOOL finished){if(self->_action)self->_action();}];
    }else if(pan.state!=UIGestureRecognizerStateBegan){
        _steps=0;_crease.opacity=0;
        [UIView animateWithDuration:.4 delay:0 usingSpringWithDamping:.68 initialSpringVelocity:0 options:0 animations:^{self->_stub.layer.transform=CATransform3DIdentity;} completion:nil];
    }
}
@end
@interface BoardingStub () <UIGestureRecognizerDelegate>
@end
@implementation BoardingStub {
    void (^_action)(void);
}
- (instancetype)initWithRecord:(NSDictionary *)r width:(CGFloat)w pull:(void (^)(void))action{
    if(!(self=[super initWithFrame:CGRectMake(0,0,w,104)]))return nil;
    _action=[action copy];
    UIView *p=paper(self.bounds);p.userInteractionEnabled=NO;[self addSubview:p];
    CGFloat edge=w*.73;
    UIView *stripe=[[UIView alloc] initWithFrame:CGRectMake(0,0,6,104)];
    stripe.backgroundColor=rgb(0x112B40,1);[p addSubview:stripe];
    NSString *day=localString(r[@"start"]?:r[@"date"],r[@"a"],@"dd MMM yy");
    NSString *sub=[NSString stringWithFormat:@"%@   /   %@",flightID(r),day];
    type(p,sub,CGRectMake(17,9,edge-28,18),12,YES).textColor=rgb(0x445867,1);
    NSString *route=r[@"a"]&&r[@"b"]?[NSString stringWithFormat:@"%@ → %@",r[@"a"],r[@"b"]]:r[@"route"];
    type(p,route,CGRectMake(16,31,edge-25,35),26,YES);
    type(p,r[@"route"]?:stamp(r[@"date"]),CGRectMake(17,71,edge-29,20),13,NO);
    for(int k=0;k<16;k++){
        UIView *perforation=[[UIView alloc] initWithFrame:CGRectMake(edge,5+k*6,1,3)];
        perforation.backgroundColor=rgb(0x738591,.5);[p addSubview:perforation];
    }
    CGFloat width=w-edge-8;
    tagline(p,@"DEP",CGRectMake(edge+4,14,width,15)).textAlignment=NSTextAlignmentCenter;
    type(p,localString(r[@"start"],r[@"a"],@"HH:mm"),CGRectMake(edge+4,32,width,32),18,YES).textAlignment=NSTextAlignmentCenter;
    tagline(p,[r[@"torn"] boolValue]?@"已收藏":@"查看  ›",CGRectMake(edge+4,71,width,20)).textAlignment=NSTextAlignmentCenter;
    self.isAccessibilityElement=YES;
    self.accessibilityLabel=[NSString stringWithFormat:@"%@  %@  %@",r[@"route"],sub,r[@"airline"]?:@""];
    self.accessibilityTraits=UIAccessibilityTraitButton;
    UIPanGestureRecognizer *drag=[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pull:)];
    drag.delegate=self;[self addGestureRecognizer:drag];
    [self addTarget:self action:@selector(show) forControlEvents:UIControlEventTouchUpInside];return self;
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    if(![gesture isKindOfClass:UIPanGestureRecognizer.class])return YES;
    CGPoint v=[(UIPanGestureRecognizer *)gesture velocityInView:self];
    return v.x>fabs(v.y);
}
- (void)show{_action();}
- (void)pull:(UIPanGestureRecognizer *)g{
    CGFloat d=MIN(90,MAX(0,[g translationInView:self.superview].x));
    if(g.state==UIGestureRecognizerStateChanged)self.transform=CGAffineTransformMakeTranslation(d,0);
    else if(g.state==UIGestureRecognizerStateEnded&&d>44)[self show];
    else self.transform=CGAffineTransformIdentity;
}
@end

@implementation Cinematic {
    AVPlayer *_player;
    AVPlayerLayer *_screen;
    void (^_end)(void);
    BOOL _landing,_hd,_day;
}
+ (void)playIn:(UIView *)parent landing:(BOOL)landing completion:(void (^)(void))action {
    if(![Prefs boolForKey:@"legacyClips"] || UIAccessibilityIsReduceMotionEnabled()){action();return;}
    Cinematic *clip=[[self alloc] initWithFrame:parent.bounds];
    NSInteger index=[Prefs integerForKey:landing?@"to":@"from"];
    clip->_day=flightSun(position(index),NULL)>-.03;
    clip.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    clip->_landing=landing;clip->_end=[action copy];clip.backgroundColor=UIColor.blackColor;
    [parent addSubview:clip];
    clip->_screen=[AVPlayerLayer layer];clip->_screen.frame=clip.bounds;
    clip->_screen.videoGravity=AVLayerVideoGravityResizeAspect;
    [clip.layer addSublayer:clip->_screen];
    __weak Cinematic *w=clip;
    Glass *skip=[Glass title:@"跳过" symbol:@"forward.end.fill" action:^{[w finish];}];
    skip.frame=CGRectMake(clip.bounds.size.width-121,clip.bounds.size.height-parent.safeAreaInsets.bottom-65,96,46);
    [clip addSubview:skip];
    [clip playHD:[Prefs boolForKey:@"hd"]];
}
- (void)playHD:(BOOL)hd{
    _hd=hd;
    [NSNotificationCenter.defaultCenter removeObserver:self];[_player pause];
    NSString *name=[(_landing?@"Landing":@"Takeoff") stringByAppendingString:hd?@"-HD":@""];
    if(_day)name=[@"Day" stringByAppendingString:name];
    NSURL *url=[NSBundle.mainBundle URLForResource:name withExtension:@"mp4"];
    if(!url){[self finish];return;}
    _player=[AVPlayer playerWithURL:url];_screen.player=_player;
    _player.muted=YES;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(ended:) name:AVPlayerItemDidPlayToEndTimeNotification object:_player.currentItem];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(failed:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:_player.currentItem];
    [_player play];
    __weak Cinematic *w=self;
    __weak AVPlayer *player=_player;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,1500*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        Cinematic *me=w;
        if(me&&me->_player==player&&(!me->_screen.readyForDisplay||player.status==AVPlayerStatusFailed))[me failed:nil];
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,7*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        Cinematic *me=w;if(me&&me->_player==player)[me finish];
    });
}
- (void)ended:(NSNotification *)n{[self finish];}
- (void)failed:(NSNotification *)n{if(_hd)[self finish];else [self playHD:YES];}
- (void)finish{
    if(!_end)return;
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [_player pause];_player=nil;
    void (^action)(void)=_end;_end=nil;[self removeFromSuperview];action();
}
@end
