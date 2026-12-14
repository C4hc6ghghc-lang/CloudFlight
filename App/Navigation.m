#import "Navigation.h"

typedef struct {double lat,lon,cosLat,sinLat;} Location;
static Location *coordinates;
static NSArray<NSArray<NSString *> *> *ports(void) {
    static NSArray *data;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        NSString *path=[NSBundle.mainBundle pathForResource:@"Airports" ofType:@"tsv"];
        NSString *text=[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
        NSMutableArray *out=[NSMutableArray array];
        [text enumerateLinesUsingBlock:^(NSString *line,BOOL *stop){
            NSArray *p=[line componentsSeparatedByString:@"\t"];
            if (p.count>=10) [out addObject:p];
        }];
        coordinates=calloc(out.count,sizeof(Location));
        NSInteger i=0;
        for(NSArray *p in out){
            double lat=[p[4] doubleValue],lon=[p[5] doubleValue];
            coordinates[i++]=(Location){lat,lon,cos(lat*M_PI/180),sin(lat*M_PI/180)};
        }
        data=out;
    });
    return data;
}
NSInteger portCount(void){return ports().count;}
NSString *airport(NSInteger i, BOOL city){return ports()[i][city?1:0];}
CLLocationCoordinate2D position(NSInteger i){
    ports();return CLLocationCoordinate2DMake(coordinates[i].lat,coordinates[i].lon);
}
static double angle(NSInteger a,NSInteger b){
    Location u=coordinates[a],v=coordinates[b];
    double k=u.sinLat*v.sinLat+u.cosLat*v.cosLat*cos((u.lon-v.lon)*M_PI/180);
    return acos(fmin(1,fmax(-1,k)));
}
double distanceKm(NSInteger a,NSInteger b){ports();return angle(a,b)*6371.0088;}
double radiusKm(NSInteger minutes){
    return minutes*850./60;
}
CLLocationCoordinate2D waypoint(NSInteger a, NSInteger b, double f){
    if(f<=0)return position(a);
    if(f>=1)return position(b);
    ports();
    double d=angle(a,b);
    if(d<1e-8)return position(a);
    Location u=coordinates[a],v=coordinates[b];
    double l1=u.lon*M_PI/180,l2=v.lon*M_PI/180;
    double bearing=atan2(sin(l2-l1)*v.cosLat,u.cosLat*v.sinLat-u.sinLat*v.cosLat*cos(l2-l1));
    double y=u.sinLat*cos(f*d)+u.cosLat*sin(f*d)*cos(bearing);
    double lon=l1+atan2(sin(bearing)*sin(f*d)*u.cosLat,cos(f*d)-u.sinLat*y);
    return CLLocationCoordinate2DMake(asin(fmin(1,fmax(-1,y)))*180/M_PI,remainder(lon*180/M_PI,360));
}

NSString *countryAt(NSInteger i){return ports()[i][3];}
NSInteger airportIndex(NSString *code){
    static NSDictionary *table;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        NSMutableDictionary *dict=[NSMutableDictionary dictionary];
        NSInteger i=0;
        for(NSArray *r in ports()){
            if(!dict[r[0]])dict[r[0]]=@(i);
            i++;
        }
        table=dict;
    });
    if(!code||!table[code])return NSNotFound;
    return [table[code] integerValue];
}
NSTimeZone *airportZone(NSString *code){
    static NSArray *zones;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        NSString *path=[NSBundle.mainBundle pathForResource:@"Zones" ofType:@"txt"];
        zones=[[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] componentsSeparatedByString:@"\n"];
    });
    NSInteger i=airportIndex(code);
    if(i<(NSInteger)zones.count)return [NSTimeZone timeZoneWithName:zones[i]]?:NSTimeZone.localTimeZone;
    return NSTimeZone.localTimeZone;
}
NSString *cityContext(CLLocationCoordinate2D pt){
    double best=INFINITY,lat=pt.latitude*M_PI/180;
    NSInteger found=0,i=0;
    for(NSArray *row in ports()){
        if([row[6] intValue]<=1){
            Location v=coordinates[i];
            double d=acos(fmax(-1,fmin(1,sin(lat)*v.sinLat+cos(lat)*v.cosLat*cos((pt.longitude-v.lon)*M_PI/180))))*6371;
            if(d<best){best=d;found=i;}
        }
        ++i;
    }
    NSDictionary *guide=@{@"PVG":@"长江入海口南侧，东海与冲积平原相接。",@"SHA":@"上海的黄浦江在吴淞口汇入长江。",@"HND":@"羽田位于东京湾西侧，跑道延伸到海上。",@"NRT":@"成田位于千叶县，向东是太平洋。",@"HKG":@"大屿山以北，岛屿散布在珠江口。",@"SIN":@"樟宜位于新加坡岛东端。",@"PEK":@"北京北面和西面分别是燕山与太行山。",@"KIX":@"这座机场坐落在大阪湾的人工岛上。",@"CJU":@"济州岛中心是火山形成的汉拿山。",@"ICN":@"永宗岛面向黄海，海岸遍布潮间带。",@"SFO":@"旧金山湾西侧，半岛另一边是太平洋。",@"DXB":@"沙漠与海湾交界，沿岸可见人工岛群。",@"TPE":@"台湾海峡东岸，向内陆是桃园台地。",@"HGH":@"杭州湾西端，钱塘江在这里入海。",@"LHR":@"伦敦西郊，泰晤士河从南侧流过。",@"JFK":@"纽约皇后区南侧，紧邻牙买加湾。",@"SYD":@"南侧跑道伸入植物学湾。",@"CDG":@"巴黎东北部，塞纳河横贯巴黎市区。"};
    NSString *code=airport(found,NO);
    NSString *country=[NSLocale.currentLocale localizedStringForCountryCode:countryAt(found)]?:countryAt(found);
    return [NSString stringWithFormat:@"%@  ·  距 %@ %.0f km\n%@",airport(found,YES),code,best,guide[code]?:[NSString stringWithFormat:@"%@  ·  %@",country,ports()[found][2]]];
}

@interface AlternateAirport : MKPointAnnotation
@property(nonatomic) NSInteger index;
@end
@implementation AlternateAirport
@end
@interface FlightMap ()
@property(nonatomic,copy) void (^selectAirport)(NSInteger);
@end
@implementation FlightMap {
    MKPointAnnotation *_plane;
    NSArray<MKGeodesicPolyline *> *_travelled;
    NSInteger _a,_b;
    double _last,_followed,_angle;
    AirPath *_visible;
}
- (void)showFrom:(NSInteger)a to:(NSInteger)b radius:(double)radius {
    _a=a;_b=b;_last=-1;_followed=-1;
    self.delegate=self;
    _visible=_routePath?:[[AirPath alloc] initFrom:a to:b samples:nil];
    self.rotateEnabled=NO;self.pitchEnabled=NO;self.showsCompass=NO;
    [self removeAnnotations:self.annotations];
    [self removeOverlays:self.overlays];
    CLLocationCoordinate2D p[2]={position(a),position(b)};
    if(radius>0){
        MKCircle *ring=[MKCircle circleWithCenterCoordinate:p[0] radius:1000*radius];
        [self addOverlay:ring];
        [self setRegion:MKCoordinateRegionMakeWithDistance(p[0],MIN(18000000,radius*2350),MIN(18000000,radius*2350)) animated:NO];
    }else{
        // Unwrap longitude across the date line before fitting the whole route.
        MKMapRect box=MKMapRectNull;
        double previous=MKMapPointForCoordinate([_visible point:0]).x;
        for(int index=0;index<=96;index++){
            CLLocationCoordinate2D c=[_visible point:index/96.];
            c.latitude=fmax(-84.,fmin(84.,c.latitude));
            MKMapPoint p=MKMapPointForCoordinate(c);
            p.x=previous+remainder(p.x-previous,MKMapSizeWorld.width);
            previous=p.x;
            box=MKMapRectUnion(box,MKMapRectMake(p.x,p.y,1,1));
        }
        double edge=MIN(47.,self.bounds.size.width*.12);
        if(self.bounds.size.height>100&&self.bounds.size.width>100)
            [self setVisibleMapRect:MKMapRectInset(box,-1500,-1500) edgePadding:UIEdgeInsetsMake(edge+12,edge,edge,edge) animated:NO];
    }
    BOOL within=radius==0||distanceKm(a,b)<=radius;
    if(within)[self addOverlays:[_visible linesThrough:1 travelled:NO]];
    for(int i=0;i<(within?2:1);i++){
        MKPointAnnotation *pin=[MKPointAnnotation new];
        pin.coordinate=p[i];pin.title=airport(i?b:a,NO);[self addAnnotation:pin];
    }
    _plane=[MKPointAnnotation new];_plane.coordinate=p[0];_plane.title=@"航班";
    if(radius==0)[self addAnnotation:_plane];
}
- (void)markAlternates:(NSArray<NSNumber *> *)indices radius:(double)radius{
    // Keep the major fields in each part of the ring. Search still includes every field.
    NSMutableArray<AlternateAirport *> *points=[NSMutableArray array];
    for(NSNumber *n in indices){
        NSInteger i=n.integerValue;
        if(i==_b || distanceKm(_a,i)<radius*.12 || distanceKm(_b,i)<radius*.11)continue;
        BOOL crowded=NO;
        for(AlternateAirport *pin in points){
            if(distanceKm(pin.index,i)<radius*.2){crowded=YES;break;}
        }
        if(crowded)continue;
        AlternateAirport *pin=[AlternateAirport new];
        pin.coordinate=position(i);pin.index=i;pin.title=airport(i,NO);
        [points addObject:pin];
        if(points.count>=32)break;
    }
    [self addAnnotations:points];
}
- (void)mapView:(MKMapView *)map didSelectAnnotationView:(MKAnnotationView *)view{
    if([view.annotation isKindOfClass:AlternateAirport.class]){
        NSInteger i=((AlternateAirport *)view.annotation).index;
        __weak FlightMap *weak=self;
        dispatch_async(dispatch_get_main_queue(),^{if(weak.selectAirport)weak.selectAirport(i);});
    }
}
- (void)setTrackAircraft:(BOOL)enabled{
    if(_trackAircraft==enabled)return;
    _trackAircraft=enabled;_followed=-1;_last=-1;
    if(!enabled&&_plane)[self showFrom:_a to:_b radius:0];
}
- (void)progress:(double)p{
    if(!_plane || p==_last)return;
    _plane.coordinate=[_visible point:p];
    CLLocationCoordinate2D start=[_visible point:MAX(0,p-.0001)],next=[_visible point:MIN(1,p+.0001)];
    double dx=remainder(next.longitude-start.longitude,360)*cos(start.latitude*M_PI/180);
    _angle=atan2(start.latitude-next.latitude,dx);
    [[self viewForAnnotation:_plane] viewWithTag:31].transform=CGAffineTransformMakeRotation(_angle);
    if(_trackAircraft&&(fabs(_followed-p)*_visible.length>.24||p>=1)){
        double range=MAX(6000,MIN(650000,6500+_visible.length*320*pow(sin(M_PI*p),1.7)));
        [self setRegion:MKCoordinateRegionMakeWithDistance(_plane.coordinate,range,range) animated:_followed>=0&&!UIAccessibilityIsReduceMotionEnabled()];
        _followed=p;
    }
    if(_last>=0&&fabs(_last-p)*_visible.length<.3&&p<1)return;
    _last=p;
    if(_travelled){[self removeOverlays:_travelled];_travelled=nil;}
    if(p>0){
        _travelled=[_visible linesThrough:p travelled:YES];
        [self addOverlays:_travelled];
    }
}
- (MKOverlayRenderer *)mapView:(MKMapView *)m rendererForOverlay:(id<MKOverlay>)o{
    if([o isKindOfClass:MKCircle.class]){
        MKCircleRenderer *r=[[MKCircleRenderer alloc] initWithCircle:(MKCircle *)o];
        r.strokeColor=rgb(0x75DDFF,.92);r.fillColor=rgb(0x50C9FF,.11);r.lineWidth=1.7;return r;
    }
    MKPolylineRenderer *r=[[MKPolylineRenderer alloc] initWithPolyline:(MKPolyline *)o];
    BOOL flown=[[(MKShape *)o subtitle] isEqualToString:@"flown"];
    r.lineWidth=flown?3.:1.9;
    BOOL dark=m.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark||m.mapType!=MKMapTypeStandard;
    r.strokeColor=flown?(dark?rgb(0x63E5FF,1):rgb(0x006BAA,1)):(dark?White:rgb(0x17273A,1));
    if([[(MKShape *)o title] isEqualToString:@"estimate"])r.lineDashPattern=@[@5,@4];
    return r;
}
- (MKAnnotationView *)mapView:(MKMapView *)m viewForAnnotation:(id<MKAnnotation>)pin{
    MKAnnotationView *v=[[MKAnnotationView alloc] initWithAnnotation:pin reuseIdentifier:nil];
    if([pin isKindOfClass:AlternateAirport.class]){
        v.frame=CGRectMake(0,0,20,20);
        UIView *point=[[UIView alloc] initWithFrame:CGRectMake(6,6,8,8)];
        point.backgroundColor=rgb(0x7ADAF6,1);
        point.layer.cornerRadius=4;point.layer.borderColor=rgb(0x113045,1).CGColor;
        point.layer.borderWidth=1;point.userInteractionEnabled=NO;
        v.accessibilityLabel=airport(((AlternateAirport *)pin).index,YES);
        v.accessibilityTraits=UIAccessibilityTraitButton;
        [v addSubview:point];v.displayPriority=MKFeatureDisplayPriorityDefaultLow;
        v.collisionMode=MKAnnotationViewCollisionModeCircle;
    }else if(pin==_plane){
        v.frame=CGRectMake(0,0,26,26);
        BOOL dark=m.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark||m.mapType!=MKMapTypeStandard;
        UIImageView *glyph=[[UIImageView alloc] initWithFrame:v.bounds];glyph.tag=31;
        glyph.contentMode=UIViewContentModeScaleAspectFit;
        glyph.image=[[UIImage systemImageNamed:@"airplane" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightMedium]] imageWithTintColor:dark?White:rgb(0x09354D,1) renderingMode:UIImageRenderingModeAlwaysOriginal];
        glyph.transform=CGAffineTransformMakeRotation(_angle);[v addSubview:glyph];
        v.layer.shadowColor=(dark?UIColor.blackColor:White).CGColor;
        v.layer.shadowOpacity=1;v.layer.shadowRadius=2.5;v.layer.shadowOffset=CGSizeZero;
        v.zPriority=MKAnnotationViewZPriorityMax;
    }else{
        UILabel *l=[[UILabel alloc] initWithFrame:CGRectMake(0,0,56,23)];
        l.text=pin.title;l.textColor=White;l.font=font(12,UIFontWeightBold);l.textAlignment=NSTextAlignmentCenter;
        l.backgroundColor=rgb(0x05121E,.9);l.layer.cornerRadius=10;l.clipsToBounds=YES;
        l.adjustsFontSizeToFitWidth=YES;
        v.frame=l.bounds;[v addSubview:l];v.centerOffset=CGPointMake(0,-18);
    }
    return v;
}
@end

@interface Planner ()<UITableViewDataSource,UITableViewDelegate,UITextFieldDelegate>
@end
@implementation Planner {
    NSInteger _origin,_dest;
    BOOL _pickDest,_inRange;
    double _radius;
    FlightMap *_map;
    Glass *_from,*_to,*_filter;
    UILabel *_info;
    UITextField *_query;
    UITableView *_list;
    NSMutableArray<NSNumber *> *_matches;
    void (^_done)(NSInteger,NSInteger);
    CGFloat _mapHeight;
}
- (instancetype)initWithFrame:(CGRect)frame minutes:(NSInteger)minutes done:(void (^)(NSInteger,NSInteger))done {
    if(!(self=[super initWithFrame:frame]))return nil;
    _origin=[Prefs integerForKey:@"from"];_dest=[Prefs integerForKey:@"to"];_pickDest=_inRange=YES;
    _radius=radiusKm(minutes); _done=[done copy];
    _map=[[FlightMap alloc] initWithFrame:CGRectZero];
    _map.layer.cornerRadius=22; _map.clipsToBounds=YES;
    _map.mapType=[Prefs integerForKey:@"view"]==2?MKMapTypeHybrid:MKMapTypeStandard;
    if([Prefs integerForKey:@"view"]==3)_map.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    [self addSubview:_map];
    __weak Planner *w=self;
    _map.selectAirport=^(NSInteger i){[w chooseAirport:i];};
    _from=[Glass title:@"" symbol:nil action:^{[w pick:NO];}];
    _to=[Glass title:@"" symbol:nil action:^{[w pick:YES];}];
    _filter=[Glass title:@"" symbol:nil action:^{[w filter];}];
    _filter.caption.font=font(13,UIFontWeightMedium);
    Glass *hours=[Glass title:@"1 小时圈" symbol:nil action:^{}];hours.tag=121;hours.showsMenuAsPrimaryAction=YES;
    hours.caption.font=font(13,UIFontWeightMedium);
    NSMutableArray *options=[NSMutableArray array];
    for(NSNumber *num in @[@1,@2,@3,@4,@6,@8,@12,@16]){
        NSString *title=[NSString stringWithFormat:@"%@ 小时圈",num];
        UIAction *item=[UIAction actionWithTitle:title image:nil identifier:nil handler:^(UIAction *u){
            Planner *me=w;if(!me)return;
            me->_radius=radiusKm(num.integerValue*60);me->_inRange=me->_pickDest=YES;
            me->_query.text=@"";
            Glass *g=(Glass *)[me viewWithTag:121];g.caption.text=g.accessibilityLabel=title;[g setNeedsLayout];[me reload];
        }];[options addObject:item];
    }
    hours.menu=[UIMenu menuWithChildren:options];[self addSubview:hours];
    for(Glass *g in @[_from,_to,_filter])[self addSubview:g];
    _info=[UILabel new];_info.font=font(12,UIFontWeightMedium);_info.textColor=ink(.77);
    _info.adjustsFontSizeToFitWidth=YES;[self addSubview:_info];
    _query=[UITextField new]; _query.delegate=self;
    _query.attributedPlaceholder=[[NSAttributedString alloc] initWithString:@"城市或机场代码" attributes:@{NSForegroundColorAttributeName:ink(.64)}];
    _query.font=font(14,UIFontWeightRegular); _query.textColor=Foreground;
    _query.leftView=[[UIView alloc] initWithFrame:CGRectMake(0,0,9,10)];_query.leftViewMode=UITextFieldViewModeAlways;
    _query.clearButtonMode=UITextFieldViewModeWhileEditing;_query.backgroundColor=ink(.07);
    _query.layer.cornerRadius=17; _query.returnKeyType=UIReturnKeySearch;
    _query.autocorrectionType=UITextAutocorrectionTypeNo;
    [_query addTarget:self action:@selector(changed) forControlEvents:UIControlEventEditingChanged];[self addSubview:_query];
    _list=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _list.backgroundColor=UIColor.clearColor;_list.dataSource=self;_list.delegate=self;
    _list.rowHeight=61;_list.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    [self addSubview:_list];
    Glass *confirm=[Glass title:@"选定航线" symbol:@"checkmark" action:^{[w confirm];}];
    confirm.accent=YES; [confirm refresh];confirm.tag=120;[self addSubview:confirm];
    [self setNeedsLayout];[self layoutIfNeeded];[self reload];return self;
}
- (void)layoutSubviews{
    [super layoutSubviews];
    CGFloat width=self.bounds.size.width,h=self.bounds.size.height;
    BOOL typing=_query.isFirstResponder;
    _mapHeight=typing?0:MIN(218,h*.31);
    _map.hidden=typing;
    _map.frame=CGRectMake(0,0,width,MAX(_mapHeight,1));
    CGFloat y=_mapHeight+8;
    _from.frame=CGRectMake(0,y,(width-8)/2,44);_to.frame=CGRectMake((width+8)/2,y,(width-8)/2,44);
    _info.frame=CGRectMake(2,y+46,width-4,28);
    _filter.frame=CGRectMake(width-73,y+78,73,44);
    [self viewWithTag:121].frame=CGRectMake(width-159,y+78,81,44);
    _query.frame=CGRectMake(0,y+78,width-164,44);
    _list.frame=CGRectMake(0,y+130,width,MAX(30,h-y-193));
    _list.contentInset=UIEdgeInsetsMake(0,0,typing?MAX(330,h*.56):0,0);
    [self viewWithTag:120].frame=CGRectMake(0,h-55,width,52);
}
- (void)confirm{_done(_origin,_dest);}
- (void)pick:(BOOL)dest{
    _pickDest=dest;_query.text=@"";_inRange=dest;[self reload];
}
- (void)filter{
    if(!_pickDest){[self pick:YES];return;}
    _inRange=!_inRange;_query.text=@"";[self reload];
}
- (void)reload{
    BOOL circle=_pickDest&&_inRange;
    [_map showFrom:_origin to:_dest radius:circle?_radius:0];
    _from.caption.text=_from.accessibilityLabel=[@"出发  " stringByAppendingString:airport(_origin,NO)];
    _to.caption.text=_to.accessibilityLabel=[@"到达  " stringByAppendingString:airport(_dest,NO)];
    _from.chosen=!_pickDest;_to.chosen=_pickDest;[_from refresh];[_to refresh];
    [self changed];
    if(circle)[_map markAlternates:_matches radius:_radius];
}
- (void)changed{
    NSString *q=[_query.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString;
    BOOL ring=_pickDest&&_inRange&&!q.length;
    _filter.caption.text=_filter.accessibilityLabel=ring?@"圈内 ✓":@"全球";
    _filter.chosen=ring; [_filter refresh];
    _matches=[NSMutableArray array];
    NSInteger i=0,exact=-1;
    for(NSArray<NSString *> *a in ports()){
        NSInteger index=i++;
        if(index==(_pickDest?_origin:_dest))continue;
        if(ring&&distanceKm(_origin,index)>_radius)continue;
        if(q.length){
            if([a[0] caseInsensitiveCompare:q]==NSOrderedSame || [a[7] caseInsensitiveCompare:q]==NSOrderedSame){exact=index;continue;}
            BOOL found=NO;
            for(int j=0;j<10;j++){
                if(j>=4&&j<=6)continue;
                if([a[j] rangeOfString:q options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound){found=YES;break;}
            }
            if(!found)continue;
        }
        [_matches addObject:@(index)];
    }
    if(exact>=0)[_matches insertObject:@(exact) atIndex:0];
    _info.text=[NSString stringWithFormat:@"半径 %.0f km   ·   航线 %.0f km   ·   %@ %lu 座",_radius,distanceKm(_origin,_dest),ring?@"圈内":@"匹配",(unsigned long)_matches.count];
    [_list reloadData];_list.contentOffset=CGPointZero;
}
- (void)textFieldDidBeginEditing:(UITextField *)t{[self setNeedsLayout];}
- (void)textFieldDidEndEditing:(UITextField *)t{[self setNeedsLayout];}
- (BOOL)textFieldShouldReturn:(UITextField *)t{[t resignFirstResponder];return YES;}
- (NSInteger)tableView:(UITableView *)v numberOfRowsInSection:(NSInteger)s{return _matches.count;}
- (UITableViewCell *)tableView:(UITableView *)v cellForRowAtIndexPath:(NSIndexPath *)ip{
    UITableViewCell *c=[v dequeueReusableCellWithIdentifier:@"port"]?:[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"port"];
    NSInteger i=_matches[ip.row].integerValue;
    NSArray *a=ports()[i];
    c.textLabel.text=[NSString stringWithFormat:@"%@   %@   ·  %.0f km",a[0],a[1],distanceKm(i,_pickDest?_origin:_dest)];
    c.textLabel.font=font(15,UIFontWeightSemibold);c.textLabel.adjustsFontSizeToFitWidth=YES;
    c.detailTextLabel.text=[NSString stringWithFormat:@"%@   %@",a[3],a[2]];
    c.detailTextLabel.textColor=ink(.61);c.textLabel.textColor=Foreground;
    c.accessoryType=i==(_pickDest?_dest:_origin)?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;
    c.backgroundColor=UIColor.clearColor;
    return c;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)ip{
    [self chooseAirport:_matches[ip.row].integerValue];
}
- (void)chooseAirport:(NSInteger)i{
    [_query resignFirstResponder];
    if(_pickDest){_dest=i;_inRange=distanceKm(_origin,i)<=_radius;}else{_origin=i;_pickDest=YES;_inRange=YES;}
    _query.text=@"";[self reload];
}
@end

@implementation FlightMap (Footprints)
- (void)showHistory:(NSArray<NSDictionary *> *)history{
    self.delegate=self;
    self.pitchEnabled=NO;
    self.rotateEnabled=NO;
    NSMutableSet *pins=[NSMutableSet set],*routes=[NSMutableSet set];
    for(NSDictionary *r in history){
        NSInteger a=airportIndex(r[@"a"]),b=airportIndex(r[@"b"]);
        if(a==NSNotFound||b==NSNotFound)continue;
        NSString *key=[NSString stringWithFormat:@"%ld/%ld",(long)a,(long)b];
        if([routes containsObject:key])continue;
        [routes addObject:key];
        AirPath *route=[[AirPath alloc] initFrom:a to:b samples:r[@"samples"]];
        [self addOverlays:[route linesThrough:1 travelled:NO]];
        for(NSNumber *n in @[@(a),@(b)]){
            if([pins containsObject:n])continue;
            [pins addObject:n];
            MKPointAnnotation *pin=[MKPointAnnotation new];
            pin.coordinate=position(n.integerValue);pin.title=airport(n.integerValue,NO);
            [self addAnnotation:pin];
        }
    }
    if(pins.count)[self showAnnotations:self.annotations animated:NO];
    else [self setVisibleMapRect:MKMapRectWorld animated:NO];
}
@end
