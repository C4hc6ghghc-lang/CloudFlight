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

// Two-tone cabin call, turbine spin-up, irregular tarmac rumble and touchdown.
static NSData *transition(BOOL landing) {
    const int rate=24000,count=rate*6;
    uint32_t header[]={0x46464952,36+2*count,0x45564157,0x20746d66,16,0x00010001,rate,rate*2,0x00100002,0x61746164,2*count};
    NSMutableData *data=[NSMutableData dataWithLength:sizeof(header)+count*2];
    memcpy(data.mutableBytes,header,sizeof(header));
    int16_t *sample=(int16_t *)((char *)data.mutableBytes+sizeof(header));
    uint32_t seed=84;
    double p=0,low=0,bass=0;
    for(int i=0;i<count;i++){
        double t=(double)i/rate;
        double climb=landing?1/(1+exp((t-3.2)*2)):1/(1+exp((2.3-t)*1.8));
        p+=2*M_PI*(65+65*climb)/rate;
        seed=seed*1664525+1013904223;
        double n=seed/2147483648.-1;
        low+=.063*(n-low);bass+=.011*(low-bass);
        double gear=landing?exp(-fabs(t-2.17)*8):exp(-t*1.4);
        double value=(.55+climb)*(bass*1.8+low*.32+.032*sin(p)+.014*sin(p*2.08))+
            gear*(low*1.08+.22*sin(2*M_PI*t*42))+.017*sin(4.12*p);
        for(int j=0;j<2;j++){
            double u=t-j*.38;
            if(u>=0)value+=.135*MIN(1,u*95)*exp(-3*u)*sin(2*M_PI*(j?659.26:880)*u);
        }
        sample[i]=MAX(-32767,MIN(32767,value*24800*MIN(1,t*75)*MIN(1,(6-t)*.67)));
    }
    return data;
}
@implementation Announcer {
    AVSpeechSynthesizer *_voice;
    AVAudioPlayer *_engine;
}
- (void)stop {
    [_engine stop];[_voice stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
}
- (void)event:(BOOL)landing script:(NSString *)script {
    [self stop];
    if([Prefs boolForKey:@"effects"]){
        _engine=[[AVAudioPlayer alloc] initWithData:transition(landing) error:nil];
        _engine.volume=[Prefs floatForKey:@"volume"];[_engine play];
    }
    if(![Prefs boolForKey:@"voice"])return;
    if(!_voice)_voice=[AVSpeechSynthesizer new];
    AVSpeechUtterance *speech=[AVSpeechUtterance speechUtteranceWithString:script];
    speech.voice=[AVSpeechSynthesisVoice voiceWithLanguage:@"zh-CN"];
    speech.preUtteranceDelay=.74;
    speech.rate=.50;speech.volume=MIN(.9,[Prefs floatForKey:@"volume"]*1.65);
    [_voice speakUtterance:speech];
}
- (void)departFor:(NSString *)city {
    [self event:NO script:[NSString stringWithFormat:@"欢迎搭乘云航。本次航班飞往%@。请系好安全带，我们即将起飞。",city]];
}
- (void)arriveAt:(NSString *)city {
    [self event:YES script:[NSString stringWithFormat:@"飞机已抵达%@。感谢您的专注，祝您今天愉快。",city]];
}
@end
