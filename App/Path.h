#import <MapKit/MapKit.h>
@interface AirPath : NSObject
@property(nonatomic,readonly) double length;
@property(nonatomic,readonly) NSInteger ends;
- (instancetype)initFrom:(NSInteger)a to:(NSInteger)b samples:(NSArray *)samples;
- (CLLocationCoordinate2D)point:(double)progress;
- (NSArray<MKGeodesicPolyline *> *)linesThrough:(double)progress travelled:(BOOL)travelled;
@end
NSInteger estimatedMinutes(NSInteger from,NSInteger to);
NSString *elapsedLabel(NSInteger seconds);
