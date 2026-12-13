#import <MetalKit/MetalKit.h>
#import <CoreLocation/CoreLocation.h>
@interface PortWindow : MTKView
@property(nonatomic,copy) void (^weatherReport)(NSString *);
- (void)observe:(CLLocationCoordinate2D)coordinate;
@end
