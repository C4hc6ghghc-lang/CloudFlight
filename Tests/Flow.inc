// Only included in the simulator target.
- (void)exerciseFlight {
    NSCAssert(portCount()>49000,@"Airport data missing");
    NSCAssert(distanceKm(0,1)>1650 && distanceKm(0,1)<1900,@"PVG → HND distance");
    NSCAssert(fabs(radiusKm(60,1)-850)<.01,@"Range");
    NSCAssert([airportZone(@"HND") secondsFromGMT]-[airportZone(@"PVG") secondsFromGMT]==3600,@"Airport timezone");
    [self reset];
    NSUInteger initial=_history.count;
    [_presets[2] sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_clock.duration==45*60,@"Preset failed");
    [_route sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_page==Route,@"Route button failed");
    [self close];
    [_start sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_page==CheckIn&&_clock.phase==Boarding,@"Check-in failed");
    [self primary];
    NSCAssert(_clock.phase==Flying,@"Start failed");
    [_start sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_clock.phase==Holding && _clock.held>2690,@"Pause failed");
    [_start sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_clock.phase==Flying,@"Resume failed");
    _clock.start=_clock.segment=now()-2700;
    _clock.deadline=now()-.2;
    [self tick]; [self tick];
    NSCAssert(_clock.phase==Arrived && _history.count==initial+1,@"Landing failed");
    [self reset];
    NSCAssert([_history[0][@"seat"] isEqualToString:[Prefs stringForKey:@"seat"]],@"Lost seat");
    [self duration:25];
    [self open:CheckIn];
    [self primary];
}
- (void)collectFromTest {
    if(!_history.count)[self exerciseFlight];
    [self open:Receipt];[self collect];
    NSCAssert([_history[0][@"torn"] boolValue],@"Collection failed");
    [self open:Collection];
}
