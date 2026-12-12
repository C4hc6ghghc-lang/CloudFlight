#import "Cabin.h"
#import "Glass.h"
#import <AVFoundation/AVFoundation.h>

// Render one short loop into memory. Crossfade its ends to avoid a loop click.
static NSData *ambience(NSInteger mode) {
    const int rate=24000, count=rate*12, blend=rate;
    uint32_t header[]={0x46464952,36+2*count,0x45564157,0x20746d66,16,0x00010001,rate,rate*2,0x00100002,0x61746164,2*count};
    NSMutableData *data=[NSMutableData dataWithLength:sizeof(header)+count*2];
    memcpy(data.mutableBytes,header,sizeof(header));
    int16_t *sample=(int16_t *)((char *)data.mutableBytes+sizeof(header));
    uint32_t seed=0x117;
    double low=0,mid=0,deep=0;
    for(int i=0;i<count+blend;i++) {
        seed=1664525*seed+1013904223;
        double t=(double)i/rate, n=seed/2147483648.0-1;
        low+=.035*(n-low);
        deep+=.008*(n-deep);
        mid+=.32*(n-mid);
        double v=0;
        if(mode==1) v=deep*2.7+low*.65+mid*.13+.048*sin(t*2*M_PI*82)+.018*sin(t*2*M_PI*164);
        if(mode==2) v=(mid*.55+low*.67+n*.08)*(.87+.13*sin(t*M_PI/3));
        if(mode==3) v=.26*n;
        double gain=1;
        if (i<blend) gain=sin(i*M_PI_2/blend);
        if (i>=count) gain=cos((i-count)*M_PI_2/blend);
        double out=sample[i%count]+v*gain*22000;
        sample[i%count]=MAX(-32767,MIN(out,32767));
    }
    return data;
}

@implementation Cabin {
    AVAudioPlayer *_player;
    NSInteger _mode;
}
- (BOOL)play:(NSInteger)mode {
    if (!mode) { [self stop]; return YES; }
    if (_mode==mode && _player.playing) return YES;
    AVAudioSession *s=AVAudioSession.sharedInstance;
    if (![s setCategory:AVAudioSessionCategoryPlayback withOptions:AVAudioSessionCategoryOptionMixWithOthers error:nil] || ![s setActive:YES error:nil]) return NO;
    [_player stop];
    _player=[[AVAudioPlayer alloc] initWithData:ambience(mode) error:nil];
    _mode=mode;
    _player.numberOfLoops=-1;
    _player.volume=[Prefs floatForKey:@"volume"];
    return [_player play];
}
- (void)volume:(float)volume { _player.volume=volume; }
- (void)stop {
    if (!_player) return;
    [_player stop];
    _player=nil;
    [AVAudioSession.sharedInstance setActive:NO withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:nil];
}
@end
