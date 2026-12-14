#import "Glass.h"
#if TARGET_OS_SIMULATOR
#import "../Tests/Rows.h"
#endif
#import "Schedule.h"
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
    if(seconds>=3600)return [NSString stringWithFormat:@"%02ld:%02ld:%02ld",(long)seconds/3600,(long)(seconds/60)%60,(long)seconds%60];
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
    [center removePendingNotificationRequestsWithIdentifiers:@[@"landing",@"departure"]];
    if((clock.phase!=Flying&&clock.phase!=Waiting)||![Prefs boolForKey:@"notify"])return;
    if(clock.phase==Waiting&&clock.start>now()){
        UNMutableNotificationContent *message=[UNMutableNotificationContent new];
        message.title=@"已到计划出发时间";message.body=@"航程计时开始，打开云航查看航迹。";message.sound=UNNotificationSound.defaultSound;
        UNTimeIntervalNotificationTrigger *trigger=[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:MAX(1,clock.start-now()) repeats:NO];
        [center addNotificationRequest:[UNNotificationRequest requestWithIdentifier:@"departure" content:message trigger:trigger] withCompletionHandler:nil];
    }
    UNMutableNotificationContent *c=[UNMutableNotificationContent new];
    c.title=@"专注航程已抵达";
    c.body=[NSString stringWithFormat:@"%@ · 航程已完成，休息一下吧。",[Prefs stringForKey:@"task"]];
    c.sound=UNNotificationSound.defaultSound;
    UNTimeIntervalNotificationTrigger *t=[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:MAX(1,clock.deadline-now()) repeats:NO];
    [center addNotificationRequest:[UNNotificationRequest requestWithIdentifier:@"landing" content:c trigger:t] withCompletionHandler:nil];
}

typedef NS_ENUM(NSInteger, Page) {None, Settings, Sounds, FlightList, Route, Tasks, Logbook, Abort, Receipt, Collection, Detail, RouteList, CheckIn, Passenger, JourneyBook};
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
    Glass *_expand,*_filtered,*_direct;
    NSInteger _mode,_selected,_lastFrom,_lastTo;
    BOOL _wide;
    CAGradientLayer *_dusk;
    NSMutableDictionary *_ticket;
    AirPath *_path;
    NSURLSessionDataTask *_fetch;
    UILabel *_waiting;
    UILabel *_brand,*_status,*_time,*_sub,*_left,*_right,*_from,*_to,*_note,*_eta;
    Glass *_music,*_settings,*_stats,*_route,*_start,*_stop,*_task;

    Track *_track;
    Page _page;
    UIView *_overlay;
    UIScrollView *_sheet;
    CGFloat _y,_width;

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
    double time=now(),start=_clock.start>0?_clock.start:time;
    double arrival=(_clock.phase==Flying||_clock.phase==Arrived)?_clock.deadline:time+secondsLeft(_clock,time);
    NSMutableDictionary *r=[@{@"date":[NSDate dateWithTimeIntervalSince1970:arrival],@"start":[NSDate dateWithTimeIntervalSince1970:start],
        @"minutes":@(_clock.duration/60),@"task":[Prefs stringForKey:@"task"],
        @"route":routeName(a,b),@"a":airport(a,NO),@"b":airport(b,NO),@"km":@(distanceKm(a,b)),
        @"number":@"",@"passenger":[Prefs stringForKey:@"passenger"]?:@""} mutableCopy];
    if(_ticket.count)[r addEntriesFromDictionary:_ticket];
    r[@"elapsed"]=@(lround(_clock.logged));
    if(_clock.phase==Arrived)r[@"completed"]=[NSDate dateWithTimeIntervalSince1970:_clock.deadline];
    return r;
}
- (void)rebuildPath{
    NSInteger a=[Prefs integerForKey:@"from"],b=[Prefs integerForKey:@"to"];
    _path=[[AirPath alloc] initFrom:a to:b samples:_ticket[@"samples"]];
    _lastFrom=_lastTo=-1;
    if(_clock.phase==Boarding)_clock.duration=(int)estimatedMinutes(a,b)*60;
}
- (NSString *)traceLabel{
    if(_ticket[@"trackDay"])return [NSString stringWithFormat:@"%@ 历史 · 虚线估算",_ticket[@"trackDay"]];
    if(_fetch)return @"正在查询历史航迹";
    return _path.ends==2?@"按跑道方向估算航迹":@"航迹估算 · 跑道资料不全";
}
- (void)findTrace{
    if(![_ticket[@"scheduled"] boolValue]||_ticket[@"samples"]||_fetch)return;
#if TARGET_OS_SIMULATOR
    if([NSProcessInfo.processInfo.arguments containsObject:@"-demoFlight"])return;
#endif
    __weak Cockpit *weak=self;
    NSDictionary *key=_ticket;
    _fetch=loadPath(_ticket,^(NSDictionary *trace){
        Cockpit *me=weak;
        if(!me||key!=me->_ticket)return;
        me->_fetch=nil;
        if(trace){
            [me->_ticket addEntriesFromDictionary:trace];
            [me rebuildPath];[me save];
        }
        [me update];
    });
}
- (void)reserve:(NSDictionary *)flight{
    double start=[flight[@"start"] timeIntervalSince1970],end=[flight[@"date"] timeIntervalSince1970];
    NSInteger a=airportIndex(flight[@"a"]),b=airportIndex(flight[@"b"]);
    if(a==NSNotFound||b==NSNotFound||a==b||!reserveFlight(&_clock,start,end,now()))return;
    [Prefs setInteger:a forKey:@"from"];[Prefs setInteger:b forKey:@"to"];
    _ticket=[flight mutableCopy];_ticket[@"passenger"]=[Prefs stringForKey:@"passenger"]?:@"";
    [self rebuildPath];[self save];[self findTrace];[self update];[self syncServices];
    notifications(_clock);
    [self open:CheckIn];
}
- (void)syncServices {
    NSMutableDictionary *summary=[[self itinerary] mutableCopy];
    double left=secondsLeft(_clock,now());
    summary[@"phase"]=@(_clock.phase); summary[@"end"]=@(_clock.deadline);
    summary[@"progress"]=@(1-left/_clock.duration);summary[@"remaining"]=@(left);
    if(![summary[@"number"] length])summary[@"number"]=@"自主航程";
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
    [Prefs registerDefaults:@{@"follow":@YES,@"effects":@YES,@"voice":@YES,@"island":@YES,@"nativeClear":@YES,@"weather":@YES,@"haptic":@YES,@"volume":@.34,@"from":@0,@"to":@1,@"task":@"自由专注"}];
#if TARGET_OS_SIMULATOR
    NSArray *args=NSProcessInfo.processInfo.arguments;
    [Prefs setInteger:[args containsObject:@"-demoDay"]?1:2 forKey:@"appearance"];
    [Prefs setBool:NO forKey:@"simple"];
    [Prefs setBool:NO forKey:@"voice"];[Prefs setBool:NO forKey:@"effects"];
    [Prefs setBool:NO forKey:@"island"];
    [Prefs setObject:@"YUN / HANG" forKey:@"passenger"];
#endif
    self.overrideUserInterfaceStyle=(UIUserInterfaceStyle)[Prefs integerForKey:@"appearance"];
    _clock=(Clock){Boarding,60,0,0};
    NSDictionary *state=[Prefs dictionaryForKey:@"state"];
    _history=[state[@"history"] mutableCopy] ?: [NSMutableArray array];
    if (state && [state[@"phase"] integerValue]!=Boarding) {
        _clock=(Clock){[state[@"phase"] intValue],[state[@"duration"] intValue],[state[@"end"] doubleValue],[state[@"held"] doubleValue]};
    }
    if(_clock.phase!=Boarding)_ticket=[state[@"ticket"] mutableCopy];
    if(_clock.phase!=Boarding){
        _clock.start=[state[@"start"] doubleValue]?:_clock.deadline-_clock.duration;
        _clock.segment=[state[@"segment"] doubleValue]?:_clock.start;
        _clock.logged=[state[@"logged"] doubleValue];
    }
    if([Prefs integerForKey:@"from"]>=portCount())[Prefs setInteger:0 forKey:@"from"];
    if([Prefs integerForKey:@"to"]>=portCount())[Prefs setInteger:1 forKey:@"to"];
    [self rebuildPath];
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
        if(me->_active&&me->_clock.phase==Boarding)[me tick];
    }];
    _mode=MIN(3,MAX(0,[Prefs integerForKey:@"view"]));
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
    NSArray *names=@[@"观景",@"地图",@"卫星",@"夜图"];
    for(NSInteger j=0;j<4;j++){
        Glass *g=[Glass title:names[j] symbol:nil action:^{[w chooseMode:j];}];
        g.caption.font=font(14,UIFontWeightMedium);
        [modes addObject:g]; [self.view addSubview:g];
    }
    _modes=modes;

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
    _route=[Glass title:@"" symbol:nil action:^{
        Cockpit *me=w;if(!me)return;
        [me open:me->_clock.phase==Boarding?Route:me->_clock.phase==Arrived?Receipt:CheckIn];
    }];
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
    _filtered=[Glass title:@"本航线班次" symbol:@"list.bullet" action:^{[w open:RouteList];}];
    _direct=[Glass title:@"自主航程" symbol:@"clock" action:^{[w open:CheckIn];}];
    [self.view addSubview:_filtered];[self.view addSubview:_direct];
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
    [self demo:args];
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
    CGFloat bw=(width-24)/4;
    _filtered.frame=CGRectMake(x,presets,(width-9)*.49,line);
    _direct.frame=CGRectMake(CGRectGetMaxX(_filtered.frame)+9,presets,(width-9)*.51,line);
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

    CGFloat head=top+52;
    CGFloat size=compact?48:MIN(74,w*.18);
    _time.font=[UIFont monospacedDigitSystemFontOfSize:(_clock.phase!=Boarding&&_clock.phase!=Arrived?size*.85:size) weight:UIFontWeightLight];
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
        BOOL caption=_mode!=0;
        if(caption){
            _status.frame=CGRectMake(x,top+59,width,18);
            _status.font=font(12,UIFontWeightMedium);
        }
        CGFloat height=caption?82:62;
        scene=CGRectMake(0,top+height,w,MAX(1,my-top-height-14));
    }
    CGRect windowScene=scene;
    if(_wide&&windowScene.size.height>windowScene.size.width*1.39){
        windowScene.size.height=windowScene.size.width*1.39;
        windowScene.origin.y=CGRectGetMidY(scene)-windowScene.size.height*.5;
    }
    _window.layer.cornerRadius=24;_window.clipsToBounds=YES;
    _window.frame=windowScene;
    BOOL resized=!CGSizeEqualToSize(_map.bounds.size,scene.size);
    _map.frame=scene;
    if(_map&&!_map.hidden&&resized&&!_map.trackAircraft&&_lastFrom>=0&&_lastTo>=0){
        [_map showFrom:_lastFrom to:_lastTo radius:0];
        [_map progress:distanceFraction(_clock,now())];
    }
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
    BOOL maps=_mode!=0;
    if(maps&&!_map){
        _map=[[FlightMap alloc] initWithFrame:_window?_window.frame:self.view.bounds];
        _map.clipsToBounds=YES;_map.layer.cornerRadius=24;
        [self.view insertSubview:_map belowSubview:_expand];
    }
    if(maps){
        UIUserInterfaceStyle style=_mode==3?UIUserInterfaceStyleDark:_mode==1?UIUserInterfaceStyleLight:UIUserInterfaceStyleUnspecified;
        if(_map.overrideUserInterfaceStyle!=style||_map.routePath!=_path)_lastFrom=-1;
        _map.overrideUserInterfaceStyle=style;
        _map.mapType=_mode==2?MKMapTypeHybrid:MKMapTypeStandard;
        _map.routePath=_path;
        if(a!=_lastFrom||b!=_lastTo){[_map showFrom:a to:b radius:0];_lastFrom=a;_lastTo=b;}
    }
    _map.hidden=!maps;
    _status.hidden=_wide&&!maps;
    BOOL simple=[Prefs boolForKey:@"simple"]&&!_wide;
    BOOL tracking=_clock.phase==Flying||_clock.phase==Holding;
    _follow.hidden=!maps||!tracking;
    _follow.chosen=[Prefs boolForKey:@"follow"];
    _follow.accessibilityLabel=_follow.chosen?@"查看完整航线":@"跟随飞机";
    _follow.glyph.image=[UIImage systemImageNamed:_follow.chosen?@"point.topleft.down.to.point.bottomright.curvepath":@"location.fill"];
    [_follow refresh];
    _map.trackAircraft=tracking&&_follow.chosen;
    for(Glass *g in _modes)g.hidden=simple;
    _window.hidden=_weather.hidden=_mode!=0;
    _window.paused=_mode!=0||!_active||_overlay!=nil;
    for(NSInteger i=0;i<4;i++){_modes[i].chosen=_mode==i;[_modes[i] refresh];}
}
- (void)save {
    [Prefs setObject:@{@"phase":@(_clock.phase),@"duration":@(_clock.duration),@"end":@(_clock.deadline),@"held":@(_clock.held),@"ticket":_ticket?:@{},@"start":@(_clock.start),@"segment":@(_clock.segment),@"logged":@(_clock.logged),@"history":_history} forKey:@"state"];
}
- (void)primary {
    if(_clock.phase==Arrived){[self open:Receipt];return;}
    if(_clock.phase==Waiting||(_clock.phase==Flying&&[_ticket[@"scheduled"] boolValue])){
        [self open:CheckIn];return;
    }
    if([self checkArrival])return;
    BOOL beginning=_clock.phase==Boarding;
    if(beginning&&_page!=CheckIn){[self open:FlightList];return;}
    if(beginning)[self close];
    toggleFlight(&_clock,now());
    if(beginning&&_active)[self takeoff];
    else if(_clock.phase==Holding)[_calls stop];
    [self syncServices];[self save];notifications(_clock);[self update];
}
- (void)takeoff{
    [_calls departFor:airport([Prefs integerForKey:@"to"],YES)];
    [Cinematic playIn:self.view landing:NO completion:^{}];
}
- (void)reset {
    [_fetch cancel];_fetch=nil;_ticket=nil;_nearby=nil;_guideTime=0;
    _clock=(Clock){Boarding,60,0,0};[self rebuildPath];
    _selected=0;
    [_calls stop];[self syncServices];
    [Prefs removeObjectForKey:@"pendingArrival"];
    [self save];notifications(_clock);[self close];[self update];
}
- (BOOL)checkArrival {
    double t=now();
    if(depart(&_clock,t)){
        [self save];[self close];
        if(t<_clock.deadline){
            if(_active&&t-_clock.start<30)[self takeoff];
            [self syncServices];notifications(_clock);[self update];return YES;
        }
    }
    if(!land(&_clock,t))return NO;
    _selected=0;
    [_fetch cancel];_fetch=nil;
    NSDictionary *r=[self itinerary];
    [self syncServices];
    [_history insertObject:r atIndex:0];
    [self save];[self close];notifications(_clock);
    if(_wide)[self expand];else [self update];
    if(_active){
        if([Prefs boolForKey:@"haptic"])[[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
        __weak Cockpit *weak=self;
        [_calls arriveAt:airport([Prefs integerForKey:@"to"],YES)];
        [Cinematic playIn:self.view landing:YES completion:^{[weak open:Receipt];}];
    }else [Prefs setBool:YES forKey:@"pendingArrival"];
    return YES;
}
- (void)tick {
    if([self checkArrival])return;
    double time=now(),left=secondsLeft(_clock,time);
    _time.text=format(ceil(left));
    BOOL ready=_clock.phase==Boarding,waiting=_clock.phase==Waiting;
    if(ready){
        _time.text=airportTime(NSDate.date,_left.text,@"HH:mm");
        _status.text=[NSString stringWithFormat:@"%@ · 当地时间   /   %@",_from.text,airportTime(NSDate.date,_left.text,@"MM 月 dd 日")];
    }else if(waiting){
        _time.text=format(ceil(MAX(0,_clock.start-time)));
        _status.text=[NSString stringWithFormat:@"%@  ·  距计划出发%@",_ticket[@"number"],_mode==0?@"":[@"  ·  " stringByAppendingString:[self traceLabel]]];
        _waiting.text=[NSString stringWithFormat:@"已值机    ·    距出发 %@",_time.text];
        _eta.text=[NSString stringWithFormat:@"%@  %@  ·  %@ 出发\n航程 %@",_ticket[@"airline"],_ticket[@"number"],airportTime(_ticket[@"start"],_left.text,@"MM/dd HH:mm"),elapsedLabel(_clock.duration)];
    }else if(_clock.phase==Flying){
        double elapsed=_clock.duration-left;
        NSString *stage=elapsed<MIN(90.,_clock.duration*.045)?@"滑行与起飞":left<MIN(420.,_clock.duration*.1)?@"进近与降落":@"巡航";
        _status.text=[NSString stringWithFormat:@"%@  %@  ·  %@",_ticket[@"number"]?:@"",stage,[self traceLabel]];
    }
    double f=1-left/_clock.duration;
    double displacement=distanceFraction(_clock,time);
    CLLocationCoordinate2D here=[_path point:displacement];
    if(_mode==0&&_active)[_window observe:here];
    if(_mode!=0){
        [_map progress:displacement];
        if(_clock.phase==Flying&&time-_guideTime>6){_nearby=cityContext(here);_guideTime=time;}
        if(_clock.phase==Flying&&_nearby){_eta.text=_nearby;_eta.font=font(12,UIFontWeightMedium);}
        if(ready)_status.text=[NSString stringWithFormat:@"%@ 当地时间   ·   %@",_from.text,[self traceLabel]];
    }
    _track.fraction=(ready||waiting)?.5:f;
    _note.text=ready?[NSString stringWithFormat:@"选航线 · %.0f km",distanceKm([Prefs integerForKey:@"from"],[Prefs integerForKey:@"to"])]:waiting?@"已办理值机":[NSString stringWithFormat:@"%.0f%%  ·  %@",floor(f*100),elapsedLabel(_clock.duration)];
}
- (void)activate {
    _active=YES;
    if(_clock.phase==Waiting||_clock.phase==Flying)[self findTrace];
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

    [self save];
}
- (void)update {
    BOOL ready=_clock.phase==Boarding, flying=_clock.phase==Flying, done=_clock.phase==Arrived;
    NSInteger from=[Prefs integerForKey:@"from"],to=[Prefs integerForKey:@"to"];
    [self sceneFrom:from to:to];
    _left.text=airport(from,NO); _right.text=airport(to,NO);
    _from.text=airport(from,YES); _to.text=airport(to,YES);
    _route.accessibilityLabel=routeName(from,to);
    _task.userInteractionEnabled=ready;
    _route.accessibilityHint=ready?@"选择出发和到达机场":@"查看本次登机牌";
    _task.accessibilityTraits=ready?UIAccessibilityTraitButton:UIAccessibilityTraitStaticText;
    _task.caption.text=_task.accessibilityLabel=[Prefs stringForKey:@"task"];
    [_task setNeedsLayout];
    BOOL waiting=_clock.phase==Waiting,scheduled=[_ticket[@"scheduled"] boolValue];
    _status.text=done?@"已抵达目的地":@"航程已暂停";
    NSString *start=ready?[NSString stringWithFormat:@"查看 %@ 出发航班",_left.text]:done?@"查看抵达记录":waiting||scheduled?@"查看登机牌":flying?@"暂停专注":@"继续专注";
    _start.caption.text=_start.accessibilityLabel=start;
    NSString *icon=ready?@"airplane.departure":(done||waiting||scheduled)?@"ticket":flying?@"pause.fill":@"play.fill";
    _start.glyph.image=[UIImage systemImageNamed:icon];[_start refresh];
    _stop.hidden=ready||done;
    _stop.accessibilityLabel=waiting?@"取消候机":@"结束本次飞行";
    _filtered.hidden=_direct.hidden=!ready||_wide;
    _filtered.caption.text=_filtered.accessibilityLabel=[NSString stringWithFormat:@"飞往 %@ 的班次",_right.text];[_filtered setNeedsLayout];
    _direct.caption.text=_direct.accessibilityLabel=[NSString stringWithFormat:@"自主 · %@",elapsedLabel(_clock.duration)];
    [_direct setNeedsLayout];
    _eta.hidden=ready||_wide;_eta.font=font(15,UIFontWeightMedium);
    NSDateFormatter *local=[NSDateFormatter new];local.dateFormat=@"HH:mm";
    local.timeZone=airportZone(airport(to,NO));
    NSString *time=[local stringFromDate:[NSDate dateWithTimeIntervalSince1970:_clock.deadline]];
    _eta.text=done ? @"航程已完成，记录已保存" : flying ? [NSString stringWithFormat:@"预计当地时间 %@ 抵达%@",time,_to.text] : @"计时与环境音已暂停";
    if(flying&&[Prefs boolForKey:@"lockActive"])_eta.text=[@"应用锁开启   ·   " stringByAppendingString:_eta.text];
    _music.chosen=([Prefs integerForKey:@"sound"]>0); [_music refresh];

    UIApplication.sharedApplication.idleTimerDisabled=flying&&[Prefs boolForKey:@"awake"];
    if(flying) [_audio play:[Prefs integerForKey:@"sound"]]; else if(!_preview) [_audio stop];
    [_pulse invalidate]; _pulse=nil;
    if (flying||waiting||ready) {
        __weak Cockpit *w=self;
        _pulse=[NSTimer timerWithTimeInterval:ready?1.:.5 repeats:YES block:^(NSTimer *timer){ [w tick]; }];
        [NSRunLoop.mainRunLoop addTimer:_pulse forMode:NSRunLoopCommonModes];
    }
    [self tick];
    [self.view setNeedsLayout];
}
- (void)close {
    if (_preview && _clock.phase!=Flying) [_audio stop];
    _preview=NO;
    _window.paused=!_active||_mode!=0;
    _waiting=nil;[_overlay removeFromSuperview]; _overlay=nil; _sheet=nil; _field=nil; _page=None;
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,nil);
}
- (void)open:(Page)page {

    if(page==Receipt)_selected=0;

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
    s.value=[Prefs floatForKey:key];
    __weak Cockpit *w=self;
    void (^changed)(float)=^(float v) {
        Cockpit *me=w; if(!me) return;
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
    NSArray *titles=@[@"",@"玻璃与偏好",@"机舱环境音",@"出发航班",@"选择航线",@"本次专注",@"飞行记录",@"提前结束？",@"顺利抵达",@"飞行纪念",@"航程详情",@"本航线班次",@"登机牌",@"乘机名",@"飞行护照"];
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
            BOOL waiting=_clock.phase==Waiting,freeStart=_clock.phase==Boarding;
            _waiting=[self row:waiting?@"已值机":freeStart?@"自主航程 · 时长按距离估算":@"已出发" height:28 size:16];
            _waiting.textAlignment=NSTextAlignmentCenter;
            BoardingPass *paper=[[BoardingPass alloc] initWithRecord:[self itinerary] width:_width tear:nil];
            paper.frame=CGRectOffset(paper.frame,0,_y);[_sheet addSubview:paper];_y+=paper.bounds.size.height+13;
            [self button:freeStart?@"开始专注":waiting?@"返回候机":@"返回航程" icon:freeStart?@"airplane.departure":@"checkmark" on:NO tap:^{
                if(freeStart)[w primary];else [w close];
            }];
            if(waiting)[self hint:@"已保存登机牌。计划出发时自动开始计时，候机时间不计入专注。起飞前可在首页取消。"];
            if(_ticket[@"scheduled"])[self hint:[NSString stringWithFormat:@"%@ · 两地均按机场当地时间显示。值机仅用于专注，不会向航司提交信息。",_ticket[@"source"]?:@"FlightsFrom 计划时刻"]];
            else [self hint:@"本航程按巡航速度及起降余量估算时长，未关联航司班次。"];
            if(waiting||freeStart)[self button:@"设置乘机名" icon:@"person" on:NO tap:^{[w open:Passenger];}];
            if([_ticket[@"scheduled"] boolValue]){
                NSString *url=[NSString stringWithFormat:@"https://www.flightsfrom.com/%@/departures?departureDate=%@",_ticket[@"a"],_ticket[@"day"]];
                if([_ticket[@"source"] isEqual:@"FlightStats"])url=alternateURL(_ticket[@"a"],_ticket[@"day"],[_ticket[@"local"] integerValue]);
                [self button:@"查看公开时刻表" icon:@"arrow.up.right" on:NO tap:^{
                    [UIApplication.sharedApplication openURL:[NSURL URLWithString:url] options:@{} completionHandler:nil];
                }];
            }
            break;
        }
        case Passenger:{
            _field=[[UITextField alloc] initWithFrame:CGRectMake(0,_y,_width,52)];
            _field.text=[Prefs stringForKey:@"passenger"];
            _field.placeholder=@"可留空";
            _field.textColor=Foreground;_field.backgroundColor=ink(.085);_field.layer.cornerRadius=14;
            _field.leftView=[[UIView alloc] initWithFrame:CGRectMake(0,0,14,44)];_field.leftViewMode=UITextFieldViewModeAlways;
            _field.returnKeyType=UIReturnKeyDone;_field.delegate=self;_field.clearButtonMode=UITextFieldViewModeWhileEditing;
            [_sheet addSubview:_field];_y+=65;
            [self button:@"保存乘机名" icon:@"checkmark" on:NO tap:^{[w saveTask];}];
            [self hint:@"姓名只用于本机纪念票。可以填写昵称，也可以留空。"];
            break;
        }
        case FlightList:
        case RouteList:{
            CGRect area=_sheet.bounds;area.size.height-=self.view.safeAreaInsets.bottom+8;
            Departures *board=[[Departures alloc] initWithFrame:area origin:_left.text destination:page==RouteList?_right.text:nil choose:^(NSDictionary *flight){[w reserve:flight];}];
            _sheet.scrollEnabled=NO;[_sheet addSubview:board];break;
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
            [self option:@"简洁模式 · 隐藏视角栏" key:@"simple"];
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
            [self option:@"左侧舷窗" key:@"leftSeat"];
            [self option:@"在线天气" key:@"weather"];
            [self hint:@"Open-Meteo 提供当前天气模型数据。仅发送虚拟航段的粗略经纬度。日夜由航段位置和当前时间计算。"];
            [self option:@"旧版通用起降短片" key:@"legacyClips"];
            [self option:@"兼容视频 · 1080p" key:@"hd"];
            [self hint:@"地图按航班号查询 FlightRoutes 历史记录。实线代表历史采样段，虚线代表起降及缺失部分的估算。跟随时会自动拉近查看起降。旧版短片使用通用机场，默认关闭。"];
            [self hint:@"航班列表按出发地当地时间读取 FlightsFrom、FlightStats 或离线节选的计划时刻，不含临时变动。自主航程按每小时 850 公里加起降余量估算。"];
            [self option:@"飞行时保持亮屏" key:@"awake"];
            [self option:@"出发和到达提醒" key:@"notify"];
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
        case Route: {
            CGRect area=_sheet.bounds;
            area.size.height-=self.view.safeAreaInsets.bottom+8;
            Planner *planner=[[Planner alloc] initWithFrame:area minutes:60 done:^(NSInteger a,NSInteger b){
                [Prefs setInteger:a forKey:@"from"]; [Prefs setInteger:b forKey:@"to"];
                [w rebuildPath];[w close];[w update];
            }];
            _sheet.scrollEnabled=NO;
            [_sheet addSubview:planner];break;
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
            [self hint:_clock.phase==Waiting?@"取消本次候机，计划出发和到达提醒将同时取消。":@"提前结束将取消本次航程，不计入专注记录。"];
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
                [self hint:[NSString stringWithFormat:@"%@   ·   专注 %@",r[@"task"],sec>=3600?elapsedLabel(sec):[NSString stringWithFormat:@"%ld 分 %ld 秒",(long)sec/60,(long)sec%60]]];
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
    if(_page==Passenger){
        if(task.length>28)task=[task substringWithRange:[task rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,28)]];
        [Prefs setObject:task forKey:@"passenger"];_ticket[@"passenger"]=task;
        [self save];[self open:CheckIn];return;
    }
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
