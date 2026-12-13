#import "Pass.h"
#import "Glass.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreImage/CoreImage.h>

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
    return r[@"number"]?:@"CF 01";
}
static UIView *paper(CGRect frame){
    UIView *p=[[UIView alloc] initWithFrame:frame];p.backgroundColor=rgb(0xF4F3EE,1);
    p.layer.cornerRadius=11;p.clipsToBounds=YES;return p;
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
    if(!(self=[super initWithFrame:CGRectMake(0,0,w,archived?344:440)]))return nil;
    _action=[action copy];
    UIView *p=paper(CGRectMake(0,0,w,344));[self addSubview:p];
    NSString *flight=flightID(r),*origin=r[@"a"]?:@"—",*dest=r[@"b"]?:@"—";
    NSString *departure=stamp(r[@"start"]),*arrival=stamp(r[@"date"]);
    NSString *day=arrival.length>=10?[arrival substringToIndex:10]:@"—";
    NSString *depart=departure.length>=20?[departure substringFromIndex:12]:@"—";
    NSString *arrive=arrival.length>=20?[arrival substringFromIndex:12]:@"—";
    NSInteger seq=[[[flight componentsSeparatedByString:@" "] lastObject] integerValue];
    NSString *seat=[NSString stringWithFormat:@"%02ld%@",(long)(11+(seq*7)%24),seq%2?@"A":@"F"];
    NSString *gate=[NSString stringWithFormat:@"C%02ld",(long)(1+(seq*11)%42)];
    UILabel *brand=type(p,@"    ✈  CLOUDFLIGHT",CGRectMake(0,0,w,44),16,YES);
    brand.backgroundColor=rgb(0x14171B,1);brand.textColor=White;
    type(p,@"BOARDING PASS",CGRectMake(w-123,0,106,44),11,YES).textColor=White;
    CGFloat x=19,right=w*.56;
    type(p,@"FROM  /  出发",CGRectMake(x,57,w*.4,16),10,NO);
    type(p,@"TO  /  到达",CGRectMake(right,57,w-right-x,16),10,NO).textAlignment=NSTextAlignmentRight;
    type(p,origin,CGRectMake(x,72,w*.39,52),44,YES);
    type(p,@"✈",CGRectMake(w*.5-14,72,28,52),22,NO);
    type(p,dest,CGRectMake(w*.61-x,72,w*.39,52),44,YES).textAlignment=NSTextAlignmentRight;
    NSArray *cities=[r[@"route"] componentsSeparatedByString:@" → "];
    type(p,cities.firstObject,CGRectMake(x,122,w*.41,22),14,YES);
    type(p,cities.lastObject,CGRectMake(w*.59-x,122,w*.41,22),14,YES).textAlignment=NSTextAlignmentRight;
    UIView *rule=[[UIView alloc] initWithFrame:CGRectMake(x,154,w-2*x,.7)];
    rule.backgroundColor=rgb(0x080A0F,.27);[p addSubview:rule];
    CGFloat stride=(w-2*x)/3;
    NSArray *keys=@[@"FLIGHT",@"GATE",@"SEAT",@"DEPARTURE",@"ARRIVAL",@"DISTANCE"];
    NSArray *values=@[flight,gate,seat,depart,arrive,r[@"km"]?[NSString stringWithFormat:@"%.0f KM",[r[@"km"] doubleValue]]:@"—"];
    for(int j=0;j<6;j++){
        CGFloat cx=x+stride*(j%3), cy=162+47*(j/3);
        type(p,keys[j],CGRectMake(cx,cy,stride-5,15),10,NO);
        type(p,values[j],CGRectMake(cx,cy+15,stride-5,23),j<3?19:15,YES);
    }
    UIImageView *code=[[UIImageView alloc] initWithImage:barcode(r)];
    code.layer.magnificationFilter=kCAFilterNearest;
    code.frame=CGRectMake(x,263,w-2*x,45);[p addSubview:code];
    type(p,day,CGRectMake(x,310,114,23),11,NO);
    type(p,[NSString stringWithFormat:@"SEQ  %04ld",(long)seq],CGRectMake(w-132,310,113,23),11,NO).textAlignment=NSTextAlignmentRight;
    if(!archived){
        line(p,342);
        _stub=paper(CGRectMake(0,343,w,94));[self addSubview:_stub];
        type(_stub,@"CLOUDFLIGHT",CGRectMake(x,12,w*.5,18),11,YES);
        type(_stub,[NSString stringWithFormat:@"%@  →  %@",origin,dest],CGRectMake(x,32,w*.61,32),22,YES);
        type(_stub,[NSString stringWithFormat:@"%@    %@",flight,day],CGRectMake(x,65,w*.65,17),11,NO);
        type(_stub,@"SEAT",CGRectMake(w-94,14,73,18),11,NO).textAlignment=NSTextAlignmentRight;
        type(_stub,seat,CGRectMake(w-95,32,74,38),29,YES).textAlignment=NSTextAlignmentRight;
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
    type(p,[NSString stringWithFormat:@"%@   /   %@",flightID(r),[r[@"torn"] boolValue]?@"ARCHIVED":@"CLOUDFLIGHT"],CGRectMake(17,8,w-32,22),12,YES);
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
