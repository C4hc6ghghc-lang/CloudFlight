#import "Glass.h"
#import "Jet.h"
#import "Seats.h"
#import "Passport.h"
@interface NSObject (FlightBridge)
+ (void)sync:(NSDictionary *)values;
+ (void)configure:(UIViewController *)host completion:(void (^)(NSString *message))completion;
@end
#import "Window.h"
#import "Navigation.h"
#import "Pass.h"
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
    l.textColor=Foreground;
    l.textAlignment=NSTextAlignmentCenter;
    l.adjustsFontSizeToFitWidth=YES;
    l.minimumScaleFactor=.67;
    [parent addSubview:l];
    return l;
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
    c.body=[NSString stringWithFormat:@"%@ · 航程已完成，休息一下吧。",[Prefs stringForKey:@"task"]];
    c.sound=UNNotificationSound.defaultSound;
    UNTimeIntervalNotificationTrigger *t=[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:MAX(1,clock.deadline-now()) repeats:NO];
    [center addNotificationRequest:[UNNotificationRequest requestWithIdentifier:@"landing" content:c trigger:t] withCompletionHandler:nil];
}

typedef NS_ENUM(NSInteger, Page) {None, Settings, Sounds, Minutes, Route, Tasks, Logbook, Abort, Receipt, Collection, Detail, Speed, CheckIn, SeatSelection, JourneyBook};
@interface Cockpit : UIViewController <UITextFieldDelegate>
- (void)activate;
- (void)sleep;
@end

@implementation Cockpit {
    Clock _clock;
    Cabin *_audio;
    Announcer *_calls;
    Glass *_theme,*_follow;
    CAGradientLayer *_glow;
    NSTimeInterval _guideTime;
    NSString *_nearby;
    NSTimer *_pulse;
    PortWindow *_window;
    FlightMap *_map;
    UILabel *_weather;
    NSArray<Glass *> *_modes;
    Glass *_speed,*_expand;
    NSInteger _mode,_selected,_lastFrom,_lastTo;
    BOOL _wide;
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
    NSInteger _draft;
    BOOL _preview,_active;
    UITextField *_field;
    NSMutableArray *_history;
    UIStackView *_actions;
}
- (UIStatusBarStyle)preferredStatusBarStyle {
    return self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleLight?UIStatusBarStyleDarkContent:UIStatusBarStyleLightContent;
}
- (void)paint {
    BOOL light=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleLight;
    _dusk.colors=light?@[(id)rgb(0xF8FBFD,1).CGColor,(id)rgb(0xD5E5EE,1).CGColor,(id)rgb(0xF9FBFC,1).CGColor]:
        @[(id)rgb(0x0C141D,1).CGColor,(id)rgb(0x030609,1).CGColor,(id)rgb(0x090F16,1).CGColor];
    _glow.colors=@[(id)rgb(light?0x90B6DF:0x36556A,light?.38:.27).CGColor,(id)rgb(light?0x90B6DF:0x36556A,0).CGColor];
    _glow.startPoint=CGPointMake(.85,.75);_glow.endPoint=CGPointMake(.04,.26);
    _time.layer.shadowOpacity=light?0:.15;
    [_track setNeedsDisplay];
    [self setNeedsStatusBarAppearanceUpdate];
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if(_dusk&&[self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previous])[self paint];
}
- (void)setAppearance:(NSInteger)appearance {
    [Prefs setInteger:appearance forKey:@"appearance"];
    self.overrideUserInterfaceStyle=appearance==1?UIUserInterfaceStyleLight:appearance==2?UIUserInterfaceStyleDark:UIUserInterfaceStyleUnspecified;
    _theme.glyph.image=[UIImage systemImageNamed:@[@"circle.lefthalf.filled",@"sun.max",@"moon.stars"] [appearance]];
    _theme.accessibilityLabel=[@"切换外观，当前" stringByAppendingString:@[@"自动",@"日间",@"夜间"][appearance]];
    [self paint];
    if(_page==Settings)[self build:Settings];
}
- (NSDictionary *)itinerary {
    NSInteger a=[Prefs integerForKey:@"from"],b=[Prefs integerForKey:@"to"];
    NSInteger seq=_history.count+1;
    NSString *guest=[Prefs stringForKey:@"passenger"];
    double time=now(),departure=_clock.start>0?_clock.start:time;
    double arrival=(_clock.phase==Flying||_clock.phase==Arrived)?_clock.deadline:time+secondsLeft(_clock,time)/rate(_clock);
    return @{@"date":[NSDate dateWithTimeIntervalSince1970:arrival],@"start":[NSDate dateWithTimeIntervalSince1970:departure],
        @"minutes":@(_clock.duration/60),@"elapsed":@(lround(_clock.logged)),@"task":[Prefs stringForKey:@"task"],
        @"route":routeName(a,b),@"a":airport(a,NO),@"b":airport(b,NO),@"km":@(distanceKm(a,b)),
        @"number":[NSString stringWithFormat:@"CF %04ld",(long)seq],@"gate":[NSString stringWithFormat:@"%c%02ld",(char)('A'+a%5),(long)(1+(seq*11+b)%42)],
        @"passenger":guest.length?guest:@"GUEST / TRAVELER",@"seat":[Prefs stringForKey:@"seat"]};
}
- (void)syncServices {
    NSMutableDictionary *summary=[[self itinerary] mutableCopy];
    double left=secondsLeft(_clock,now());
    summary[@"phase"]=@(_clock.phase); summary[@"end"]=@(_clock.deadline);
    summary[@"progress"]=@(1-left/_clock.duration);summary[@"remaining"]=@(left/rate(_clock));
    [NSClassFromString(@"FlightServices") sync:summary];
}
- (void)lockSetup {
    __weak Cockpit *weak=self;
    [NSClassFromString(@"FlightServices") configure:self completion:^(NSString *message){
        [Prefs setObject:message forKey:@"lockInfo"];
        [weak syncServices];
        if(weak && weak.currentPage==Settings)[weak build:Settings];
    }];
}
- (Page)currentPage {return _page;}
- (void)trackToggle {
    [Prefs setBool:![Prefs boolForKey:@"follow"] forKey:@"follow"];
    [self update];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [Prefs registerDefaults:@{@"seat":@"12F",@"effects":@YES,@"voice":@YES,@"island":@YES,@"nativeClear":@YES,@"weather":@YES,@"cinema":@YES,@"haptic":@YES,@"animate":@YES,@"volume":@.34,@"minutes":@25,@"from":@0,@"to":@1,@"task":@"自由专注"}];
#if TARGET_OS_SIMULATOR
    NSArray *args=NSProcessInfo.processInfo.arguments;
    [Prefs setInteger:[args containsObject:@"-demoDay"]?1:2 forKey:@"appearance"];
    [Prefs setBool:NO forKey:@"simple"];
    [Prefs setBool:NO forKey:@"voice"];[Prefs setBool:NO forKey:@"effects"];
    [Prefs setBool:NO forKey:@"island"];
    [Prefs setObject:@"YUN / HANG" forKey:@"passenger"];
#endif
    self.overrideUserInterfaceStyle=(UIUserInterfaceStyle)[Prefs integerForKey:@"appearance"];
    _clock=(Clock){Boarding,(int)[Prefs integerForKey:@"minutes"]*60,0,0};
    NSDictionary *state=[Prefs dictionaryForKey:@"state"];
    _history=[state[@"history"] mutableCopy] ?: [NSMutableArray array];
    if (state && [state[@"phase"] integerValue]!=Boarding) {
        _clock=(Clock){[state[@"phase"] intValue],[state[@"duration"] intValue],[state[@"end"] doubleValue],[state[@"held"] doubleValue]};
    }
    _clock.speed=MAX(1,[state[@"speed"] intValue]);
    if(_clock.phase!=Boarding){
        _clock.start=[state[@"start"] doubleValue]?:_clock.deadline-_clock.duration;
        _clock.segment=[state[@"segment"] doubleValue]?:_clock.start;
        _clock.logged=[state[@"logged"] doubleValue];
    }
    if([Prefs integerForKey:@"from"]>=portCount())[Prefs setInteger:0 forKey:@"from"];
    if([Prefs integerForKey:@"to"]>=portCount())[Prefs setInteger:1 forKey:@"to"];
    _lastFrom=_lastTo=-1;
    _audio=[Cabin new];_calls=[Announcer new];
    self.view.backgroundColor=rgb(0x030609,1);
    _dusk=[CAGradientLayer layer];
    _dusk.colors=@[(id)rgb(0x0C141D,1).CGColor,(id)rgb(0x030509,1).CGColor,(id)rgb(0x060A0F,1).CGColor];
    _dusk.locations=@[@0,@.37,@1];
    [self.view.layer addSublayer:_dusk];
    _glow=[CAGradientLayer layer];_glow.type=kCAGradientLayerRadial;
    [self.view.layer addSublayer:_glow];
    _window=[[PortWindow alloc] initWithFrame:CGRectMake(0,0,330,270)];
    if(_window)[self.view addSubview:_window];
    _weather=label(self.view,@"",10,UIFontWeightMedium);
    _weather.textColor=ink(.7);
    __weak UILabel *report=_weather;
    _window.weatherReport=^(NSString *text){report.text=text;};
    __weak Cockpit *owner=self;
    [NSTimer scheduledTimerWithTimeInterval:60 repeats:YES block:^(NSTimer *timer){
        Cockpit *me=owner;
        if(!me){[timer invalidate];return;}
        if(me->_active&&me->_clock.phase!=Flying)[me tick];
    }];
    _mode=[Prefs integerForKey:@"view"];
    if(!_window && _mode==0)_mode=1;
    _brand=label(self.view,@"云航",22,UIFontWeightBold);
    _brand.textAlignment=NSTextAlignmentLeft;
    _sub=label(self.view,@"C L O U D   F L I G H T",9,UIFontWeightBold);
    _sub.textColor=ink(.76);
    _sub.textAlignment=NSTextAlignmentLeft;
    __weak Cockpit *w=self;
    _expand=[Glass title:@"" symbol:@"arrow.up.left.and.arrow.down.right" action:^{[w expand];}];
    _expand.accessibilityLabel=@"全屏切换";[self.view addSubview:_expand];
    NSMutableArray *modes=[NSMutableArray array];
    NSArray *names=@[@"观景",@"地图",@"卫星",@"追踪"];
    for(NSInteger j=0;j<4;j++){
        Glass *g=[Glass title:names[j] symbol:nil action:^{[w chooseMode:j];}];
        g.caption.font=font(14,UIFontWeightMedium);
        [modes addObject:g]; [self.view addSubview:g];
    }
    _modes=modes;
    _speed=[Glass title:@"1×" symbol:nil action:^{[w open:Speed];}];
    [self.view addSubview:_speed];
    _follow=[Glass title:@"" symbol:@"location.fill" action:^{[w trackToggle];}];
    [self.view addSubview:_follow];
    _theme=[Glass title:@"" symbol:@"moon.stars" action:^{
        [w setAppearance:([Prefs integerForKey:@"appearance"]+1)%3];
    }];
    [self.view addSubview:_theme];
    [self setAppearance:[Prefs integerForKey:@"appearance"]];
    _music=[Glass title:@"" symbol:@"waveform" action:^{[w open:Sounds];}];
    _music.accessibilityLabel=@"环境音";
    _stats=[Glass title:@"" symbol:@"ticket" action:^{[w open:Logbook];}];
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
    if ([args containsObject:@"-demoCheck"]) [self open:CheckIn];
    if ([args containsObject:@"-demoSeats"]) [self open:SeatSelection];
    if ([args containsObject:@"-demoSimple"]) { [self reset];[Prefs setBool:YES forKey:@"simple"];[self chooseMode:0]; }
    if ([args containsObject:@"-demoPassport"]) [self open:JourneyBook];
    if ([args containsObject:@"-demoFlight"]) {
        [self exerciseFlight];
        NSCAssert(_clock.phase==Flying,@"Failed to start return flight");
    }
    if ([args containsObject:@"-demoGlass"]) [self open:Settings];
    if ([args containsObject:@"-demoRoute"]) { [self duration:60]; [self open:Route]; }
    if ([args containsObject:@"-demoPass"]) { [self exerciseFlight]; [self open:Receipt]; }
    if ([args containsObject:@"-demoMap"]||[args containsObject:@"-demoSatellite"]) {
        [self reset]; [self duration:60]; [self open:CheckIn];[self primary];
        _clock.deadline=now()+1710; _clock.start=_clock.segment=now()-1890;
        [self chooseMode:[args containsObject:@"-demoMap"]?1:2]; [self expand];
    }
    if ([args containsObject:@"-demoShelf"]) { [self collectFromTest]; }
    if ([args containsObject:@"-demoWindow"]) [self expand];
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
    _dusk.frame=_glow.frame=bounds;
    BOOL simple=[Prefs boolForKey:@"simple"];
    CGFloat stride=MIN(53,(width-142)/3);
    stride=MAX(46,stride);
    _brand.frame=CGRectMake(x+3,top-1,110,27);
    _sub.frame=CGRectMake(x+4,top+27,MIN(123,width-53-3*stride),14);
    int i=0;
    for(Glass *g in @[_settings,_stats,_music,_theme]) g.frame=CGRectMake(w-x-44-stride*i++,top,44,44);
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
    CGFloat my=ry-44-gap;
    if(simple)my+=44+gap;
    if(_wide)my=bottom-44;
    i=0;
    for(Glass *g in _modes)g.frame=CGRectMake(x+(bw+8)*i++,my,bw,44);
    _speed.frame=CGRectMake(x+(bw+8)*4,my,bw,44);
    CGFloat head=top+52;
    CGFloat size=compact?48:MIN(74,w*.18);
    _time.font=[UIFont monospacedDigitSystemFontOfSize:size weight:UIFontWeightLight];
    _time.frame=CGRectMake(x,head,width*.63,size*1.16);
    _time.textAlignment=NSTextAlignmentLeft;
    CGFloat taskW=width*.37;
    _task.frame=CGRectMake(x+width-taskW,head+size*.58-21,taskW,42);
    _status.frame=CGRectMake(x,head+size*1.16,width,18);
    _status.font=font(12,UIFontWeightMedium);_status.textColor=ink(.6);
    CGFloat sceneTop=head+size*1.16+21;
    CGRect scene=CGRectMake(x,sceneTop,width,MAX(1,my-sceneTop-9));
    if(_wide){
        _time.frame=CGRectMake(x,top,width-56,62);
        _time.font=[UIFont monospacedDigitSystemFontOfSize:44 weight:UIFontWeightLight];
        scene=CGRectMake(0,top+62,w,MAX(1,my-top-76));
    }
    CGRect windowScene=scene;
    if(_wide&&windowScene.size.height>windowScene.size.width*1.39){
        windowScene.size.height=windowScene.size.width*1.39;
        windowScene.origin.y=CGRectGetMidY(scene)-windowScene.size.height*.5;
    }
    _window.layer.cornerRadius=24;_window.clipsToBounds=YES;
    _window.frame=windowScene;_jet.frame=scene;_map.frame=scene;
    _expand.frame=CGRectMake(w-x-44,_wide?top+8:scene.origin.y+3,44,44);
    _weather.frame=CGRectMake(scene.origin.x+4,CGRectGetMaxY(scene)-16,scene.size.width-8,16);
    _follow.frame=CGRectMake(scene.origin.x+9,scene.origin.y+8,44,44);
    _eta.numberOfLines=2;
    if(simple&&!_wide)_task.frame=CGRectMake(x+width-taskW,head+size*.58-21,taskW,44);
}
- (void)expand {
    _wide=!_wide;
    for(UIView *v in @[_route,_task,_actions,_brand,_status,_sub,_music,_settings,_stats,_theme])v.hidden=_wide;
    [self update];
}
- (void)chooseMode:(NSInteger)m {
    if(!m&&!_window){
        _status.text=@"设备未能初始化 Metal 观景画面";
        return;
    }
    _mode=m;[Prefs setInteger:m forKey:@"view"];
    [self update];
}
- (void)sceneFrom:(NSInteger)a to:(NSInteger)b {
    BOOL maps=_mode==1||_mode==2;
    if(maps&&!_map){
        _map=[[FlightMap alloc] initWithFrame:_window?_window.frame:self.view.bounds];
        _map.clipsToBounds=YES;_map.layer.cornerRadius=24;
        [self.view insertSubview:_map belowSubview:_expand];
    }
    if(maps){
        _map.mapType=_mode==1?MKMapTypeStandard:MKMapTypeHybrid;
        if(a!=_lastFrom||b!=_lastTo){[_map showFrom:a to:b radius:0];_lastFrom=a;_lastTo=b;}
    }
    _map.hidden=!maps;
    BOOL simple=[Prefs boolForKey:@"simple"]&&!_wide;
    _follow.hidden=!maps;
    _follow.chosen=[Prefs boolForKey:@"follow"];
    _follow.accessibilityLabel=_follow.chosen?@"查看完整航线":@"跟随飞机";
    _follow.glyph.image=[UIImage systemImageNamed:_follow.chosen?@"point.topleft.down.to.point.bottomright.curvepath":@"location.fill"];
    [_follow refresh];
    _map.trackAircraft=_follow.chosen;
    _speed.hidden=simple;
    for(Glass *g in _modes)g.hidden=simple;
    if(_mode==3&&!_jet){
        _jet=[[Jet alloc] initWithFrame:self.view.bounds];
        [self.view insertSubview:_jet belowSubview:_expand];
    }
    _jet.hidden=_mode!=3;
    _window.hidden=_weather.hidden=_mode!=0;
    _window.paused=_mode!=0||!_active||_overlay!=nil;
    for(NSInteger i=0;i<4;i++){_modes[i].chosen=_mode==i;[_modes[i] refresh];}
    _speed.caption.text=_speed.accessibilityLabel=[NSString stringWithFormat:@"%d×",rate(_clock)];
    [_speed setNeedsLayout];
}
- (void)save {
    [Prefs setObject:@{@"phase":@(_clock.phase),@"duration":@(_clock.duration),@"end":@(_clock.deadline),@"held":@(_clock.held),@"speed":@(rate(_clock)),@"start":@(_clock.start),@"segment":@(_clock.segment),@"logged":@(_clock.logged),@"history":_history} forKey:@"state"];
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
    BOOL takingOff=_clock.phase==Boarding;
    if(takingOff&&_page!=CheckIn&&![Prefs boolForKey:@"simple"]){
        [self open:CheckIn];return;
    }
    if(takingOff)[self close];
    toggleFlight(&_clock,time);
    if(takingOff&&_active){
        [_calls departFor:airport([Prefs integerForKey:@"to"],YES)];
        [Cinematic playIn:self.view landing:NO completion:^{}];
    }else if(_clock.phase==Holding)[_calls stop];
    [self syncServices];
    [self save]; notifications(_clock);
    [self update];
}
- (void)reset {
    _clock=(Clock){Boarding,(int)[Prefs integerForKey:@"minutes"]*60,0,0};
    _selected=0;
    [_calls stop];[self syncServices];
    [Prefs removeObjectForKey:@"pendingArrival"];
    [self save]; notifications(_clock); [self close]; [self update];
}
- (BOOL)checkArrival {
    if (!land(&_clock,now())) return NO;
    _selected=0;
    NSDictionary *r=[self itinerary];
    [self syncServices];
    [_history insertObject:r atIndex:0];
    [self save];[self close];
    if(_wide)[self expand];else [self update];
    if (_active) {
        if ([Prefs boolForKey:@"haptic"]) [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
        __weak Cockpit *weak=self;
        [_calls arriveAt:airport([Prefs integerForKey:@"to"],YES)];
        [Cinematic playIn:self.view landing:YES completion:^{[weak open:Receipt];}];
    }else [Prefs setBool:YES forKey:@"pendingArrival"];
    return YES;
}
- (void)tick {
    if ([self checkArrival]) return;
    double left=secondsLeft(_clock,now());
    _time.text=format(ceil(left));
    if(_clock.phase==Flying){
        double elapsed=_clock.duration-left;
        _status.text=elapsed<2?@"滑 行 中":elapsed<5?@"起 飞 中":left<MIN(45,_clock.duration*.11)?@"准 备 降 落":@"巡 航 中";
    }
    double f=1-left/_clock.duration;
    if(_mode==0&&_active)[_window observe:waypoint([Prefs integerForKey:@"from"],[Prefs integerForKey:@"to"],f)];
    if(_mode==1||_mode==2){
        [_map progress:f];
        if(_clock.phase==Flying && now()-_guideTime>6){
            _nearby=cityContext(waypoint([Prefs integerForKey:@"from"],[Prefs integerForKey:@"to"],f));
            _guideTime=now();
        }
        if(_clock.phase==Flying&&_nearby){_eta.text=_nearby;_eta.font=font(12,UIFontWeightMedium);}
    }
    _track.fraction=_clock.phase==Boarding?.5:f;
    _note.text=_clock.phase==Boarding?[NSString stringWithFormat:@"选航线 · %.0f km",radiusKm(_clock.duration/60,1)]: [NSString stringWithFormat:@"%.0f%%  ·  %d 分钟",floor(f*100),_clock.duration/60];
}
- (void)activate {
    _active=YES;
    if (![self checkArrival]) { [self update];[self syncServices]; }
    if([Prefs boolForKey:@"pendingArrival"]&&_clock.phase==Arrived){
        [Prefs removeObjectForKey:@"pendingArrival"];
        __weak Cockpit *weak=self;
        [_calls arriveAt:airport([Prefs integerForKey:@"to"],YES)];
        [Cinematic playIn:self.view landing:YES completion:^{[weak open:Receipt];}];
    }
}
- (void)sleep {
    _active=NO;_window.paused=YES;
    _preview=NO;
    if (_clock.phase!=Flying) [_audio stop];
    [_jet cruise:NO animated:NO];
    [self save];
}
- (void)update {
    BOOL ready=_clock.phase==Boarding, flying=_clock.phase==Flying, done=_clock.phase==Arrived;
    NSInteger from=[Prefs integerForKey:@"from"],to=[Prefs integerForKey:@"to"];
    [self sceneFrom:from to:to];
    _left.text=airport(from,NO); _right.text=airport(to,NO);
    _from.text=airport(from,YES); _to.text=airport(to,YES);
    _route.accessibilityLabel=routeName(from,to);
    _route.userInteractionEnabled=_task.userInteractionEnabled=ready;
    _route.accessibilityTraits=_task.accessibilityTraits=ready ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    _task.caption.text=_task.accessibilityLabel=[Prefs stringForKey:@"task"];
    [_task setNeedsLayout];
    _status.text=@[@"准 备 登 机",@"专 注 飞 行 中",@"航 程 已 暂 停",@"已 抵 达 目 的 地"][_clock.phase];
    _start.caption.text=_start.accessibilityLabel=@[[Prefs boolForKey:@"simple"]?@"一键起飞":@"办理登机",@"暂停飞行",@"继续飞行",@"查看登机牌"][_clock.phase];
    _start.glyph.image=[UIImage systemImageNamed:@[@"airplane.departure",@"pause.fill",@"play.fill",@"ticket.fill"][_clock.phase]];
    [_start refresh];
    _stop.hidden=ready||done;
    BOOL custom=![@[@15,@25,@45,@60] containsObject:@(_clock.duration/60)];
    for (Glass *g in _presets) {
        g.chosen=g.tag ? g.tag==_clock.duration/60 : custom;
        g.hidden=!ready||_wide;
        [g refresh];
    }
    _eta.hidden=ready||_wide;_eta.font=font(15,UIFontWeightMedium);
    NSDateFormatter *local=[NSDateFormatter new];local.dateFormat=@"HH:mm";
    local.timeZone=airportZone(airport(to,NO));
    NSString *time=[local stringFromDate:[NSDate dateWithTimeIntervalSince1970:_clock.deadline]];
    _eta.text=done ? @"航程已完成，记录已保存" : flying ? [NSString stringWithFormat:@"预计当地时间 %@ 抵达%@",time,_to.text] : @"计时与环境音已暂停";
    if(flying&&[Prefs boolForKey:@"lockActive"])_eta.text=[@"应用锁开启   ·   " stringByAppendingString:_eta.text];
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
    _window.paused=!_active||_mode!=0;
    [_overlay removeFromSuperview]; _overlay=nil; _sheet=nil; _field=nil; _page=None;
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,nil);
}
- (void)open:(Page)page {

    if(page==Receipt)_selected=0;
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
        if([key isEqualToString:@"island"]||[key isEqualToString:@"lockOn"])[me syncServices];
        if([key isEqualToString:@"simple"]&&!enabled)[me chooseMode:0];
        if([key isEqualToString:@"voice"]||[key isEqualToString:@"effects"])[me->_calls stop];
        [me update]; [me build:me->_page]; [me refreshGlass];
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
    _window.paused=YES;
    UIView *veil=[UIView new];
    veil.frame=b;
    veil.backgroundColor=[UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *trait){return trait.userInterfaceStyle==UIUserInterfaceStyleDark?rgb(0x08090B,1):rgb(0xEAF1F6,1);}];
    [_overlay addSubview:veil];
    _width=MIN(460,b.size.width-48);
    CGFloat x=(b.size.width-_width)/2, top=MAX(self.view.safeAreaInsets.top,49)+12;
    NSArray *titles=@[@"",@"玻璃与偏好",@"机舱环境音",@"专注时长",@"选择航线",@"本次专注",@"飞行记录",@"提前结束？",@"顺利抵达",@"飞行纪念",@"航程详情",@"飞行倍速",@"登机牌",@"选座与乘机名",@"飞行护照"];
    UILabel *header=label(_overlay,titles[page],26,UIFontWeightBold);
    header.textAlignment=NSTextAlignmentLeft;
    header.frame=CGRectMake(x,top,_width-60,46);
    __weak Cockpit *w=self;
    Glass *dismiss=[Glass title:@"" symbol:@"xmark" action:^{[w close];}];
    dismiss.accessibilityLabel=@"关闭";
    dismiss.frame=CGRectMake(x+_width-46,top,46,46);
    [_overlay addSubview:dismiss];
    _sheet=[[UIScrollView alloc] initWithFrame:CGRectMake(x,top+66,_width,b.size.height-top-66)];
    _sheet.showsVerticalScrollIndicator=YES;
    _sheet.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    _sheet.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    [_overlay addSubview:_sheet];
    _y=4;
    switch(page) {
        case CheckIn: {
            Glass *board=[self button:@"确认登机" icon:@"airplane.departure" on:NO tap:^{[w primary];}];
            board.accessibilityIdentifier=@"confirmBoarding";
            BoardingPass *paper=[[BoardingPass alloc] initWithRecord:[self itinerary] width:_width tear:nil];
            paper.frame=CGRectOffset(paper.frame,0,_y);[_sheet addSubview:paper];_y+=paper.bounds.size.height+12;
            [self button:@"更改乘机名和座位" icon:@"person.text.rectangle" on:NO tap:^{[w open:SeatSelection];}];
            [self hint:@"两地时间均为当地时间。座位和登机口为虚拟信息，票面用于记录专注旅程。"];
            break;
        }
        case SeatSelection:{
            Seats *cabin=[[Seats alloc] initWithWidth:_width finish:^{[w open:CheckIn];}];
            [_sheet addSubview:cabin];_y+=cabin.bounds.size.height;
            break;
        }
        case JourneyBook:{
            Passport *book=[[Passport alloc] initWithHistory:_history width:_width];
            [_sheet addSubview:book];_y+=book.bounds.size.height;
            [self button:@"查看收藏票根" icon:@"ticket.fill" on:NO tap:^{[w open:Collection];}];
            break;
        }
        case Settings: {
            NSArray *names=@[@"自动",@"日间",@"夜间"];
            for(NSInteger j=0;j<3;j++){
                Glass *button=[Glass title:names[j] symbol:nil action:^{[w setAppearance:j];}];
                button.chosen=j==[Prefs integerForKey:@"appearance"];[button refresh];
                button.frame=CGRectMake((_width+8)/3*j,_y,(_width-16)/3,47);[_sheet addSubview:button];
            }
            _y+=59;
            [self hint:@"自动模式下界面跟随系统，舷窗按航段当地的太阳位置变化。"];
            [self option:@"简洁模式 · 一键起飞" key:@"simple"];
            NSString *plugins=NSBundle.mainBundle.builtInPlugInsPath;
            NSFileManager *files=NSFileManager.defaultManager;
            BOOL island=plugins&&[files fileExistsAtPath:[plugins stringByAppendingPathComponent:@"CloudIsland.appex"]];
            if(island && [NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){16,2,0}]){
                [self option:@"实时活动与灵动岛" key:@"island"];
                if([Prefs stringForKey:@"liveError"])[self hint:[Prefs stringForKey:@"liveError"]];
            }
            if(plugins && [files fileExistsAtPath:[plugins stringByAppendingPathComponent:@"CloudShield.appex"]]){
                [self button:@"选择专注时暂停的 App" icon:@"lock.shield" on:NO tap:^{[w lockSetup];}];
                if([Prefs boolForKey:@"lockOn"])[self option:@"应用锁" key:@"lockOn"];
                [self hint:[Prefs stringForKey:@"lockInfo"]?:@"应用锁依赖家庭控制签名与系统授权。仅锁定你选择的 App，暂停或结束时解除。"];
            }else{
                [self hint:@"当前安装包未保留应用锁扩展，可通过系统控制中心开启专注模式。"];
            }
            [self option:@"远处雷雨光效" key:@"storms"];
            [self option:@"原生清透玻璃" key:@"nativeClear"];
            if ([NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){26,0,0}])
                [self hint:@"开启时使用 iOS 26 的 Clear Glass，关闭时切换到系统常规玻璃。按钮未添加着色。"];
            else [self hint:@"此系统使用无色透明按钮。原生 Liquid Glass 需要 iOS 26。"];
            [self option:@"按键振动" key:@"haptic"];
            [self option:@"追踪视角动画" key:@"animate"];
            [self option:@"在线天气" key:@"weather"];
            [self hint:@"Open-Meteo 提供当前天气模型数据。仅发送虚拟航段的粗略经纬度。日夜由航段位置和当前时间计算。"];
            [self option:@"起降短片" key:@"cinema"];
            [self option:@"兼容视频 · 1080p" key:@"hd"];
            [self option:@"扩大航程圈" key:@"extended"];
            [self hint:@"默认按 850 km/h 估算直线范围，扩展模式为 2,100 km/h。航程圈不代表实际班次或票务信息。"];
            [self option:@"飞行时保持亮屏" key:@"awake"];
            [self option:@"到达提醒" key:@"notify"];
            [self hint:@"系统的「减弱动态效果」和「降低透明度」优先于应用设置。"];
            break;
        }
        case Sounds: {
            [self option:@"中文机长广播" key:@"voice"];
            [self option:@"提示音和起降引擎声" key:@"effects"];
            [self slider:@"音量" key:@"volume"];
            NSArray *modes=@[@"关闭背景音",@"客舱低鸣",@"雨声",@"白噪音"];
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
            CGRect area=_sheet.bounds;
            area.size.height-=self.view.safeAreaInsets.bottom+8;
            Planner *planner=[[Planner alloc] initWithFrame:area minutes:_clock.duration/60 speed:1 done:^(NSInteger a,NSInteger b){
                [Prefs setInteger:a forKey:@"from"]; [Prefs setInteger:b forKey:@"to"];
                [w close];[w update];
            }];
            _sheet.scrollEnabled=NO;
            [_sheet addSubview:planner];break;
        }
        case Speed: {
            [self hint:@"倍速会加快倒计时和地图航迹。实际专注时长单独记入登机牌，航程圈按所选时长估算。"];
            for(int i=1;i<=5;i++){
                [self button:[NSString stringWithFormat:@"%d×",i] icon:@"gauge.medium" on:rate(_clock)==i tap:^{
                    Cockpit *me=w;if(!me||[me checkArrival])return;
                    setSpeed(&me->_clock,i,now());
                    [me syncServices];[me save];notifications(me->_clock);[me close];[me update];
                }];
            }
            break;
        }
        case Tasks: {
            _field=[[UITextField alloc] initWithFrame:CGRectMake(0,_y,_width,52)];
            _field.text=[Prefs stringForKey:@"task"]; _field.textColor=Foreground;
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
        case Collection:
        case Logbook: {
            NSInteger today=0,total=0,count=0;
            NSCalendar *cal=NSCalendar.currentCalendar;
            for(NSDictionary *r in _history){
                NSInteger actual=r[@"elapsed"]?[r[@"elapsed"] integerValue]:[r[@"minutes"] integerValue]*60;
                total+=actual;if([cal isDateInToday:r[@"date"]])today+=actual;
                if([r[@"torn"] boolValue])count++;
            }
            if(page==Logbook){
                [self row:[NSString stringWithFormat:@"今天 %ld 分 %ld 秒",(long)today/60,(long)today%60] height:42 size:25];
                [self hint:[NSString stringWithFormat:@"累计专注 %ld 分钟    ·    %lu 次抵达",(long)total/60,(unsigned long)_history.count]];
                [self button:@"飞行护照与足迹地图" icon:@"globe.asia.australia.fill" on:NO tap:^{[w open:JourneyBook];}];
                [self button:[NSString stringWithFormat:@"飞行纪念   ·   %ld",(long)count] icon:@"ticket.fill" on:YES tap:^{[w open:Collection];}];
            }
            if(!count&&page==Collection)[self hint:@"在飞行记录里打开登机牌，下拉撕票后就能在这里找到它。"];
            else if(!_history.count)[self hint:@"完成第一趟航程后，登机牌就会出现在这里。"];
            else [self hint:@"右拉或轻点票根，查看完整登机牌。"];
            for(NSInteger i=0;i<(NSInteger)_history.count;i++){
                NSDictionary *r=_history[i];
                if(page==Collection&&![r[@"torn"] boolValue])continue;
                BoardingStub *stub=[[BoardingStub alloc] initWithRecord:r width:_width pull:^{
                    Cockpit *me=w;if(!me)return;
                    me->_selected=i;[me open:Detail];
                }];
                stub.frame=CGRectMake(0,_y,_width,104);[_sheet addSubview:stub];_y+=119;
            }
            break;
        }
        case Abort: {
            [self hint:@"提前结束将取消本次航程，不计入专注记录。"];
            [self button:@"返回航班" icon:@"airplane" on:YES tap:^{[w close];}];
            Glass *g=[self button:@"确认结束" icon:@"stop.fill" on:NO tap:^{[w reset];}];
            g.destructive=YES; [g refresh]; break;
        }
        case Detail:
        case Receipt: {
            if(_selected<(NSInteger)_history.count){
                NSDictionary *r=_history[_selected];
                BoardingPass *ticket=[[BoardingPass alloc] initWithRecord:r width:_width tear:^{[w collect];}];
                ticket.frame=CGRectOffset(ticket.frame,0,_y);
                [_sheet addSubview:ticket];
                for(UIView *v in ticket.subviews)for(UIGestureRecognizer *g in v.gestureRecognizers)
                    [_sheet.panGestureRecognizer requireGestureRecognizerToFail:g];
                _y+=ticket.frame.size.height+14;
                NSInteger sec=r[@"elapsed"]?[r[@"elapsed"] integerValue]:[r[@"minutes"] integerValue]*60;
                [self hint:[NSString stringWithFormat:@"%@   ·   专注 %ld 分 %ld 秒",r[@"task"],(long)sec/60,(long)sec%60]];
                if(r[@"start"]&&r[@"date"]){
                    NSDateFormatter *dates=[NSDateFormatter new];
                    dates.dateFormat=@"yyyy.MM.dd  HH:mm:ss";
                    [self hint:[NSString stringWithFormat:@"手机时间  ·  起飞   %@\n手机时间  ·  抵达   %@",[dates stringFromDate:r[@"start"]],[dates stringFromDate:r[@"date"]]]];
                }
                if(![r[@"torn"] boolValue])[self hint:@"沿虚线向下拉动票根，收藏到飞行纪念。"];
            }
            if(page==Receipt)[self button:@"准备下一趟飞行" icon:@"airplane.departure" on:YES tap:^{[w reset];}];
            [self button:@"飞行纪念" icon:@"ticket" on:NO tap:^{[w open:Collection];}];
            [self button:@"全部记录" icon:@"list.bullet" on:NO tap:^{[w open:Logbook];}];
            break;
        }
        default: break;
    }
    _sheet.contentSize=CGSizeMake(_width,_y+60);
    _sheet.contentOffset=CGPointMake(0,MIN(offset,MAX(0,_y+60-_sheet.bounds.size.height)));
    if (!same) UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,header);
}
- (void)collect {
    if((_page!=Detail&&_page!=Receipt)||_selected>=(NSInteger)_history.count)return;
    NSMutableDictionary *entry=[_history[_selected] mutableCopy];
    entry[@"torn"]=@YES;_history[_selected]=entry;[self save];
    [self build:_page];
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
