#include "Trace.inc"
- (void)exerciseFlight {
    [self testSourcePages];
    NSCAssert(portCount()>49000&&fabs(radiusKm(60)-850)<.01,@"Airport data or range");
    NSCAssert([NSClassFromString(@"FlightServices") respondsToSelector:@selector(sync:)],@"Services");
    NSCAssert([airportZone(@"CA-GIG").name isEqual:@"America/Edmonton"],@"Canada zone");
    NSCAssert([airportZone(@"URC") secondsFromGMT]==8*3600,@"Airline time in Xinjiang");
    NSCAssert([airportZone(@"GIG").name isEqual:@"America/Sao_Paulo"],@"Brazil zone");
    [self setAppearance:1];NSCAssert(flightSun(position(0),NULL)>.4,@"Day");
    [self setAppearance:2];NSCAssert(flightSun(position(0),NULL)<-.2,@"Night");
    [_route sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_page==Route,@"Route picker");[self close];
    [_direct sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_page==CheckIn,@"Free trip ticket before takeoff");
    [self primary];[self primary];
    NSCAssert(_clock.phase==Holding,@"Pause");
    [self primary];NSCAssert(_clock.phase==Flying,@"Resume");
    [self reset];
    NSUInteger previous=_history.count;
    NSMutableDictionary *f=[[self referenceFlight] mutableCopy];
    f[@"start"]=[NSDate dateWithTimeIntervalSinceNow:7200];
    f[@"date"]=[f[@"start"] dateByAddingTimeInterval:53700];
    [self reserve:f];
    NSCAssert(_clock.phase==Waiting&&_page==CheckIn&&_clock.logged==0,@"Early check-in");
    NSCAssert(_path.length>11500&&_path.ends==2,@"Long route with runways");
    NSArray<MKGeodesicPolyline *> *partial=[_path linesThrough:.6 travelled:YES];
    NSCAssert([partial.firstObject.title isEqual:@"estimate"],@"Do not imply a verified departure runway");
    NSCAssert([partial.lastObject.subtitle isEqual:@"flown"],@"Highlight progress");
    NSCAssert([[Prefs dictionaryForKey:@"state"][@"ticket"][@"number"] isEqual:@"MU587"],@"Restorable");
    _clock.start=now()-40;_clock.deadline=_clock.start+53700;[self tick];
    NSCAssert(_clock.phase==Flying&&_clock.duration==53700,@"Departure");
    [_start sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSCAssert(_page==CheckIn&&_clock.phase==Flying,@"Ticket while flying");
    [self close];_clock.start=_clock.segment=now()-53701;_clock.deadline=_clock.start+53700;
    [self tick];[self tick];NSCAssert(_clock.phase==Arrived&&_history.count==previous+1,@"Land once");
    [self reset];
}
- (void)demo:(NSArray *)args{
    if(![[args componentsJoinedByString:@" "] length])return;
    [Prefs setInteger:0 forKey:@"from"];[Prefs setInteger:1 forKey:@"to"];
    [Prefs setBool:NO forKey:@"follow"];
    [self reset];[self chooseMode:0];
    if([args containsObject:@"-demoSchedule"]){[self open:FlightList];return;}
    if([args containsObject:@"-demoWindow"]){[self expand];return;}
    if([args containsObject:@"-demoGlass"]){[self open:Settings];return;}
    if([args containsObject:@"-demoRoute"]){[self open:Route];return;}
    if([args containsObject:@"-demoPassport"]){[self open:JourneyBook];return;}
    if([args containsObject:@"-demoShelf"]){[self open:Receipt];[self collect];[self open:Collection];return;}
    if([args containsObject:@"-demoFlight"])[self exerciseFlight];
    if(![args containsObject:@"-trip"])return;
    _ticket=[[self referenceFlight] mutableCopy];
    [Prefs setInteger:airportIndex(@"JFK") forKey:@"to"];
    [self rebuildPath];_ticket[@"passenger"]=@"YUN / HANG";
    double start=[_ticket[@"start"] timeIntervalSince1970];
    if(start<now()+90)start=now()+4490;
    _clock=(Clock){.phase=Waiting,.duration=53700,.start=start,.deadline=start+53700};
    if([args containsObject:@"-demoCheck"]){[self update];[self open:CheckIn];return;}
    if([args containsObject:@"-demoWait"]){[self update];return;}
    _clock.start=now()-21200;_clock.deadline=_clock.start+53700;
    if([args containsObject:@"-demoPass"]){
        _clock.start=now()-53701;_clock.deadline=_clock.start+53700;[self tick];[self open:Receipt];return;
    }
    [self tick];[self update];
    if([args containsObject:@"-demoFlight"])return;
    if([args containsObject:@"-demoSatellite"]){
        [Prefs setBool:YES forKey:@"follow"];
        _clock.start=_clock.segment=now()-13;_clock.deadline=_clock.start+53700;
        [self chooseMode:2];
    }else [self chooseMode:[args containsObject:@"-demoMap"]?1:3];
    [self expand];
}
