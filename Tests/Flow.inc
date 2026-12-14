// Only included in the simulator target.
- (void)exerciseFlight {
    NSCAssert(portCount()>49000,@"Airport data missing");
    NSCAssert(distanceKm(0,1)>1650 && distanceKm(0,1)<1900,@"PVG → HND distance");
    NSCAssert(fabs(radiusKm(60,1)-850)<.01,@"Range");
    NSCAssert([airportZone(@"HND") secondsFromGMT]-[airportZone(@"PVG") secondsFromGMT]==3600,@"Airport timezone");
    NSCAssert([NSClassFromString(@"FlightServices") respondsToSelector:@selector(sync:)],@"Missing services");
    NSCAssert([airportZone(@"GIG").name isEqualToString:@"America/Sao_Paulo"],@"Brazil zone");
    NSCAssert([airportZone(@"CA-GIG").name isEqualToString:@"America/Edmonton"],@"Canada zone");
    NSInteger appearance=[Prefs integerForKey:@"appearance"];
    [self setAppearance:1];
    NSCAssert(flightSun(position(0),NULL)>.4,@"Daylight override");
    [self setAppearance:2];
    NSCAssert(flightSun(position(0),NULL)<-.2,@"Night override");
    [self setAppearance:appearance];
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
