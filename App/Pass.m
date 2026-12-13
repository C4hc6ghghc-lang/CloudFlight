#import "Pass.h"
#import "Glass.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreImage/CoreImage.h>

static UILabel *type(UIView *parent,NSString *string,CGRect rect,CGFloat size,BOOL bold){
    UILabel *l=[[UILabel alloc] initWithFrame:rect];l.text=string;
    l.font=[UIFont monospacedSystemFontOfSize:size weight:bold?UIFontWeightBold:UIFontWeightMedium];
    l.textColor=rgb(0x0D1B29,1);l.adjustsFontSizeToFitWidth=YES;l.minimumScaleFactor=.48;
    [parent addSubview:l];return l;
}
static NSString *stamp(NSDate *d){
    if(![d isKindOfClass:NSDate.class])return @"—";
    NSDateFormatter *f=[NSDateFormatter new];f.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    f.dateFormat=@"yyyy.MM.dd  HH:mm:ss";return [f stringFromDate:d];
}
static NSString *flightID(NSDictionary *r){
    return r[@"number"]?:@"CF 01";
}
static UIView *paper(CGRect frame){
    UIView *p=[[UIView alloc] initWithFrame:frame];p.backgroundColor=rgb(0xE2ECF2,1);
    p.layer.cornerRadius=16;p.clipsToBounds=YES;return p;
}
static UIImage *barcode(NSDictionary *r){
    NSString *s=[NSString stringWithFormat:@"CLOUDFLIGHT-%@-%lld",flightID(r),(long long)[r[@"date"] timeIntervalSince1970]];
    CIFilter *filter=[CIFilter filterWithName:@"CICode128BarcodeGenerator"];
    [filter setValue:[s dataUsingEncoding:NSASCIIStringEncoding] forKey:@"inputMessage"];
    [filter setValue:@0 forKey:@"inputQuietSpace"];
    CIImage *code=filter.outputImage;
    if(!code)return nil;
    CGImageRef img=[[CIContext contextWithOptions:nil] createCGImage:code fromRect:code.extent];
    if(!img)return nil;
    UIImage *image=[UIImage imageWithCGImage:img];CGImageRelease(img);return image;
}
static void line(UIView *parent,CGFloat y){
    CAShapeLayer *dash=[CAShapeLayer layer];dash.lineWidth=1;
    dash.strokeColor=rgb(0x354459,.55).CGColor;dash.lineDashPattern=@[@4,@4];
    UIBezierPath *p=[UIBezierPath bezierPath];[p moveToPoint:CGPointMake(7,y)];
    [p addLineToPoint:CGPointMake(parent.bounds.size.width-7,y)];dash.path=p.CGPath;[parent.layer addSublayer:dash];
}
@implementation BoardingPass {
    UIView *_stub;
    void (^_action)(void);
}
- (instancetype)initWithRecord:(NSDictionary *)r width:(CGFloat)w tear:(void (^)(void))action{
    BOOL archived=[r[@"torn"] boolValue];
    if(!(self=[super initWithFrame:CGRectMake(0,0,w,archived?342:438)]))return nil;
    _action=[action copy];
    UIView *p=paper(CGRectMake(0,0,w,342));[self addSubview:p];
    UILabel *header=type(p,@"   ✈  云航     CLOUD FLIGHT",CGRectMake(0,0,w,52),15,YES);
    header.backgroundColor=rgb(0x16364E,1);header.textColor=White;
    type(p,archived?@"已收藏":@"登机牌",CGRectMake(w-70,0,62,52),13,YES).textColor=White;
    type(p,[NSString stringWithFormat:@"%@   /   %@",flightID(r),r[@"task"]],CGRectMake(18,61,w-36,24),14,YES);
    type(p,r[@"a"]?:@"—",CGRectMake(18,88,w*.39,46),36,YES);
    type(p,@"→",CGRectMake(w*.5-12,88,25,46),22,YES);
    type(p,r[@"b"]?:@"—",CGRectMake(w*.61-18,88,w*.39,46),36,YES).textAlignment=NSTextAlignmentRight;
    type(p,r[@"route"],CGRectMake(18,135,w-36,24),15,YES);
    line(p,171);
    type(p,@"起飞",CGRectMake(18,181,43,19),12,YES);
    type(p,stamp(r[@"start"]),CGRectMake(70,181,w-88,19),14,NO);
    type(p,@"抵达",CGRectMake(18,209,43,19),12,YES);
    type(p,stamp(r[@"date"]),CGRectMake(70,209,w-88,19),14,NO);
    NSInteger elapsed=[r[@"elapsed"] integerValue];
    NSString *summary=r[@"elapsed"]?[NSString stringWithFormat:@"专注 %02ld:%02ld   ·   航程 %.0f km",(long)(elapsed/60),(long)(elapsed%60),[r[@"km"] doubleValue]]:[NSString stringWithFormat:@"专注 %@ 分钟",r[@"minutes"]];
    type(p,summary,CGRectMake(18,239,w-36,22),14,YES);
    UIImageView *code=[[UIImageView alloc] initWithImage:barcode(r)];
    code.layer.magnificationFilter=kCAFilterNearest;
    code.frame=CGRectMake(18,271,w-36,38);[p addSubview:code];
    type(p,@"专注纪念票   /   NOT VALID FOR TRAVEL",CGRectMake(18,311,w-36,22),10,NO);
    if(!archived){
        line(p,340);
        _stub=paper(CGRectMake(0,341,w,92));[self addSubview:_stub];
        type(_stub,@"↓   沿虚线下拉撕票",CGRectMake(18,12,w-36,32),17,YES);
        type(_stub,@"收藏到「飞行纪念」",CGRectMake(18,47,w-36,23),13,NO);
        [_stub addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(tear:)]];
        _stub.isAccessibilityElement=YES;_stub.accessibilityLabel=@"下拉撕票并收藏";
        _stub.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc] initWithName:@"撕票" actionHandler:^BOOL(UIAccessibilityCustomAction *a){action();return YES;}]];
    }
    return self;
}
- (void)tear:(UIPanGestureRecognizer *)pan{
    CGFloat d=MAX(0,[pan translationInView:self].y);
    if(pan.state==UIGestureRecognizerStateChanged){
        _stub.transform=CGAffineTransformRotate(CGAffineTransformMakeTranslation(0,d*.78),MIN(.19,d*.0015));
    }else if(pan.state==UIGestureRecognizerStateEnded&&d>45){
        _stub.userInteractionEnabled=NO;
        if([Prefs boolForKey:@"haptic"])[[UIImpactFeedbackGenerator new] impactOccurred];
        [UIView animateWithDuration:.28 animations:^{
            self->_stub.transform=CGAffineTransformRotate(CGAffineTransformMakeTranslation(16,180),.29);
            self->_stub.alpha=0;
        } completion:^(BOOL finished){self->_action();}];
    }else if(pan.state!=UIGestureRecognizerStateBegan){
        [UIView animateWithDuration:.25 animations:^{ self->_stub.transform=CGAffineTransformIdentity; }];
    }
}
@end
@implementation BoardingStub {
    void (^_action)(void);
}
- (instancetype)initWithRecord:(NSDictionary *)r width:(CGFloat)w pull:(void (^)(void))action{
    if(!(self=[super initWithFrame:CGRectMake(0,0,w,104)]))return nil;
    _action=[action copy];
    UIView *p=paper(self.bounds);p.userInteractionEnabled=NO;[self addSubview:p];
    type(p,[NSString stringWithFormat:@"%@   /   %@",flightID(r),[r[@"torn"] boolValue]?@"飞行纪念":@"待撕票"],CGRectMake(17,8,w-32,22),12,YES);
    type(p,r[@"route"],CGRectMake(17,31,w-72,33),20,YES);
    type(p,stamp(r[@"date"]),CGRectMake(17,67,w-44,24),13,NO);
    type(p,@"↗",CGRectMake(w-44,26,33,45),25,YES);
    self.isAccessibilityElement=YES;self.accessibilityLabel=r[@"route"];self.accessibilityTraits=UIAccessibilityTraitButton;
    [self addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pull:)]];
    [self addTarget:self action:@selector(show) forControlEvents:UIControlEventTouchUpInside];return self;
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
    BOOL _landing,_hd;
}
+ (void)playIn:(UIView *)parent landing:(BOOL)landing completion:(void (^)(void))action {
    if(![Prefs boolForKey:@"cinema"] || UIAccessibilityIsReduceMotionEnabled()){action();return;}
    Cinematic *clip=[[self alloc] initWithFrame:parent.bounds];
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
