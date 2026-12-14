#import "Passport.h"

static UILabel *entry(UIView *view,CGRect rect,NSString *text,CGFloat size,BOOL mono){
    UILabel *l=[[UILabel alloc] initWithFrame:rect];
    l.textColor=Foreground;
    l.font=mono?[UIFont monospacedSystemFontOfSize:size weight:UIFontWeightBold]:font(size,UIFontWeightSemibold);
    l.text=text;l.minimumScaleFactor=.58;l.adjustsFontSizeToFitWidth=YES;
    [view addSubview:l];return l;
}
@implementation Passport
- (instancetype)initWithHistory:(NSArray<NSDictionary *> *)records width:(CGFloat)w{
    if(!(self=[super initWithFrame:CGRectMake(0,0,w,360)]))return nil;
    NSMutableOrderedSet *visited=[NSMutableOrderedSet orderedSet];
    NSMutableSet *regions=[NSMutableSet set];
    NSMutableDictionary *counts=[NSMutableDictionary dictionary],*dates=[NSMutableDictionary dictionary];
    double km=0;
    for(NSDictionary *r in records){
        km+=[r[@"km"] doubleValue];
        for(NSString *key in @[@"a",@"b"]){
            NSString *code=r[key];
            NSInteger i=airportIndex(code);
            if(i==NSNotFound)continue;
            [visited addObject:code];[regions addObject:countryAt(i)];
            counts[code]=@([counts[code] integerValue]+1);
            dates[code]=r[@"date"];
        }
    }
    entry(self,CGRectMake(0,0,w,17),@"C L O U D F L I G H T     /     PASSPORT",11,YES).textColor=ink(.56);
    entry(self,CGRectMake(0,23,w,44),[NSString stringWithFormat:@"%.0f km",km],34,YES);
    entry(self,CGRectMake(0,71,w,24),[NSString stringWithFormat:@"%lu 段航程    ·    %lu 座机场    ·    %lu 个国家和地区",(unsigned long)records.count,(unsigned long)visited.count,(unsigned long)regions.count],15,NO);
    FlightMap *map=[[FlightMap alloc] initWithFrame:CGRectMake(0,115,w,209)];
    map.layer.cornerRadius=22;map.clipsToBounds=YES;
    [self addSubview:map];[map showHistory:records];
    CGFloat y=346;
    entry(self,CGRectMake(0,y,w,24),@"机场印章",19,NO);y+=37;
    if(!visited.count){
        entry(self,CGRectMake(0,y,w,28),@"完成航程即可收集出发地和目的地的印章。",14,NO);
        y+=34;
    }
    NSInteger j=0;
    NSDateFormatter *fmt=[NSDateFormatter new];fmt.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];fmt.dateFormat=@"dd MMM yyyy";
    for(NSString *code in visited){
        CGFloat width=(w-14)/2;
        UIView *stamp=[[UIView alloc] initWithFrame:CGRectMake((j%2)*(width+14),y+117*(j/2),width,103)];
        UIColor *tone=[UIColor systemTealColor];
        if(j%3==1)tone=UIColor.systemIndigoColor;
        if(j%3==2)tone=UIColor.systemOrangeColor;
        stamp.layer.cornerRadius=23;stamp.layer.borderWidth=1.75;stamp.layer.borderColor=tone.CGColor;
        UIView *inner=[[UIView alloc] initWithFrame:CGRectInset(stamp.bounds,4,4)];
        inner.layer.cornerRadius=19;inner.layer.borderWidth=.6;inner.layer.borderColor=tone.CGColor;
        [stamp addSubview:inner];
        NSString *title=[NSString stringWithFormat:@"%@  ·  %@ 次",airport(airportIndex(code),YES),counts[code]];
        UILabel *a=entry(stamp,CGRectMake(9,9,width-18,20),title,12,NO);
        UILabel *b=entry(stamp,CGRectMake(9,30,width-18,41),code,32,YES);
        fmt.timeZone=airportZone(code);
        UILabel *c=entry(stamp,CGRectMake(9,72,width-18,19),[[fmt stringFromDate:dates[code]] uppercaseString],11,YES);
        for(UILabel *l in @[a,b,c]){l.textColor=tone;l.textAlignment=NSTextAlignmentCenter;}
        stamp.transform=CGAffineTransformMakeRotation(j%2?.021:-.022);
        [self addSubview:stamp];j++;
    }
    self.frame=CGRectMake(0,0,w,y+117*((j+1)/2));return self;
}
@end
