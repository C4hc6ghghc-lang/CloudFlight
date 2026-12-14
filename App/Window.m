#import "Window.h"
#import "Glass.h"
#import <simd/simd.h>

double flightSun(CLLocationCoordinate2D point, double *east) {
    // NOAA fractional year, equation of time, solar elevation and east component.
    double timestamp=NSDate.date.timeIntervalSince1970;
    double days=timestamp/86400,frac=days-floor(days);
    double gamma=2*M_PI*(days-10957.5)/365.2422;
    double dec=.006918-.399912*cos(gamma)+.070257*sin(gamma)-.006758*cos(2*gamma)+.000907*sin(2*gamma)-.002697*cos(3*gamma)+.00148*sin(3*gamma);
    double eq=.000075+.001868*cos(gamma)-.032077*sin(gamma)-.014615*cos(2*gamma)-.040849*sin(2*gamma);
    double hour=(frac-.5)*2*M_PI+point.longitude*M_PI/180+eq;
    double lat=point.latitude*M_PI/180;
    double sun=sin(lat)*sin(dec)+cos(lat)*cos(dec)*cos(hour);
    NSInteger appearance=[Prefs integerForKey:@"appearance"];
    if(appearance==1)sun=MAX(.42,sun);
    if(appearance==2)sun=MIN(-.23,sun);
    if(east)*east=-sin(hour)*cos(dec);
    return sun;
}

@interface PortWindow () <MTKViewDelegate>
@end
@implementation PortWindow {
    id<MTLRenderPipelineState> _pipe;
    id<MTLCommandQueue> _queue;
    CLLocationCoordinate2D _point,_previous;
    NSTimeInterval _last,_start;
    float _cloud,_target,_wind,_rain,_drift;
    double _previousFrame;
    NSURLSessionDataTask *_fetch;
    NSString *_report;
}
- (instancetype)initWithFrame:(CGRect)frame {
    id<MTLDevice> gpu=MTLCreateSystemDefaultDevice();
    if(!(self=[super initWithFrame:frame device:gpu]))return nil;
    self.opaque=NO;self.layer.opaque=NO;self.backgroundColor=UIColor.clearColor;
    _cloud=_target=.68;_start=CACurrentMediaTime();
    NSString *path=[NSBundle.mainBundle pathForResource:@"Outside" ofType:@"metal"];
    NSString *src=[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
    NSError *error=nil;
    id<MTLLibrary> library=[gpu newLibraryWithSource:src options:nil error:&error];
    if(!library){
        NSLog(@"Shader error: %@",error);
#if TARGET_OS_SIMULATOR
        [error.description writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/shader-error.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
#endif
        return nil;
    }
    MTLRenderPipelineDescriptor *descriptor=[MTLRenderPipelineDescriptor new];
    descriptor.vertexFunction=[library newFunctionWithName:@"vertexMain"];
    descriptor.fragmentFunction=[library newFunctionWithName:@"windowMain"];
    descriptor.colorAttachments[0].pixelFormat=self.colorPixelFormat;
    _pipe=[gpu newRenderPipelineStateWithDescriptor:descriptor error:&error];
    if(!_pipe){NSLog(@"Pipeline error: %@",error);return nil;}
    _queue=[gpu newCommandQueue];
#if TARGET_OS_SIMULATOR
    self.preferredFramesPerSecond=12;
    self.contentScaleFactor=1.5;
#else
    self.preferredFramesPerSecond=60;
#endif
    self.delegate=self;
    return self;
}
- (void)observe:(CLLocationCoordinate2D)coordinate {
    _point=coordinate;
    if(![Prefs boolForKey:@"weather"]){
        [_fetch cancel];_fetch=nil;_last=0;_target=.68;_wind=0;_rain=0;
        if(self.weatherReport)self.weatherReport(@"动态云海");
        return;
    }
    double age=NSDate.date.timeIntervalSince1970-_last;
    if(age<300 && (age<60 || fabs(_previous.latitude-_point.latitude)+fabs(_previous.longitude-_point.longitude)<2)){
        if(self.weatherReport)self.weatherReport(_report?:@"天气更新中");
        return;
    }
    _previous=_point;_last=NSDate.date.timeIntervalSince1970;
    [_fetch cancel];
    NSString *url=[NSString stringWithFormat:@"https://api.open-meteo.com/v1/forecast?latitude=%.1f&longitude=%.1f&current=cloud_cover,wind_speed_10m,precipitation,weather_code",_point.latitude,_point.longitude];
    NSMutableURLRequest *r=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    r.timeoutInterval=10;
    __weak PortWindow *weak=self;
    double requested=_last;
    _fetch=[NSURLSession.sharedSession dataTaskWithRequest:r completionHandler:^(NSData *data,NSURLResponse *res,NSError *error){
        NSDictionary *json=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
        NSDictionary *c=[json isKindOfClass:NSDictionary.class]?json[@"current"]:nil;
        dispatch_async(dispatch_get_main_queue(),^{
            PortWindow *me=weak;if(!me||requested!=me->_last)return;
            if([c isKindOfClass:NSDictionary.class]&&[c[@"cloud_cover"] isKindOfClass:NSNumber.class]){
                me->_target=[c[@"cloud_cover"] floatValue]*.01;
                me->_wind=[c[@"wind_speed_10m"] isKindOfClass:NSNumber.class]?[c[@"wind_speed_10m"] floatValue]:0;
                me->_rain=[c[@"precipitation"] isKindOfClass:NSNumber.class]?[c[@"precipitation"] floatValue]:0;
                me->_report=[NSString stringWithFormat:@"Open-Meteo · 云量 %.0f%%%@",me->_target*100,me->_rain>.05?@" · 降水":@""];
            }else me->_report=@"天气离线 · 动态云海";
            if(me.weatherReport)me.weatherReport(me->_report);
        });
    }];
    [_fetch resume];
}
- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size{}
- (void)drawInMTKView:(MTKView *)view {
    MTLRenderPassDescriptor *pass=view.currentRenderPassDescriptor;
    if(!pass || !_pipe)return;
    double east;
    double sun=flightSun(_point,&east);
    _cloud+=.014*(_target-_cloud);
    double frameTime=CACurrentMediaTime();
    _drift+=MIN(1,frameTime-_previousFrame)*(.035+_wind*.001);
    _previousFrame=frameTime;
    BOOL day=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleLight;
    float storm=(_rain>=1.5 && !UIAccessibilityIsReduceMotionEnabled() && [Prefs boolForKey:@"storms"])?1:0;
    vector_float4 u[]={{(float)fmod(CACurrentMediaTime()-_start,86400),sun,east,view.drawableSize.width/MAX(1,view.drawableSize.height)},{_cloud,_drift,_rain,day?1:0},{storm,[Prefs boolForKey:@"leftSeat"]?-1:1,0,0}};
    id<MTLCommandBuffer> cmd=[_queue commandBuffer];
    id<MTLRenderCommandEncoder> enc=[cmd renderCommandEncoderWithDescriptor:pass];
    [enc setRenderPipelineState:_pipe];[enc setFragmentBytes:u length:sizeof(u) atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [enc endEncoding];[cmd presentDrawable:view.currentDrawable];[cmd commit];
}
@end
