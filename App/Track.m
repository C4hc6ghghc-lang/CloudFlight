#import "Track.h"
#import "Glass.h"
@implementation Track
- (void)setFraction:(double)f {
    _fraction=MAX(0,MIN(1,f));
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    CGFloat w=rect.size.width, y=rect.size.height*.55, start=6, end=w-6, span=end-start;
    UIBezierPath *line=[UIBezierPath bezierPath];
    [line moveToPoint:CGPointMake(start,y)];
    [line addQuadCurveToPoint:CGPointMake(end,y) controlPoint:CGPointMake(w/2,y-22)];
    CGFloat dash[]={3,4};
    [line setLineDash:dash count:2 phase:0];
    line.lineWidth=1.3;
    [ink(.59) setStroke]; [line stroke];
    CGContextRef ctx=UIGraphicsGetCurrentContext();
    double p=self.fraction;
    CGContextSaveGState(ctx);
    CGContextClipToRect(ctx,CGRectMake(0,0,start+span*p,rect.size.height));
    [line setLineDash:NULL count:0 phase:0];
    [rgb(0x83F5FF,1) setStroke]; [line stroke];
    CGContextRestoreGState(ctx);
    for(int i=0;i<2;i++) {
        [Foreground setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake((i?end:start)-3,y-3,6,6)] fill];
    }
    double x=MAX(12,MIN(w-12,start+span*p));
    p=(x-start)/span;
    CGContextTranslateCTM(ctx,x,y-44*p*(1-p));
    CGContextRotateCTM(ctx,atan((88*p-44)/span));
    UIImage *jet=[[UIImage systemImageNamed:@"airplane"] imageWithTintColor:Foreground renderingMode:UIImageRenderingModeAlwaysOriginal];
    [jet drawInRect:CGRectMake(-10,-9,20,18)];
}
@end
