#import "Glass.h"
#import "Jet.h"
#import "Clock.h"
#import "Cabin.h"
#import "Track.h"
#import <UserNotifications/UserNotifications.h>

static NSTimeInterval now(void) { return NSDate.date.timeIntervalSince1970; }
static NSString *format(NSInteger seconds) {
    return [NSString stringWithFormat:@"%02ld:%02ld",(long)(seconds/60),(long)(seconds%60)];
}
static UILabel *label(UIView *parent,NSString *text,CGFloat size,CGFloat weight) {
    UILabel *l=[UILabel new];
    l.text=text;
    l.font=font(size,weight);
    l.textColor=White;
    l.textAlignment=NSTextAlignmentCenter;
    l.adjustsFontSizeToFitWidth=YES;
    l.minimumScaleFactor=.67;
    [parent addSubview:l];
    return l;
}
static NSArray *airports(void) {
    return @[@"PVG 上海",@"HND 东京",@"PEK 北京",@"HKG 香港",@"SIN 新加坡",@"ICN 首尔",@"CTU 成都",@"DLC 大连",@"SZX 深圳",@"TPE 台北",@"BKK 曼谷",@"CDG 巴黎",@"LHR 伦敦",@"JFK 纽约",@"SYD 悉尼",@"KIX 大阪",@"CAN 广州",@"HGH 杭州",@"LXA 拉萨",@"DXB 迪拜"];
}
static NSString *airport(NSInteger i,BOOL city) {
    return [airports()[i] componentsSeparatedByString:@" "][city?1:0];
}
static NSString *routeName(NSInteger i,NSInteger j) {
    return [NSString stringWithFormat:@"%@ → %@",airport(i,YES),airport(j,YES)];
}
static void refreshAll(UIView *v) {
    if ([v isKindOfClass:Glass.class]) [(Glass *)v refresh];
    for (UIView *child in v.subviews) refreshAll(child);
}
static void notifications(Clock clock) {
    UNUserNotificationCenter *center=UNUserNotificationCenter.currentNotificationCenter;
    [center removePendingNotificationRequestsWithIdentifiers:@[@"landing"]];
    if (clock.phase!=Flying || ![Prefs boolForKey:@"notify"]) return;
    UNMutableNotificationContent *c=[UNMutableNotificationContent new];
    c.title=@"航班已抵达";
    c.body=[NSString stringWithFormat:@"%@ · 专注 %d 分钟，休息一下吧。",[Prefs stringForKey:@"task"],clock.duration/60];
    c.sound=UNNotificationSound.defaultSound;
    UNTimeIntervalNotificationTrigger *t=[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:MAX(1,secondsLeft(clock,now())) repeats:NO];
    [center addNotificationRequest:[UNNotificationRequest requestWithIdentifier:@"landing" content:c trigger:t] withCompletionHandler:nil];
}

typedef NS_ENUM(NSInteger, Page) {None, Settings, Sounds, Minutes, Route, Tasks, Logbook, Abort, Receipt};
@interface Cockpit : UIViewController <UITextFieldDelegate>
- (void)activate;
- (void)sleep;
@end

@implementation Cockpit {
    Clock _clock;
    Cabin *_audio;
    NSTimer *_pulse;
    UIImageView *_sky;
    CAGradientLayer *_dusk;
    Jet *_jet;
    UILabel *_brand,*_status,*_time,*_sub,*_left,*_right,*_from,*_to,*_note,*_eta;
    Glass *_music,*_settings,*_stats,*_route,*_start,*_stop,*_task;
    NSArray<Glass *> *_presets;
    Track *_track;
    Page _page;
    UIView *_overlay;
    UIScrollView *_sheet;
    CGFloat _y,_width;
    NSInteger _origin,_dest,_draft;
    BOOL _choosingDest,_preview,_active;
    UITextField *_field;
    NSMutableArray *_history;
    UIStackView *_actions;
}
- (UIStatusBarStyle)preferredStatusBarStyle {return UIStatusBarStyleLightContent;}
- (void)viewDidLoad {
    [super viewDidLoad];
    [Prefs registerDefaults:@{@"shine":@1,@"density":@.66,@"elastic":@1,@"haptic":@YES,@"animate":@YES,@"volume":@.34,@"minutes":@25,@"from":@0,@"to":@1,@"task":@"自由专注"}];
    self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    _clock=(Clock){Boarding,(int)[Prefs integerForKey:@"minutes"]*60,0,0};
    NSDictionary *state=[Prefs dictionaryForKey:@"state"];
    _history=[state[@"history"] mutableCopy] ?: [NSMutableArray array];
    if (state && [state[@"phase"] integerValue]!=Boarding) {
        _clock=(Clock){[state[@"phase"] intValue],[state[@"duration"] intValue],[state[@"end"] doubleValue],[state[@"held"] doubleValue]};
    }
    _audio=[Cabin new];
    self.view.backgroundColor=rgb(0x071636,1);
    _sky=[[UIImageView alloc] initWithImage:[UIImage imageNamed:@"Sky.png"]];
    _sky.contentMode=UIViewContentModeScaleAspectFill;
    [self.view addSubview:_sky];
    _dusk=[CAGradientLayer layer];
    _dusk.colors=@[(id)rgb(0x01112F,.08).CGColor,(id)rgb(0x082654,.02).CGColor,(id)rgb(0x000E2C,.68).CGColor,(id)rgb(0x031431,.64).CGColor];
    _dusk.locations=@[@0,@.49,@.70,@1];
    [self.view.layer addSublayer:_dusk];
    _jet=[[Jet alloc] initWithFrame:self.view.bounds];
    [self.view addSubview:_jet];
    _brand=label(self.view,@"云航",22,UIFontWeightBold);
    _brand.textAlignment=NSTextAlignmentLeft;
    _sub=label(self.view,@"C L O U D   F L I G H T",9,UIFontWeightBold);
    _sub.textColor=ink(.76);
    _sub.textAlignment=NSTextAlignmentLeft;
    __weak Cockpit *w=self;
    _music=[Glass title:@"" symbol:@"waveform" action:^{[w open:Sounds];}];
    _music.accessibilityLabel=@"环境音";
    _stats=[Glass title:@"" symbol:@"chart.bar.fill" action:^{[w open:Logbook];}];
    _stats.accessibilityLabel=@"飞行记录";
    _settings=[Glass title:@"" symbol:@"slider.horizontal.3" action:^{[w open:Settings];}];
    _settings.accessibilityLabel=@"玻璃与偏好设置";
    for(Glass *g in @[_music,_stats,_settings]) [self.view addSubview:g];
    _status=label(self.view,@"",14,UIFontWeightMedium);
    _status.textColor=ink(.89);
    _time=label(self.view,@"",86,UIFontWeightThin);
    _time.layer.shadowOpacity=.16;
    _time.layer.shadowRadius=14;
    _task=[Glass title:@"" symbol:@"scope" action:^{[w open:Tasks];}];
    _task.caption.font=font(14,UIFontWeightMedium);
    [self.view addSubview:_task];
    _route=[Glass title:@"" symbol:nil action:^{[w open:Route];}];
    [self.view addSubview:_route];
    _left=label(_route,@"",26,UIFontWeightBold);
    _right=label(_route,@"",26,UIFontWeightBold);
    _from=label(_route,@"",13,UIFontWeightMedium);
    _to=label(_route,@"",13,UIFontWeightMedium);
    _from.textColor=_to.textColor=ink(.86);
    _track=[Track new]; _track.backgroundColor=UIColor.clearColor;
    _track.userInteractionEnabled=NO;
    [_route addSubview:_track];
    _note=label(_route,@"",11,UIFontWeightMedium);
    _note.textColor=ink(.86);
    NSMutableArray *buttons=[NSMutableArray array];
    for (NSNumber *n in @[@15,@25,@45,@60,@0]) {
        Glass *g=[Glass title:n.intValue ? [NSString stringWithFormat:@"%@′",n] : @"自定" symbol:nil action:^{
            if (n.intValue) [w duration:n.intValue]; else [w open:Minutes];
        }];
        g.tag=n.intValue;
        if(g.tag) g.accessibilityLabel=[NSString stringWithFormat:@"%@ 分钟",n];
        [self.view addSubview:g];
        [buttons addObject:g];
    }
    _presets=buttons;
    _eta=label(self.view,@"",15,UIFontWeightMedium);
    _eta.textColor=ink(.9);
    _actions=[[UIStackView alloc] initWithFrame:CGRectZero];
    _actions.spacing=12;
    [self.view addSubview:_actions];
    _stop=[Glass title:@"" symbol:@"stop.fill" action:^{[w open:Abort];}];
    _stop.accessibilityLabel=@"结束本次飞行";
    [_actions addArrangedSubview:_stop];
    NSLayoutConstraint *limit=[_stop.widthAnchor constraintEqualToConstant:62];
    limit.priority=999; limit.active=YES;
    _start=[Glass title:@"" symbol:@"airplane.departure" action:^{[w primary];}];
    _start.accent=YES; _start.caption.font=font(19,UIFontWeightSemibold);
    [_actions addArrangedSubview:_start];
    [self update];
    for (NSString *name in @[UIAccessibilityReduceMotionStatusDidChangeNotification,UIAccessibilityReduceTransparencyStatusDidChangeNotification]) {
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(accessibilityChanged:) name:name object:nil];
    }
#if TARGET_OS_SIMULATOR
    NSArray *args=NSProcessInfo.processInfo.arguments;
    if ([args containsObject:@"-demoFlight"]) [self exerciseFlight];
    if ([args containsObject:@"-demoGlass"]) [self open:Settings];
#endif
}
#if TARGET_OS_SIMULATOR
#include "../Tests/Flow.inc"
#endif
- (void)accessibilityChanged:(NSNotification *)notification {
    [self update]; refreshAll(self.view);
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect bounds=self.view.bounds;
    UIEdgeInsets safe=self.view.safeAreaInsets;
    CGFloat h=bounds.size.height, w=bounds.size.width, top=safe.top+8;
    CGFloat width=MIN(510,w-40), x=(w-width)/2;
    CGFloat bottom=h-safe.bottom-14;
    BOOL compact=(bottom-top)<655;
    CGFloat button=compact?52:62, line=compact?44:48, gap=compact?10:14;
    _sky.frame=_dusk.frame=bounds;
    _brand.frame=CGRectMake(x+3,top-1,110,27);
    _sub.frame=CGRectMake(x+4,top+27,125,14);
    int i=0;
    for(Glass *g in @[_settings,_stats,_music]) g.frame=CGRectMake(w-x-44-54*i++,top,44,44);
    _actions.frame=CGRectMake(x,bottom-button,width,button);
    CGFloat presets=bottom-button-gap-line;
    _eta.frame=CGRectMake(x,presets,width,line);
    CGFloat bw=(width-32)/5;
    i=0;
    for (Glass *g in _presets) g.frame=CGRectMake(x+(bw+8)*i++,presets,bw,line);
    CGFloat rh=compact?75:88;
    CGFloat ry=presets-gap-rh;
    _route.frame=CGRectMake(x,ry,width,rh);
    CGFloat block=MIN(92,width*.26);
    _left.frame=CGRectMake(8,rh/2-26,block,31);
    _right.frame=CGRectMake(width-block-8,rh/2-26,block,31);
    _from.frame=CGRectMake(8,rh/2+6,block,21);
    _to.frame=CGRectMake(width-block-8,rh/2+6,block,21);
    _track.frame=CGRectMake(block+12,rh/2-23,width-block*2-24,40);
    _note.frame=CGRectMake(block+2,rh/2+9,width-block*2-4,19);
    CGFloat available=ry-top-44;
    CGFloat center=top+44+available*.25;
    CGFloat size=MIN(MIN(95,width*.269),available*.216);
    _time.font=[UIFont monospacedDigitSystemFontOfSize:size weight:UIFontWeightLight];
    _time.frame=CGRectMake(x,center-size*.61,width,size*1.22);
    _status.frame=CGRectMake(x,center-size*.61-22,width,22);
    CGFloat taskW=MIN(width,MAX(134,_task.caption.intrinsicContentSize.width+69));
    _task.frame=CGRectMake((w-taskW)/2,center+size*.58+4,taskW,42);
    CGFloat jetTop=CGRectGetMaxY(_task.frame);
    _jet.frame=CGRectMake(0,jetTop,w,MAX(1,ry-jetTop));
}
- (void)save {
    [Prefs setObject:@{@"phase":@(_clock.phase),@"duration":@(_clock.duration),@"end":@(_clock.deadline),@"held":@(_clock.held),@"history":_history} forKey:@"state"];
}
- (void)duration:(int)m {
    if (_clock.phase!=Boarding) return;
    [Prefs setInteger:m forKey:@"minutes"];
    _clock.duration=m*60;
    [self update];
}
- (void)primary {
    if (_clock.phase==Arrived) { [self open:Receipt]; return; }
    double time=now();
    if ([self checkArrival]) return;
    toggleFlight(&_clock,time);
    [self save]; notifications(_clock);
    [self update];
}
- (void)reset {
    _clock=(Clock){Boarding,(int)[Prefs integerForKey:@"minutes"]*60,0,0};
    [self save]; notifications(_clock); [self close]; [self update];
}
- (BOOL)checkArrival {
    if (!land(&_clock,now())) return NO;
    [_history insertObject:@{@"date":[NSDate dateWithTimeIntervalSince1970:_clock.deadline],@"minutes":@(_clock.duration/60),@"task":[Prefs stringForKey:@"task"],@"route":routeName([Prefs integerForKey:@"from"],[Prefs integerForKey:@"to"])} atIndex:0];
    [self save];
    [self close]; [self update];
    if (_active) {
        if ([Prefs boolForKey:@"haptic"]) [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
        [self open:Receipt];
    }
    return YES;
}
- (void)tick {
    if ([self checkArrival]) return;
    double left=secondsLeft(_clock,now());
    _time.text=format(ceil(left));
    double f=1-left/_clock.duration;
    _track.fraction=_clock.phase==Boarding?.5:f;
    _note.text=_clock.phase==Boarding?@"选择航线": [NSString stringWithFormat:@"%.0f%%  ·  %d 分钟",floor(f*100),_clock.duration/60];
}
- (void)activate {
    _active=YES;
    if (![self checkArrival]) [self update];
}
- (void)sleep {
    _active=NO;
    _preview=NO;
    if (_clock.phase!=Flying) [_audio stop];
    [_jet cruise:NO animated:NO];
    [self save];
}
- (void)update {
    BOOL ready=_clock.phase==Boarding, flying=_clock.phase==Flying, done=_clock.phase==Arrived;
    NSInteger from=[Prefs integerForKey:@"from"],to=[Prefs integerForKey:@"to"];
    _left.text=airport(from,NO); _right.text=airport(to,NO);
    _from.text=airport(from,YES); _to.text=airport(to,YES);
    _route.accessibilityLabel=routeName(from,to);
    _route.userInteractionEnabled=_task.userInteractionEnabled=ready;
    _route.accessibilityTraits=_task.accessibilityTraits=ready ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    _task.caption.text=_task.accessibilityLabel=[Prefs stringForKey:@"task"];
    [_task setNeedsLayout];
    _status.text=@[@"准 备 登 机",@"专 注 飞 行 中",@"航 程 已 暂 停",@"已 抵 达 目 的 地"][_clock.phase];
    _start.caption.text=_start.accessibilityLabel=@[@"开始飞行",@"暂停飞行",@"继续飞行",@"查看登机牌"][_clock.phase];
    _start.glyph.image=[UIImage systemImageNamed:@[@"airplane.departure",@"pause.fill",@"play.fill",@"ticket.fill"][_clock.phase]];
    [_start refresh];
    _stop.hidden=ready||done;
    BOOL custom=![@[@15,@25,@45,@60] containsObject:@(_clock.duration/60)];
    for (Glass *g in _presets) {
        g.chosen=g.tag ? g.tag==_clock.duration/60 : custom;
        g.hidden=!ready;
        [g refresh];
    }
    _eta.hidden=ready;
    NSString *time=[NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:_clock.deadline] dateStyle:NSDateFormatterNoStyle timeStyle:NSDateFormatterShortStyle];
    _eta.text=done ? @"航程已完成，记录已保存" : flying ? [NSString stringWithFormat:@"预计 %@ 抵达%@",time,_to.text] : @"计时与环境音已暂停";
    _music.chosen=([Prefs integerForKey:@"sound"]>0); [_music refresh];
    [_jet cruise:flying animated:_active&&[Prefs boolForKey:@"animate"]&&_clock.phase!=Holding];
    UIApplication.sharedApplication.idleTimerDisabled=flying&&[Prefs boolForKey:@"awake"];
    if(flying) [_audio play:[Prefs integerForKey:@"sound"]]; else if(!_preview) [_audio stop];
    [_pulse invalidate]; _pulse=nil;
    if (flying) {
        __weak Cockpit *w=self;
        _pulse=[NSTimer timerWithTimeInterval:.4 repeats:YES block:^(NSTimer *timer){ [w tick]; }];
        [NSRunLoop.mainRunLoop addTimer:_pulse forMode:NSRunLoopCommonModes];
    }
    [self tick];
    [self.view setNeedsLayout];
}
- (void)close {
    if (_preview && _clock.phase!=Flying) [_audio stop];
    _preview=NO;
    [_overlay removeFromSuperview]; _overlay=nil; _sheet=nil; _field=nil; _page=None;
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,nil);
}
- (void)open:(Page)page {
    _origin=[Prefs integerForKey:@"from"]; _dest=[Prefs integerForKey:@"to"];
    _choosingDest=YES;
    _draft=_clock.duration/60;
    [self build:page];
}
- (UILabel *)row:(NSString *)text height:(CGFloat)h size:(CGFloat)size {
    UILabel *l=label(_sheet,text,size,UIFontWeightMedium);
    l.frame=CGRectMake(0,_y,_width,h);
    l.textAlignment=NSTextAlignmentLeft;
    l.numberOfLines=0;
    _y+=h+8;
    return l;
}
- (void)hint:(NSString *)text {
    CGFloat h=ceil([text boundingRectWithSize:CGSizeMake(_width,1000) options:NSStringDrawingUsesLineFragmentOrigin attributes:@{NSFontAttributeName:font(14,UIFontWeightMedium)} context:nil].size.height);
    [self row:text height:h+8 size:14].textColor=ink(.75);
}
- (Glass *)button:(NSString *)title icon:(NSString *)symbol on:(BOOL)on tap:(void (^)(void))tap {
    Glass *g=[Glass title:title symbol:symbol action:tap];
    g.frame=CGRectMake(0,_y,_width,52);
    g.chosen=on;
    [g refresh]; [_sheet addSubview:g];
    _y+=64; return g;
}
- (void)slider:(NSString *)name key:(NSString *)key {
    UILabel *text=[self row:name height:25 size:16];
    UISlider *s=[UISlider new];
    s.frame=CGRectMake(0,_y,_width,40);
    s.minimumTrackTintColor=rgb(0x70DCFF,1);
    s.accessibilityLabel=name;
    _y+=56;
    [_sheet addSubview:s];
    if (key) s.value=[Prefs floatForKey:key]; else {
        s.minimumValue=1; s.maximumValue=180; s.value=_draft;
    }
    __weak Cockpit *w=self;
    void (^changed)(float)=^(float v) {
        Cockpit *me=w; if(!me) return;
        if (!key) {
            me->_draft=lroundf(v);
            text.text=[NSString stringWithFormat:@"%ld 分钟",(long)me->_draft];
            return;
        }
        text.text=[NSString stringWithFormat:@"%@    %.0f%%",name,v*100];
        [Prefs setFloat:v forKey:key];
        if ([key isEqualToString:@"volume"]) [me->_audio volume:v];
        else [me refreshGlass];
    };
    [s addAction:[UIAction actionWithHandler:^(UIAction *a){ changed([(UISlider *)a.sender value]); }] forControlEvents:UIControlEventValueChanged];
    changed(s.value);
}
- (void)refreshGlass {
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    refreshAll(self.view);
    [CATransaction commit];
}
- (void)option:(NSString *)title key:(NSString *)key {
    BOOL enabled=[Prefs boolForKey:key];
    __weak Cockpit *w=self;
    [self button:[NSString stringWithFormat:@"%@   ·   %@",title,enabled?@"开":@"关"] icon:enabled?@"checkmark.circle.fill":@"circle" on:enabled tap:^{
        Cockpit *me=w; if (!me) return;
        if ([key isEqualToString:@"notify"] && !enabled) {
            [UNUserNotificationCenter.currentNotificationCenter requestAuthorizationWithOptions:UNAuthorizationOptionAlert|UNAuthorizationOptionSound completionHandler:^(BOOL granted,NSError *error){
                dispatch_async(dispatch_get_main_queue(),^{
                    [Prefs setBool:granted forKey:key];
                    notifications(me->_clock);
                    if (me->_page==Settings) {
                        [me build:Settings];
                        if (!granted) {
                            [me hint:@"无法发送提醒，请在系统设置的「通知」中允许云航专注发送通知。"];
                            me->_sheet.contentSize=CGSizeMake(me->_width,me->_y+40);
                        }
                    }
                });
            }];
            return;
        }
        [Prefs setBool:!enabled forKey:key];
        if ([key isEqualToString:@"notify"]) notifications(me->_clock);
        [me update]; [me build:Settings]; [me refreshGlass];
    }];
}
- (void)build:(Page)page {
    BOOL same=(_page==page);
    CGFloat offset=same?_sheet.contentOffset.y:0;
    [_overlay removeFromSuperview];
    _page=page;
    CGRect b=self.view.bounds;
    _overlay=[[UIView alloc] initWithFrame:b];
    _overlay.accessibilityViewIsModal=YES;
    [self.view addSubview:_overlay];
    UIVisualEffectView *veil=[[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialDark]];
    veil.frame=b;
    veil.backgroundColor=rgb(0x071631,.48);
    [_overlay addSubview:veil];
    _width=MIN(460,b.size.width-48);
    CGFloat x=(b.size.width-_width)/2, top=MAX(self.view.safeAreaInsets.top,49)+12;
    NSArray *titles=@[@"",@"玻璃与偏好",@"机舱环境音",@"专注时长",@"选择航线",@"本次专注",@"飞行记录",@"提前结束？",@"顺利抵达"];
    UILabel *header=label(_overlay,titles[page],26,UIFontWeightBold);
    header.textAlignment=NSTextAlignmentLeft;
    header.frame=CGRectMake(x,top,_width-60,46);
    __weak Cockpit *w=self;
    Glass *dismiss=[Glass title:@"" symbol:@"xmark" action:^{[w close];}];
    dismiss.accessibilityLabel=@"关闭";
    dismiss.frame=CGRectMake(x+_width-46,top,46,46);
    [_overlay addSubview:dismiss];
    _sheet=[[UIScrollView alloc] initWithFrame:CGRectMake(x,top+66,_width,b.size.height-top-66)];
    _sheet.showsVerticalScrollIndicator=NO;
    _sheet.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    _sheet.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    [_overlay addSubview:_sheet];
    _y=4;
    switch(page) {
        case Settings: {
            [self button:@"轻触体验回弹" icon:@"sparkles" on:YES tap:^{}];
            [self slider:@"玻璃高光" key:@"shine"];
            [self slider:@"着色浓度" key:@"density"];
            [self slider:@"按压回弹" key:@"elastic"];
            [self option:@"清透玻璃" key:@"clear"];
            if ([NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){26,0,0}]) [self hint:@"使用系统 Liquid Glass。清透模式让更多云层透过按钮。"];
            else [self hint:@"当前使用磨砂玻璃。升级到 iOS 26 可启用系统 Liquid Glass。"];
            [self option:@"按键振动" key:@"haptic"];
            [self option:@"飞机动态" key:@"animate"];
            [self option:@"飞行时保持亮屏" key:@"awake"];
            [self option:@"到达提醒" key:@"notify"];
            [self hint:@"如需屏蔽干扰，请在控制中心开启「专注模式」。系统的「减弱动态效果」和「降低透明度」优先于应用设置。"];
            [self button:@"恢复玻璃默认值" icon:@"arrow.counterclockwise" on:NO tap:^{
                for (NSString *key in @[@"shine",@"density",@"elastic",@"clear"]) [Prefs removeObjectForKey:key];
                [w build:Settings]; [w refreshGlass];
            }];
            break;
        }
        case Sounds: {
            [self slider:@"音量" key:@"volume"];
            NSArray *modes=@[@"静音",@"客舱低鸣",@"雨声",@"白噪音"];
            NSArray *icons=@[@"speaker.slash.fill",@"airplane",@"cloud.rain.fill",@"waveform"];
            for (NSInteger i=0;i<4;i++) {
                [self button:modes[i] icon:icons[i] on:i==[Prefs integerForKey:@"sound"] tap:^{
                    Cockpit *me=w; if (!me) return;
                    [Prefs setInteger:i forKey:@"sound"];
                    me->_preview=me->_clock.phase!=Flying;
                    BOOL ok=[me->_audio play:i];
                    [me update]; [me build:Sounds];
                    if(!ok) [me hint:@"音频暂时不可用，请稍后重试。"];
                }];
            }
            [self hint:@"轻点试听。飞行时自动播放，暂停或抵达后停止。声音在本机合成，支持锁屏播放。"];
            break;
        }
        case Minutes: {
            [self slider:@"分钟" key:nil];
            for(int i=0;i<2;i++) {
                int change=i?1:-1;
                Glass *g=[Glass title:i?@"加一分钟":@"减一分钟" symbol:i?@"plus":@"minus" action:^{
                    Cockpit *me=w; if(!me)return;
                    me->_draft=MAX(1,MIN(180,me->_draft+change));
                    [me build:Minutes];
                }];
                g.frame=CGRectMake(i*(_width+12)/2,_y,(_width-12)/2,48);
                [_sheet addSubview:g];
            }
            _y+=70;
            [self button:@"设定时长" icon:@"checkmark" on:YES tap:^{
                Cockpit *me=w; if(!me)return;
                [me duration:(int)me->_draft]; [me close];
            }];
            break;
        }
        case Route: {
            for (int i=0;i<2;i++) {
                NSString *title=[NSString stringWithFormat:@"%@ · %@",i?@"到达":@"出发",airport(i?_dest:_origin,YES)];
                Glass *g=[Glass title:title symbol:nil action:^{
                    Cockpit *me=w; if (!me)return;
                    me->_choosingDest=(i==1); [me build:Route];
                }];
                g.chosen=(_choosingDest==i); [g refresh];
                g.frame=CGRectMake(i*(_width+10)/2,_y,(_width-10)/2,48);
                [_sheet addSubview:g];
            }
            _y+=62;
            [self button:@"确认航线" icon:@"checkmark" on:YES tap:^{
                Cockpit *me=w; if(!me)return;
                [Prefs setInteger:me->_origin forKey:@"from"]; [Prefs setInteger:me->_dest forKey:@"to"];
                [me close]; [me update];
            }];
            [self hint:@"先选「出发」或「到达」，再点城市。选择对方城市即可交换。航程时长由你设定。"];
            for(NSInteger i=0;i<(NSInteger)airports().count;i++) {
                Glass *g=[Glass title:airports()[i] symbol:nil action:^{
                    Cockpit *me=w; if(!me)return;
                    if (me->_choosingDest) {
                        if (i==me->_origin) me->_origin=me->_dest;
                        me->_dest=i;
                    } else {
                        if (i==me->_dest) me->_dest=me->_origin;
                        me->_origin=i; me->_choosingDest=YES;
                    }
                    [me build:Route]; [me->_sheet setContentOffset:CGPointZero animated:YES];
                }];
                g.chosen=i==(_choosingDest?_dest:_origin);
                [g refresh];
                g.frame=CGRectMake(i%2*(_width+10)/2,_y,(_width-10)/2,46);
                [_sheet addSubview:g];
                if(i%2) _y+=56;
            }
            break;
        }
        case Tasks: {
            _field=[[UITextField alloc] initWithFrame:CGRectMake(0,_y,_width,52)];
            _field.text=[Prefs stringForKey:@"task"]; _field.textColor=White;
            _field.backgroundColor=ink(.12); _field.layer.cornerRadius=16;
            _field.clearButtonMode=UITextFieldViewModeWhileEditing;
            _field.leftView=[[UIView alloc] initWithFrame:CGRectMake(0,0,14,1)];
            _field.leftViewMode=UITextFieldViewModeAlways;
            _field.returnKeyType=UIReturnKeyDone; _field.delegate=self;
            [_sheet addSubview:_field]; _y+=66;
            [self button:@"保存任务" icon:@"checkmark" on:YES tap:^{[w saveTask];}];
            for (NSString *task in @[@"自由专注",@"阅读",@"学习",@"工作",@"写作",@"冥想"]) {
                [self button:task icon:nil on:[task isEqualToString:_field.text] tap:^{
                    [Prefs setObject:task forKey:@"task"]; [w close]; [w update];
                }];
            }
            break;
        }
        case Logbook: {
            NSInteger today=0,total=0;
            NSCalendar *cal=NSCalendar.currentCalendar;
            for(NSDictionary *r in _history) {
                total+=[r[@"minutes"] integerValue];
                if([cal isDateInToday:r[@"date"]]) today+=[r[@"minutes"] integerValue];
            }
            [self row:[NSString stringWithFormat:@"今天 %ld 分钟",(long)today] height:48 size:29];
            [self hint:[NSString stringWithFormat:@"累计 %ld 分钟    ·    %lu 次抵达",(long)total,(unsigned long)_history.count]];
            if (!_history.count) [self hint:@"完成第一趟飞行后，登机牌就会出现在这里。"];
            for(NSDictionary *r in _history) {
                [self row:[NSString stringWithFormat:@"%@  ·  %@ 分钟",r[@"task"],r[@"minutes"]] height:25 size:18];
                NSString *date=[NSDateFormatter localizedStringFromDate:r[@"date"] dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle];
                [self hint:[NSString stringWithFormat:@"%@     %@",r[@"route"],date]];
                _y+=10;
            }
            break;
        }
        case Abort: {
            [self hint:@"提前结束将取消本次航程，不计入专注记录。"];
            [self button:@"返回航班" icon:@"airplane" on:YES tap:^{[w close];}];
            Glass *g=[self button:@"确认结束" icon:@"stop.fill" on:NO tap:^{[w reset];}];
            g.destructive=YES; [g refresh]; break;
        }
        case Receipt: {
            [self hint:@"C L O U D   F L I G H T      /      登 机 牌"];
            [self row:routeName(_origin,_dest) height:56 size:31];
            [self row:[NSString stringWithFormat:@"%@  ·  %d 分钟",[Prefs stringForKey:@"task"],_clock.duration/60] height:44 size:20];
            [self hint:[NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:_clock.deadline] dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle]];
            _y+=24;
            [self button:@"准备下一趟飞行" icon:@"airplane.departure" on:YES tap:^{[w reset];}];
            [self button:@"查看记录" icon:@"chart.bar.fill" on:NO tap:^{[w open:Logbook];}];
            break;
        }
        default: break;
    }
    _sheet.contentSize=CGSizeMake(_width,_y+60);
    _sheet.contentOffset=CGPointMake(0,MIN(offset,MAX(0,_y+60-_sheet.bounds.size.height)));
    if (!same) UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,header);
}
- (void)saveTask {
    NSString *task=[_field.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(task.length>20) task=[task substringWithRange:[task rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,20)]];
    [Prefs setObject:task.length?task:@"自由专注" forKey:@"task"];
    [self close]; [self update];
}
- (BOOL)textFieldShouldReturn:(UITextField *)textField { [self saveTask]; return YES; }
@end

@interface FlightDelegate : UIResponder <UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation FlightDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    self.window=[[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController=[Cockpit new];
    [self.window makeKeyAndVisible];
}
- (void)sceneDidBecomeActive:(UIScene *)scene { [(Cockpit *)self.window.rootViewController activate]; }
- (void)sceneDidEnterBackground:(UIScene *)scene { [(Cockpit *)self.window.rootViewController sleep]; }
@end
@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation AppDelegate
@end
int main(int argc,char **argv) {
    @autoreleasepool { return UIApplicationMain(argc,argv,nil,NSStringFromClass(AppDelegate.class)); }
}
