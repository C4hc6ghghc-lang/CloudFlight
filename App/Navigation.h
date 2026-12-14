#import <MapKit/MapKit.h>
#import "Glass.h"
#import "Path.h"

NSInteger portCount(void);
NSString *airport(NSInteger index, BOOL city);
CLLocationCoordinate2D position(NSInteger index);
double distanceKm(NSInteger from, NSInteger to);
CLLocationCoordinate2D waypoint(NSInteger from, NSInteger to, double progress);
double radiusKm(NSInteger minutes);
@interface FlightMap : MKMapView <MKMapViewDelegate>
@property(nonatomic) BOOL trackAircraft;
@property(nonatomic,strong) AirPath *routePath;
- (void)showFrom:(NSInteger)a to:(NSInteger)b radius:(double)radius;
- (void)progress:(double)progress;
@end
@interface Planner : UIView
- (instancetype)initWithFrame:(CGRect)frame minutes:(NSInteger)minutes done:(void(^)(NSInteger,NSInteger))done;
@end
NSString *countryAt(NSInteger index);
NSString *cityContext(CLLocationCoordinate2D at);
NSInteger airportIndex(NSString *code);
NSTimeZone *airportZone(NSString *code);
@interface FlightMap (Footprints)
- (void)showHistory:(NSArray<NSDictionary *> *)history;
@end
