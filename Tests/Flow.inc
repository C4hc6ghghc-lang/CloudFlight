// Only included in the simulator target.
- (void)exerciseFlight {
    [self reset];
    NSUInteger initial=_history.count;
    [_presets[2] sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_clock.duration==45*60,@"Preset failed");
    [_route sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_page==Route,@"Route button failed");
    [self close];
    [_start sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_clock.phase==Flying,@"Start failed");
    [_start sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_clock.phase==Holding && _clock.held>2690,@"Pause failed");
    [_start sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_clock.phase==Flying,@"Resume failed");
    _clock.deadline=now()-1;
    [self tick]; [self tick];
    NSCAssert(_clock.phase==Arrived && _history.count==initial+1,@"Landing failed");
    [self reset];
    [self duration:25];
    [self primary];
}
