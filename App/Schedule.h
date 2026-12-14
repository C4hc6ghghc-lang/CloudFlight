#import "Navigation.h"
#import "Path.h"
NSString *airportTime(NSDate *date, NSString *code, NSString *format);
NSArray *parseBoard(NSString *html,NSString *origin,NSString *day);
NSDictionary *parseRoute(NSString *html,NSDictionary *flight);
NSURLSessionDataTask *loadPath(NSDictionary *flight,void (^done)(NSDictionary *));
@interface Departures : UIView <UITableViewDelegate,UITableViewDataSource,UITextFieldDelegate>
- (instancetype)initWithFrame:(CGRect)rect origin:(NSString *)a destination:(NSString *)b choose:(void (^)(NSDictionary *))choose;
@end
NSArray *datedExamples(NSString *origin,NSString *day);
NSArray *parseAlternative(NSString *html,NSString *origin,NSString *day);
NSString *alternateURL(NSString *origin,NSString *day,NSInteger slot);
NSDictionary *exampleTrack(NSDictionary *flight);
