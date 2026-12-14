#import "Seats.h"

@implementation Seats {
    UITextField *_name;
    NSString *_seat;
    NSMutableArray<Glass *> *_buttons;
    UILabel *_readout;
    void (^_done)(void);
}
- (instancetype)initWithWidth:(CGFloat)w finish:(void (^)(void))done{
    if(!(self=[super initWithFrame:CGRectMake(0,0,w,545)]))return nil;
    _done=[done copy];_seat=[Prefs stringForKey:@"seat"];
    _name=[[UITextField alloc] initWithFrame:CGRectMake(0,0,w,50)];
    _name.placeholder=@"乘机名（可留空）";_name.text=[Prefs stringForKey:@"passenger"];
    _name.leftView=[[UIView alloc] initWithFrame:CGRectMake(0,0,14,44)];
    _name.leftViewMode=UITextFieldViewModeAlways;_name.delegate=self;_name.returnKeyType=UIReturnKeyDone;
    _name.autocorrectionType=UITextAutocorrectionTypeNo;
    _name.textColor=Foreground;_name.backgroundColor=ink(.07);_name.layer.cornerRadius=17;
    _name.clearButtonMode=UITextFieldViewModeWhileEditing;[self addSubview:_name];
    _readout=[[UILabel alloc] initWithFrame:CGRectMake(0,60,w,34)];
    _readout.textAlignment=NSTextAlignmentCenter;_readout.textColor=Foreground;
    _readout.font=font(15,UIFontWeightMedium);[self addSubview:_readout];
    _buttons=[NSMutableArray array];
    CGFloat size=MIN(54,floor((w-34)/6)),gap=(w-6*size-20)/4;
    __weak Seats *weak=self;
    for(int row=0;row<6;row++)for(int col=0;col<6;col++){
        NSString *seat=[NSString stringWithFormat:@"%d%c",row+11,'A'+col];
        Glass *g=[Glass title:seat symbol:nil action:^{[weak select:seat];}];
        CGFloat x=col*size+(col-(col>=3))*gap+(col>=3?20:0);
        g.frame=CGRectMake(x,105+row*54,size,44);g.caption.font=font(13,UIFontWeightBold);
        [self addSubview:g];[_buttons addObject:g];
    }
    [self select:_seat];
    UILabel *hint=[[UILabel alloc] initWithFrame:CGRectMake(0,428,w,35)];
    hint.font=font(13,UIFontWeightMedium);hint.textColor=ink(.73);hint.textAlignment=NSTextAlignmentCenter;
    hint.text=@"A / F 靠窗     C / D 过道     B / E 中间";
    [self addSubview:hint];
    Glass *save=[Glass title:@"确认座位" symbol:@"checkmark" action:^{[weak save];}];
    save.frame=CGRectMake(0,476,w,54);[self addSubview:save];return self;
}
- (void)select:(NSString *)seat{
    [_name resignFirstResponder];_seat=seat;
    NSString *side=[seat characterAtIndex:seat.length-1]<'D'?@"左侧":@"右侧";
    _readout.text=[NSString stringWithFormat:@"%@  ·  %@机翼视角",seat,side];
    for(Glass *g in _buttons){
        g.chosen=[g.caption.text isEqualToString:seat];[g refresh];
        g.caption.textColor=g.chosen?UIColor.systemTealColor:Foreground;
    }
}
- (BOOL)textFieldShouldReturn:(UITextField *)field{[field resignFirstResponder];return YES;}
- (void)save{
    NSString *name=[_name.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(name.length>24)name=[name substringWithRange:[name rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,24)]];
    [Prefs setObject:name forKey:@"passenger"];[Prefs setObject:_seat forKey:@"seat"];
    [Prefs setBool:[_seat characterAtIndex:_seat.length-1]<'D' forKey:@"leftSeat"];
    _done();
}
@end
