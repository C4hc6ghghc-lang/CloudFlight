#import "Schedule.h"
#if TARGET_OS_SIMULATOR
#import "../Tests/Rows.h"
#endif

static NSDateFormatter *formatter(NSString *pattern,NSTimeZone *zone){
    NSDateFormatter *f=[NSDateFormatter new];
    f.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    f.timeZone=zone;f.dateFormat=pattern;return f;
}
NSString *airportTime(NSDate *date,NSString *code,NSString *format){
    if(!date)return @"—";
    return [formatter(format,airportZone(code)) stringFromDate:date];
}
static NSArray *matches(NSString *s,NSString *rule){
    NSRegularExpression *re=[NSRegularExpression regularExpressionWithPattern:rule options:0 error:nil];
    return [re matchesInString:s options:0 range:NSMakeRange(0,s.length)];
}
static NSString *part(NSString *s,NSTextCheckingResult *hit,int n){return [s substringWithRange:[hit rangeAtIndex:n]];}
static NSInteger wallMinute(NSString *time){
    if(time.length!=5||!matches(time,@"^([01][0-9]|2[0-3]):[0-5][0-9]$").count)return -1;
    return time.integerValue*60+[time substringFromIndex:3].integerValue;
}
static NSDictionary *carrierNames(void){
    static NSDictionary *names;static dispatch_once_t once;
    dispatch_once(&once,^{names=@{@"MU":@"中国东方航空",@"CA":@"中国国际航空",@"CZ":@"中国南方航空",@"HO":@"吉祥航空",@"9C":@"春秋航空",@"FM":@"上海航空",@"HU":@"海南航空",@"ZH":@"深圳航空",@"MF":@"厦门航空",@"3U":@"四川航空",@"CX":@"国泰航空",@"TG":@"泰国航空",@"BR":@"长荣航空",@"CI":@"中华航空",@"JL":@"日本航空",@"NH":@"全日空",@"SQ":@"新加坡航空",@"KE":@"大韩航空",@"OZ":@"韩亚航空",@"BA":@"英国航空",@"DL":@"达美航空",@"UA":@"美联航",@"AA":@"美国航空",@"AF":@"法国航空",@"LH":@"汉莎航空",@"EK":@"阿联酋航空",@"QR":@"卡塔尔航空"};});
    return names;
}
static NSString *stringValue(id value){
    return [value isKindOfClass:NSString.class]?value:@"";
}
static NSDictionary *rowValue(NSString *a,NSString *b,NSString *num,NSString *company,NSString *day,
                              NSString *start,NSString *arrival,NSDate *dep,NSString *source){
    NSInteger dest=airportIndex(b),o=airportIndex(a);
    if(dest==NSNotFound||o==NSNotFound||dest==o||!dep||wallMinute(arrival)<0||wallMinute(start)<0||
        !matches(num,@"^[A-Z0-9]{2}[0-9]{1,5}[A-Z]?$").count)return nil;
    if(![airportTime(dep,a,@"yyyy-MM-dd HH:mm") isEqual:[NSString stringWithFormat:@"%@ %@",day,start]])return nil;
    NSTimeZone *zone=airportZone(b);
    NSInteger off=[zone secondsFromGMTForDate:[dep dateByAddingTimeInterval:estimatedMinutes(o,dest)*60]]/60;
    NSInteger mins=(wallMinute(arrival)-off-(NSInteger)floor(dep.timeIntervalSince1970/60)%1440+4320)%1440;
    NSDate *end=[dep dateByAddingTimeInterval:mins*60];
    if(mins<5||distanceKm(o,dest)>mins*21+80||![airportTime(end,b,@"HH:mm") isEqual:arrival])return nil;
    NSString *code=[num substringToIndex:2];
    NSString *airline=carrierNames()[code]?:company;
    return @{@"a":a,@"b":b,@"carrier":code,@"airline":airline.length?airline:code,@"number":num,@"start":dep,@"date":end,@"minutes":@(mins),@"scheduled":@YES,@"day":day,@"local":start,@"arrival":arrival,@"source":source};
}
NSArray *datedExamples(NSString *origin,NSString *day){
    static NSArray *lines;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        NSString *data=[NSString stringWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"Examples" ofType:@"tsv"] encoding:NSUTF8StringEncoding error:nil];
        lines=[data componentsSeparatedByString:@"\n"];
    });
    NSString *key=[NSString stringWithFormat:@"%@\t%@\t",day,origin];
    NSMutableArray *out=[NSMutableArray array];
    NSDateFormatter *local=formatter(@"yyyy-MM-dd HH:mm",airportZone(origin));
    for(NSString *line in lines){
        if(![line hasPrefix:key])continue;
        NSArray *f=[line componentsSeparatedByString:@"\t"];
        if(f.count!=9)continue;
        NSDate *dep=[local dateFromString:[NSString stringWithFormat:@"%@ %@",day,f[4]]];
        NSDictionary *r=rowValue(origin,f[2],f[3],f[8],day,f[4],f[5],dep,@"离线节选");
        if(r)[out addObject:r];
    }
    return [out sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"start" ascending:YES]]];
}
static NSDictionary *objectValue(id value){return [value isKindOfClass:NSDictionary.class]?value:@{};}
NSString *alternateURL(NSString *origin,NSString *day,NSInteger slot){
    NSArray *p=[day componentsSeparatedByString:@"-"];
    if(p.count!=3)return nil;
    return [NSString stringWithFormat:@"https://www.flightstats.com/v2/flight-tracker/departures/%@?year=%@&month=%@&date=%@&hour=%ld",origin,p[0],p[1],p[2],(long)slot/6*6];
}
NSArray *parseAlternative(NSString *html,NSString *origin,NSString *day){
    if(!html.length)return @[];
    NSRange start=[html rangeOfString:@"__NEXT_DATA__ = "];
    if(start.location==NSNotFound)return @[];
    NSRange end=[html rangeOfString:@";__NEXT_" options:0 range:NSMakeRange(NSMaxRange(start),html.length-NSMaxRange(start))];
    if(end.location==NSNotFound)return @[];
    NSString *data=[html substringWithRange:NSMakeRange(NSMaxRange(start),end.location-NSMaxRange(start))];
    NSDictionary *part=objectValue([NSJSONSerialization JSONObjectWithData:[data dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil]);
    for(NSString *key in @[@"props",@"initialState",@"flightTracker",@"route"])part=objectValue(part[key]);
    NSDictionary *header=objectValue(part[@"header"]);
    if(![origin isEqual:objectValue(header[@"departureAirport"])[@"iata"]]||![part[@"flights"] isKindOfClass:NSArray.class])return @[];
    NSISO8601DateFormatter *iso=[NSISO8601DateFormatter new];
    iso.formatOptions=NSISO8601DateFormatWithInternetDateTime|NSISO8601DateFormatWithFractionalSeconds;
    NSMutableArray *out=[NSMutableArray array];
    for(id record in part[@"flights"]){
        NSDictionary *r=objectValue(record),*carrier=objectValue(r[@"carrier"]);
        NSString *name=stringValue(carrier[@"name"]);
        if([stringValue(r[@"operatedBy"]) length]||[r[@"isCodeshare"] isEqual:@YES]||
           [name localizedCaseInsensitiveContainsString:@"cargo"]||[name localizedCaseInsensitiveContainsString:@"freight"])continue;
        NSString *code=stringValue(carrier[@"fs"]);
        NSString *num=[code stringByAppendingString:stringValue(carrier[@"flightNumber"])];
        if(code.length!=2||!name.length)continue;
        NSDate *dep=[iso dateFromString:stringValue(r[@"sortTime"])];
        NSDictionary *flight=rowValue(origin,stringValue(objectValue(r[@"airport"])[@"fs"]),num,name,day,
            stringValue(objectValue(r[@"departureTime"])[@"time24"]),stringValue(objectValue(r[@"arrivalTime"])[@"time24"]),dep,@"FlightStats");
        if(flight)[out addObject:flight];
    }
    return out;
}
NSDictionary *exampleTrack(NSDictionary *f){
    NSData *bytes=[NSData dataWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"Examples" ofType:@"json"]];
    if(!bytes)return nil;
    for(NSDictionary *r in [NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil]){
        if([r[@"a"] isEqual:f[@"a"]]&&[r[@"b"] isEqual:f[@"b"]]&&[r[@"number"] isEqual:f[@"number"]]&&[r[@"trackDay"] compare:f[@"day"]]==NSOrderedAscending)
            return @{@"samples":r[@"samples"],@"trackDay":r[@"trackDay"]};
    }
    return nil;
}

NSArray *parseBoard(NSString *html,NSString *origin,NSString *day){
    // Accept only dated public departure rows. Never carry a pattern over to a different day.
    if(!html.length||!matches(origin,@"^[A-Z0-9]{3}$").count||!matches(day,@"^[0-9]{4}-[0-9]{2}-[0-9]{2}$").count)return @[];
    NSMutableDictionary *names=[carrierNames() mutableCopy];
    for(NSTextCheckingResult *m in matches(html,@" d-al=\"([A-Z0-9]{2})\"[^>]*>([^<]{1,90})</div>")){
        NSString *code=part(html,m,1);
        NSString *name=[[part(html,m,2) componentsSeparatedByString:@" ("] firstObject];
        if(!names[code])names[code]=[name stringByReplacingOccurrencesOfString:@"&amp;" withString:@"&"];
    }
    NSString *prefix=[NSString stringWithFormat:@"/%@/departures#/%@/",origin,day];
    NSDateFormatter *utc=formatter(@"yyyy-MM-dd",[NSTimeZone timeZoneForSecondsFromGMT:0]);
    NSDate *zero=[utc dateFromString:day];if(!zero)return @[];
    NSTimeZone *zone=airportZone(origin);
    NSMutableArray *result=[NSMutableArray array];NSMutableSet *keys=[NSMutableSet set];
    for(NSTextCheckingResult *m in matches(html,@"<a\\s+class=\"map-left-dep-item\"[^>]{1,1200}>")){
        NSString *row=part(html,m,0);
        if(![row containsString:prefix])continue;
        NSMutableDictionary *attrs=[NSMutableDictionary dictionary];
        for(NSTextCheckingResult *item in matches(row,@"([a-z-]+)=\"([^\"]*)\""))attrs[part(row,item,1)]=part(row,item,2);
        NSString *to=attrs[@"data-airport-iata"],*code=attrs[@"data-airline-code"],*link=attrs[@"href"];
        NSArray *fields=[attrs[@"aria-label"] componentsSeparatedByString:@", "];
        if(fields.count<3||![link hasPrefix:prefix]||![to isEqualToString:fields[2]]||[to isEqualToString:origin]||airportIndex(to)==NSNotFound)continue;
        NSString *number=fields[1],*start=fields[0],*end=attrs[@"data-arrival-time"];
        if(code.length!=2||![number hasPrefix:code]||![link.lastPathComponent isEqualToString:number]||!matches(number,@"^[A-Z0-9]{2}[0-9]{1,5}[A-Z]?$").count)continue;
        NSInteger h=wallMinute(start),k=wallMinute(end);
        if(h<0||k<0||!attrs[@"data-departure-offset"]||!attrs[@"data-arrival-offset"])continue;
        NSInteger off=[attrs[@"data-departure-offset"] integerValue],other=[attrs[@"data-arrival-offset"] integerValue];
        if(labs(off)>840||labs(other)>840)continue;
        NSInteger mins=(k-other-h+off+4320)%1440;
        NSDate *dep=[zero dateByAddingTimeInterval:(h-off)*60],*arr=[dep dateByAddingTimeInterval:mins*60];
        if(mins<5||[zone secondsFromGMTForDate:dep]!=off*60||[airportZone(to) secondsFromGMTForDate:arr]!=other*60)continue;
        if(distanceKm(airportIndex(origin),airportIndex(to))>mins*21+80)continue;
        NSString *key=[number stringByAppendingString:start];if([keys containsObject:key])continue;[keys addObject:key];
        [result addObject:@{@"a":origin,@"b":to,@"carrier":code,@"airline":names[code]?:code,@"number":number,@"start":dep,@"date":arr,@"minutes":@(mins),@"scheduled":@YES,@"day":day,@"local":start,@"arrival":end}];
    }
    [result sortUsingComparator:^NSComparisonResult(NSDictionary *x,NSDictionary *y){return [x[@"start"] compare:y[@"start"]];}];
    return result;
}
static double separation(CLLocationCoordinate2D a,CLLocationCoordinate2D b){
    return [[[CLLocation alloc] initWithLatitude:a.latitude longitude:a.longitude] distanceFromLocation:[[CLLocation alloc] initWithLatitude:b.latitude longitude:b.longitude]]/1000.;
}
NSDictionary *parseRoute(NSString *html,NSDictionary *flight){
    if(!html.length)return nil;
    NSRange marker=[html rangeOfString:@"let routes = ["];
    if(marker.location==NSNotFound)return nil;
    NSUInteger begin=NSMaxRange(marker)-1;
    NSRange close=[html rangeOfString:@"];" options:0 range:NSMakeRange(begin,html.length-begin)];
    if(close.location==NSNotFound)return nil;
    NSData *encoded=[[html substringWithRange:NSMakeRange(begin,close.location-begin+1)] dataUsingEncoding:NSUTF8StringEncoding];
    NSArray *routes=[NSJSONSerialization JSONObjectWithData:encoded options:0 error:nil];
    if(![routes isKindOfClass:NSArray.class])return nil;
    NSInteger a=airportIndex(flight[@"a"]),b=airportIndex(flight[@"b"]);
    if(a==NSNotFound||b==NSNotFound)return nil;
    double distance=distanceKm(a,b);
    NSDictionary *chosen=nil;double best=INFINITY;
    for(NSDictionary *r in routes){
        if(![r isKindOfClass:NSDictionary.class]||![flight[@"a"] isEqual:r[@"iata_from"]]||![flight[@"b"] isEqual:r[@"iata_to"]]||![flight[@"number"] isEqual:r[@"flight"]])continue;
        NSString *day=r[@"flight_date"],*s=r[@"path_data"];
        if(![day isKindOfClass:NSString.class]||![s isKindOfClass:NSString.class]||!matches(day,@"^[0-9]{4}-[0-9]{2}-[0-9]{2}$").count||[day compare:flight[@"day"]]!=NSOrderedAscending)continue;

        NSArray *data=[NSJSONSerialization JSONObjectWithData:[s dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
        if(![data isKindOfClass:NSArray.class]||data.count<4||data.count>8000)continue;
        NSMutableArray *samples=[NSMutableArray array];
        CLLocationCoordinate2D prev=position(a);double total=0,maxGap=0;
        for(NSDictionary *v in data){
            if(![v isKindOfClass:NSDictionary.class]||![v[@"latitude"] isKindOfClass:NSNumber.class]||![v[@"longitude"] isKindOfClass:NSNumber.class])continue;
            CLLocationCoordinate2D p=CLLocationCoordinate2DMake([v[@"latitude"] doubleValue],remainder([v[@"longitude"] doubleValue],360));
            if(!CLLocationCoordinate2DIsValid(p))continue;
            double gap=separation(p,prev);
            if(gap<MAX(.4,distance/750.))continue;
            total+=gap;maxGap=MAX(maxGap,gap);
            [samples addObject:@[@(p.latitude),@(p.longitude)]];
            prev=p;
        }
        double finish=separation(prev,position(b));
        if(samples.count<4||total+finish>1.7*distance+120||MAX(maxGap,finish)>MAX(75.,distance*.37))continue;
        // Prefer continuous coverage. Break ties by date, never mix two paths.
        double loss=MAX(maxGap,finish);
        if(loss>best || (loss==best && chosen && [day compare:chosen[@"trackDay"]]!=NSOrderedDescending))continue;
        chosen=@{@"samples":samples,@"trackDay":day};best=loss;
    }
    return chosen;
}
static NSURLSessionDataTask *page(NSString *url,void (^completion)(NSString *)){
    NSMutableURLRequest *req=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:url] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:10];
    req.HTTPShouldHandleCookies=NO;
    NSURLSessionDataTask *job=[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
        if(error.code==NSURLErrorCancelled)return;
        NSString *body=nil;
        if(!error&&[(NSHTTPURLResponse *)response statusCode]==200&&data.length<16000000)
            body=[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        completion(body);
    }];
    [job resume];return job;
}
NSURLSessionDataTask *loadPath(NSDictionary *flight,void (^done)(NSDictionary *)){
    return page([NSString stringWithFormat:@"https://www.flightroutes.com/%@-%@",flight[@"a"],flight[@"b"]],^(NSString *s){
        NSDictionary *route=parseRoute(s,flight)?:exampleTrack(flight);
        dispatch_async(dispatch_get_main_queue(),^{done(route);});
    });
}

@implementation Departures {
    NSString *_a,*_b,*_day,*_code,*_source;
    NSArray *_departures,*_shown;
    NSURLSessionDataTask *_work;
    NSCalendar *_calendar;
    UIDatePicker *_date;
    Glass *_hour,*_airline,*_scope,*_next,*_retry;
    UILabel *_status,*_title;
    UITextField *_search;
    UITableView *_table;
    void (^_pick)(NSDictionary *);
    BOOL _filtered,_fallback;
    NSInteger _slotGroup;
    NSInteger _slot;
    NSDate *_suggestion;
    NSUInteger _serial;
    NSTimer *_timer;
}
- (void)dealloc{[_work cancel];[_timer invalidate];}
- (instancetype)initWithFrame:(CGRect)frame origin:(NSString *)origin destination:(NSString *)dest choose:(void (^)(NSDictionary *))choose{
    if(!(self=[super initWithFrame:frame]))return nil;
    _a=origin;_b=dest?:airport([Prefs integerForKey:@"to"],NO);_filtered=dest!=nil;_pick=[choose copy];
    _calendar=[[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    _calendar.timeZone=airportZone(_a);
    _slot=[_calendar component:NSCalendarUnitHour fromDate:NSDate.date];
    CGFloat w=frame.size.width;
    __weak Departures *weak=self;
    _date=[[UIDatePicker alloc] initWithFrame:CGRectMake(0,0,w*.58,44)];
    _date.locale=[NSLocale localeWithLocaleIdentifier:@"zh_CN"];
    _date.timeZone=_calendar.timeZone;
    _date.datePickerMode=UIDatePickerModeDate;_date.preferredDatePickerStyle=UIDatePickerStyleCompact;
    _date.minimumDate=[_calendar startOfDayForDate:NSDate.date];
    _date.maximumDate=[_calendar dateByAddingUnit:NSCalendarUnitDay value:7 toDate:NSDate.date options:0];
    [_date addTarget:self action:@selector(reload) forControlEvents:UIControlEventValueChanged];[self addSubview:_date];
    _title=[[UILabel alloc] initWithFrame:CGRectMake(3,0,w-6,25)];_title.font=font(15,UIFontWeightSemibold);
    _title.text=[NSString stringWithFormat:@"%@   %@ · 出发地当地时间",_a,airport(airportIndex(_a),YES)];
    _title.textColor=Foreground;_title.adjustsFontSizeToFitWidth=YES;[self addSubview:_title];
    _date.frame=CGRectMake(0,30,w*.56,44);
    _hour=[Glass title:@"" symbol:@"clock" action:^{}];_hour.showsMenuAsPrimaryAction=YES;
    _hour.frame=CGRectMake(w*.55,28,w*.45,44);
    NSMutableArray *hours=[NSMutableArray array];
    for(NSInteger h=0;h<24;h++){
        NSString *value=[NSString stringWithFormat:@"%02ld:00 – %02ld:59",(long)h,(long)h];
        [hours addObject:[UIAction actionWithTitle:value image:nil identifier:nil handler:^(UIAction *action){
            Departures *me=weak;if(!me)return;me->_slot=h;[me filter];
        }]];
    }
    _hour.menu=[UIMenu menuWithChildren:hours];
    _scope=[Glass title:@"" symbol:@"airplane" action:^{
        Departures *me=weak;if(!me)return;me->_filtered=!me->_filtered;[me filter];
    }];
    _scope.frame=CGRectMake(0,83,(w-8)/2,44);
    _airline=[Glass title:@"全部航司" symbol:@"chevron.down" action:^{}];_airline.showsMenuAsPrimaryAction=YES;
    _airline.frame=CGRectMake((w+8)/2,83,(w-8)/2,44);
    _search=[[UITextField alloc] initWithFrame:CGRectMake(0,137,w-53,43)];
    _search.leftView=[[UIView alloc] initWithFrame:CGRectMake(0,0,13,30)];_search.leftViewMode=UITextFieldViewModeAlways;
    _search.placeholder=@"航班号、航司或目的地";_search.delegate=self;
    _search.textColor=Foreground;_search.layer.cornerRadius=16;_search.backgroundColor=ink(.075);
    _search.clearButtonMode=UITextFieldViewModeWhileEditing;_search.returnKeyType=UIReturnKeySearch;
    [_search addTarget:self action:@selector(filter) forControlEvents:UIControlEventEditingChanged];
    _retry=[Glass title:@"" symbol:@"arrow.clockwise" action:^{[weak reload];}];
    _retry.frame=CGRectMake(w-44,136,44,44);_retry.accessibilityLabel=@"刷新时刻表";
    _status=[[UILabel alloc] initWithFrame:CGRectMake(3,183,w-6,47)];
    _status.numberOfLines=2;_status.font=font(12,UIFontWeightMedium);_status.textColor=ink(.78);
    _status.adjustsFontSizeToFitWidth=YES;
    _next=[Glass title:@"" symbol:@"clock.arrow.circlepath" action:^{[weak later];}];
    _next.frame=CGRectMake(0,237,w,48);
    _table=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.dataSource=self;_table.delegate=self;_table.rowHeight=77;
    _table.backgroundColor=UIColor.clearColor;_table.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    for(UIView *v in @[_hour,_scope,_airline,_search,_retry,_status,_table,_next])[self addSubview:v];
    _timer=[NSTimer scheduledTimerWithTimeInterval:20 repeats:YES block:^(NSTimer *timer){
        if(!weak){[timer invalidate];return;}[weak filter];
    }];
    [self reload];return self;
}
- (void)set:(Glass *)b text:(NSString *)text{
    b.caption.text=text;b.accessibilityLabel=text;[b setNeedsLayout];
}
- (void)reload{
    [_work cancel];NSUInteger serial=++_serial;
    _fallback=NO;
    _day=airportTime(_date.date,_a,@"yyyy-MM-dd");
    _slot=MAX(_slot,[_calendar isDateInToday:_date.date]?[_calendar component:NSCalendarUnitHour fromDate:NSDate.date]:0);
    _departures=datedExamples(_a,_day);
    _source=_departures.count?@"离线节选 · 正在更新":@"正在读取 FlightsFrom 公布的离港时刻…";
    [self filter];
    NSString *origin=_a,*day=_day;
    if(!matches(origin,@"^[A-Z0-9]{3}$").count){
        _source=@"该机场没有可查询的三字码。可返回首页按航程专注。";[self filter];return;
    }
#if TARGET_OS_SIMULATOR
    if([NSProcessInfo.processInfo.arguments containsObject:@"-demoSchedule"]){
        [self demoBoard];return;
    }
#endif
    NSString *url=[NSString stringWithFormat:@"https://www.flightsfrom.com/%@/departures?departureDate=%@",origin,day];
    NSString *folder=NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES).firstObject;
    NSString *path=[folder stringByAppendingPathComponent:[NSString stringWithFormat:@"departures-%@-%@.plist",origin,day]];
    __weak Departures *weak=self;
    _work=page(url,^(NSString *body){
        NSArray *rows=parseBoard(body,origin,day);
        BOOL cached=NO;
        if(rows.count)[rows writeToFile:path atomically:YES];
        else {rows=[NSArray arrayWithContentsOfFile:path];cached=rows.count>0;}
        dispatch_async(dispatch_get_main_queue(),^{
            Departures *me=weak;if(!me||serial!=me->_serial)return;
            if(!rows.count){[me secondary];return;}
            me->_departures=rows;
            me->_source=cached?@"FlightsFrom · 当日缓存":rows.count?@"FlightsFrom · 计划时刻":@"未取得当天时刻表。请刷新、另选日期或返回首页按航程专注。";
            [me menus];[me filter];
        });
    });
}
- (void)secondary {
    [_work cancel];NSUInteger serial=++_serial;
    NSString *day=_day,*origin=_a;
    _fallback=YES;_slotGroup=_slot/6;
    _departures=datedExamples(origin,day);
    _source=_departures.count?@"离线节选 · 正在核对":@"正在读取 FlightStats 公开时刻…";
    [self filter];
    __weak Departures *weak=self;
    _work=page(alternateURL(_a,day,_slot),^(NSString *body){
        NSArray *extra=parseAlternative(body,origin,day);
        dispatch_async(dispatch_get_main_queue(),^{
            Departures *me=weak;if(!me||serial!=me->_serial)return;
            NSMutableDictionary *unique=[NSMutableDictionary dictionary];
            for(NSDictionary *f in [me->_departures arrayByAddingObjectsFromArray:extra]){
                NSString *key=[f[@"number"] stringByAppendingString:f[@"b"]];
                unique[key]=f;
            }
            me->_departures=[unique.allValues sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"start" ascending:YES]]];
            me->_source=extra.count?@"备用时刻 · 部分班次":me->_departures.count?@"离线节选 · 部分班次":@"暂无可验证的班次。可换时段、日期或返回首页按航程专注。";
            [me menus];[me filter];
        });
    });
}
- (void)menus{
    NSMutableDictionary *airlines=[NSMutableDictionary dictionary];
    for(NSDictionary *f in _departures)airlines[f[@"carrier"]]=f[@"airline"];
    if(!_code||!airlines[_code])_code=@"";
    NSMutableArray *items=[NSMutableArray array];
    __weak Departures *w=self;
    NSArray *list=[@[@""] arrayByAddingObjectsFromArray:[airlines.allKeys sortedArrayUsingSelector:@selector(compare:)]];
    for(NSString *code in list){
        NSString *name=code.length?[NSString stringWithFormat:@"%@  %@",code,airlines[code]]:@"全部航司";
        UIAction *item=[UIAction actionWithTitle:name image:nil identifier:nil handler:^(UIAction *action){
            Departures *me=w;if(!me)return;me->_code=code;[me menus];[me filter];
        }];
        if([_code isEqualToString:code])item.state=UIMenuElementStateOn;
        [items addObject:item];
    }
    _airline.menu=[UIMenu menuWithChildren:items];[self set:_airline text:airlines[_code]?:@"全部航司"];
}
- (void)filter{
    if(_fallback&&_slot/6!=_slotGroup){[self secondary];return;}
    [self set:_hour text:[NSString stringWithFormat:@"%02ld 时  ⌄",(long)_slot]];
    [self set:_scope text:_filtered?[NSString stringWithFormat:@"仅到 %@  ✓",_b]:@"全部目的地"];
    _suggestion=nil;NSDate *now=NSDate.date;
#if TARGET_OS_SIMULATOR
    if([NSProcessInfo.processInfo.arguments containsObject:@"-demoSchedule"])
        now=[formatter(@"yyyy-MM-dd HH:mm",_calendar.timeZone) dateFromString:@"2026-12-14 17:08"];
#endif
    NSMutableArray *out=[NSMutableArray array];
    NSString *search=[_search.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    for(NSDictionary *f in _departures){
        if((_filtered&&![_b isEqual:f[@"b"]])||(_code.length&&![_code isEqual:f[@"carrier"]])||[f[@"start"] compare:now]!=NSOrderedDescending)continue;
        if(search.length){
            NSString *v=[NSString stringWithFormat:@"%@ %@ %@ %@",f[@"number"],f[@"airline"],f[@"b"],airport(airportIndex(f[@"b"]),YES)];
            if(![v localizedCaseInsensitiveContainsString:search])continue;
        }
        NSInteger hour=[f[@"local"] integerValue];
        if(hour==_slot)[out addObject:f];
        else if(hour>_slot&&!_suggestion)_suggestion=f[@"start"];
    }
    _shown=out;
    _status.text=!_departures.count?_source:[NSString stringWithFormat:@"%@  ·  %ld 班\n%@",_source,(long)out.count,out.count?@"出发 → 抵达均为当地时间。轻点航班提前值机。":@"本时段没有匹配的待飞航班。可换时间或放宽筛选。"];
    _next.hidden=out.count||!_departures.count;
    if(!_next.hidden)[self set:_next text:_suggestion?[NSString stringWithFormat:@"查看下一班 · %@",airportTime(_suggestion,_a,@"HH:mm")]:@"查看次日班次"];
    _table.frame=CGRectMake(0,230,self.bounds.size.width,MAX(60,self.bounds.size.height-230));_table.hidden=!out.count;
    [_table reloadData];
}
- (void)later{
    if(_suggestion){_slot=[_calendar component:NSCalendarUnitHour fromDate:_suggestion];[self filter];return;}
    NSDate *next=[_calendar dateByAddingUnit:NSCalendarUnitDay value:1 toDate:_date.date options:0];
    if([next compare:_date.maximumDate]==NSOrderedDescending){_status.text=@"已到可选日期范围末尾，请用上方日期控件选择。";return;}
    _date.date=next;_slot=0;[self reload];
}
- (BOOL)textFieldShouldReturn:(UITextField *)field{[field resignFirstResponder];return YES;}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)s{return _shown.count;}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)ip{
    UITableViewCell *cell=[table dequeueReusableCellWithIdentifier:@"flight"]?:[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"flight"];
    NSDictionary *f=_shown[ip.row];
    cell.textLabel.font=font(16,UIFontWeightSemibold);cell.textLabel.adjustsFontSizeToFitWidth=YES;
    cell.textLabel.text=[NSString stringWithFormat:@"%@  →  %@    %@  %@",f[@"local"],f[@"arrival"],f[@"b"],airport(airportIndex(f[@"b"]),YES)];
    cell.detailTextLabel.font=font(13,UIFontWeightMedium);cell.detailTextLabel.textColor=ink(.72);
    cell.detailTextLabel.adjustsFontSizeToFitWidth=YES;
    cell.detailTextLabel.text=[NSString stringWithFormat:@"%@   %@   ·   %@",f[@"number"],f[@"airline"],elapsedLabel([f[@"minutes"] integerValue]*60)];
    cell.backgroundColor=UIColor.clearColor;cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)index{
    [table deselectRowAtIndexPath:index animated:YES];
    NSDictionary *f=_shown[index.row];
    if([f[@"start"] timeIntervalSinceNow]<=0){[self filter];return;}
    _pick(f);
}
#if TARGET_OS_SIMULATOR
#include "../Tests/Board.inc"
#endif
@end
