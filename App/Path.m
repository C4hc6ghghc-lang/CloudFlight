#import "Path.h"
#import "Navigation.h"
typedef CLLocationCoordinate2D Coord;
static Coord coord(double lat,double lon){return CLLocationCoordinate2DMake(lat,remainder(lon,360));}
static double radians(double degrees){return degrees*M_PI/180.;}
static double km(Coord a,Coord b){
    double u=sin(radians(a.latitude-b.latitude)*.5),v=sin(radians(a.longitude-b.longitude)*.5);
    return 12742.0176*asin(sqrt(fmin(1,u*u+v*v*cos(radians(a.latitude))*cos(radians(b.latitude)))));
}
static double bearing(Coord a,Coord b){
    double p=radians(a.latitude),q=radians(b.latitude),l=radians(b.longitude-a.longitude);
    return atan2(sin(l)*cos(q),cos(p)*sin(q)-sin(p)*cos(q)*cos(l));
}
static Coord step(Coord a,double heading,double distance){
    double p=radians(a.latitude),d=distance/6371.0088;
    double q=asin(fmax(-1,fmin(1,sin(p)*cos(d)+cos(p)*sin(d)*cos(heading))));
    double l=atan2(sin(heading)*sin(d)*cos(p),cos(d)-sin(p)*sin(q));
    return coord(q*180/M_PI,a.longitude+l*180/M_PI);
}
static Coord between(Coord a,Coord b,double t){return step(a,bearing(a,b),km(a,b)*t);}
static NSDictionary *runways(void){
    static NSDictionary *list;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        NSString *text=[NSString stringWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"Runways" ofType:@"tsv"] encoding:NSUTF8StringEncoding error:nil];
        NSMutableDictionary *out=[NSMutableDictionary dictionary];
        [text enumerateLinesUsingBlock:^(NSString *line,BOOL *stop){
            NSArray *p=[line componentsSeparatedByString:@"\t"];
            if(p.count<6)return;
            if(!out[p[0]])out[p[0]]=[NSMutableArray array];
            [out[p[0]] addObject:p];
        }];
        list=out;
    });
    return list;
}
// Resolve a plausible runway axis for a missing end of a trace. It is not an ATC clearance.
static BOOL threshold(NSInteger field,Coord toward,Coord *outer,Coord *inner){
    NSArray *available=runways()[airport(field,NO)];
    double best=INFINITY;
    for(NSArray *row in available){
        Coord pair[]={coord([row[2] doubleValue],[row[3] doubleValue]),coord([row[4] doubleValue],[row[5] doubleValue])};
        if(km(position(field),pair[0])>15||km(position(field),pair[1])>15)continue;
        for(int j=0;j<2;j++){
            double align=cos(bearing(pair[j],pair[1-j])-bearing(pair[j],toward));
            double cost=1-align+.24*(1-MIN(1.,[row[1] doubleValue]/9500));
            if(cost<best){best=cost;*outer=pair[j];*inner=pair[1-j];}
        }
    }
    return isfinite(best);
}
@implementation AirPath {
    Coord *_points;
    double *_dist;
    NSInteger _count,_firstSample,_lastSample;
}
- (void)dealloc {free(_dist);free(_points);}
- (void)append:(Coord)c{
    if(_count){
        double d=km(_points[_count-1],c);
        if(d<.002)return;
        _length+=d;
    }
    _points[_count]=c;_dist[_count++]=_length;
}
- (instancetype)initFrom:(NSInteger)a to:(NSInteger)b samples:(NSArray *)samples{
    if(!(self=[super init]))return nil;
    _points=calloc(128+samples.count,sizeof(Coord));
    _dist=calloc(128+samples.count,sizeof(double));
    Coord origin=position(a),destination=position(b),first=origin,last=destination,far=origin,near=destination;
    double distance=km(origin,destination);
    NSMutableArray *middle=[NSMutableArray array];
    for(NSArray *v in samples){
        if(![v isKindOfClass:NSArray.class]||v.count<2)continue;
        Coord p=coord([v[0] doubleValue],[v[1] doubleValue]);
        if(CLLocationCoordinate2DIsValid(p)&&km(p,origin)>MIN(14.,distance*.14)&&km(p,destination)>MIN(14.,distance*.14))
            [middle addObject:v];
    }
    NSInteger n=middle.count;
    Coord enter=n?coord([middle.firstObject[0] doubleValue],[middle.firstObject[1] doubleValue]):destination;
    Coord leave=n?coord([middle.lastObject[0] doubleValue],[middle.lastObject[1] doubleValue]):origin;
    BOOL dep=distance>15&&threshold(a,enter,&far,&first);
    BOOL arr=distance>15&&threshold(b,leave,&near,&last);
    _ends=dep+arr;
    if(dep)[self append:far];
    [self append:first];
    double span=MIN(distance*.18,55.);
    Coord out=n?enter:between(origin,destination,span/MAX(distance,.001));
    Coord approach=n?leave:between(destination,origin,span/MAX(distance,.001));
    if(dep){
        Coord ctrl=step(first,bearing(far,first),MIN(14,km(first,out)*.5));
        for(int i=1;i<16;i++){double t=i/16.;[self append:between(between(first,ctrl,t),between(ctrl,out,t),t)];}
    }
    [self append:out];_firstSample=_count-1;
    for(NSArray *v in middle)[self append:coord([v[0] doubleValue],[v[1] doubleValue])];
    _lastSample=n?_count-1:_firstSample;
    [self append:approach];
    if(arr){
        Coord ctrl=step(last,bearing(near,last),MIN(17,km(last,approach)*.55));
        for(int i=1;i<16;i++){double t=i/16.;[self append:between(between(approach,ctrl,t),between(ctrl,last,t),t)];}
    }
    [self append:last];if(arr)[self append:near];
    if(_count<2){_points[1]=destination;_dist[1]=_length=.001;_count=2;}
    return self;
}
- (NSInteger)indexAt:(double)f{
    NSInteger lo=1,hi=_count-1;
    while(lo<hi){NSInteger m=(lo+hi)/2;if(_dist[m]<f*_length)lo=m+1;else hi=m;}
    return lo;
}
- (Coord)point:(double)f{
    if(f<=0)return _points[0];if(f>=1)return _points[_count-1];
    NSInteger i=[self indexAt:f];
    double t=(f*_length-_dist[i-1])/(_dist[i]-_dist[i-1]);
    return between(_points[i-1],_points[i],t);
}
- (BOOL)hasSampleSegment:(NSInteger)i {
    return i>_firstSample && i<=_lastSample && _dist[i]-_dist[i-1]<=180.;
}
- (NSArray<MKGeodesicPolyline *> *)linesThrough:(double)f travelled:(BOOL)travelled {
    if(f<=0)return @[];
    NSInteger stop=[self indexAt:f];
    Coord saved=_points[stop];_points[stop]=[self point:f];
    NSMutableArray *out=[NSMutableArray array];
    NSInteger first=0;
    for(NSInteger i=1;i<=stop;i++){
        BOOL recorded=[self hasSampleSegment:i];
        if(i==stop||recorded!=[self hasSampleSegment:i+1]){
            MKGeodesicPolyline *line=[MKGeodesicPolyline polylineWithCoordinates:_points+first count:i-first+1];
            line.title=recorded?@"sample":@"estimate";line.subtitle=travelled?@"flown":@"planned";
            if(line)[out addObject:line];first=i;
        }
    }
    _points[stop]=saved;return out;
}
@end
NSInteger estimatedMinutes(NSInteger a,NSInteger b){
    return MAX(10,lround((distanceKm(a,b)*1.045/850.*60.+24)/5.)*5);
}
NSString *elapsedLabel(NSInteger seconds){
    NSInteger m=MAX(0,seconds)/60;
    if(m<60)return [NSString stringWithFormat:@"%ld 分钟",(long)m];
    return [NSString stringWithFormat:@"%ld 小时 %02ld 分",(long)m/60,(long)m%60];
}
