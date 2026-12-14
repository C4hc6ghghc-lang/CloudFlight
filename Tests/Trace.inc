// Sparse reference points from the 29 November 2026 MU587 sample.
- (NSDictionary *)referenceFlight {
    NSMutableDictionary *f=[parseBoard(sampleTable(),@"PVG",@"2026-12-15").firstObject mutableCopy];
    NSCAssert([f[@"minutes"] intValue]==895,@"Expected 14 h 55 m including time zone difference");
    NSCAssert(!parseBoard(sampleTable(),@"PVG",@"2026-12-16").count,@"No schedule substitution");
    NSMutableArray *samples=[NSMutableArray array];
    for(NSArray *v in @[@[@31.8760,@123.6057],@[@32.0230,@127.0457],@[@33.8809,@130.4022],@[@35.5412,@133.1149],@[@36.7808,@135.9650],@[@37.9736,@139.9270],@[@38.1033,@142.7848],@[@57.5579,@191.6392],@[@58.2981,@195.6292],@[@58.9876,@201.3661],@[@59.7050,@208.4758],@[@60.4692,@213.3142],@[@61.2702,@218.4930],@[@61.3393,@223.0452],@[@61.1067,@228.4599],@[@59.2912,@243.3316],@[@57.8030,@249.0004],@[@56.6500,@252.7833],@[@54.6763,@258.3608],@[@52.7606,@262.8294],@[@50.8091,@266.7657],@[@49.1007,@269.4765],@[@47.2791,@273.3970],@[@45.6399,@277.1413],@[@43.8048,@279.9872],@[@43.2361,@282.0399],@[@41.7609,@285.8624],@[@41.2221,@285.8852],@[@40.2314,@286.2332],@[@40.3945,@286.5874],@[@40.6469,@286.2337]])
        [samples addObject:@{@"latitude":v[0],@"longitude":v[1]}];
    NSString *s=[[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:samples options:0 error:nil] encoding:NSUTF8StringEncoding];
    NSArray *routes=@[@{@"iata_from":@"PVG",@"iata_to":@"JFK",@"flight":@"MU587",@"flight_date":@"2026-11-29",@"path_data":s}];
    NSString *table=[[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:routes options:0 error:nil] encoding:NSUTF8StringEncoding];
    NSString *source=[NSString stringWithFormat:@"let routes = %@;",table];
    NSDictionary *track=parseRoute(source,f);
    NSCAssert([track[@"samples"] count]>20,@"Track normalization failed");
    NSDictionary *published=exampleTrack(f);
    NSCAssert([published[@"samples"] count]>50,@"Check offline reference");
    [f addEntriesFromDictionary:published];
    return f;
}
// Optional external check, in the simulator's private container. Never load fixture data on device.
- (void)testSourcePages{
    NSString *directory=[NSHomeDirectory() stringByAppendingPathComponent:@"Documents"];
    NSString *backup=[NSString stringWithContentsOfFile:[directory stringByAppendingPathComponent:@"backup.html"] encoding:NSUTF8StringEncoding error:nil];
    NSArray *rows=parseAlternative(backup,@"PVG",@"2026-12-15");
    NSString *fixture=@"__NEXT_DATA__ = {\"props\":{\"initialState\":{\"flightTracker\":{\"route\":{\"header\":{\"departureAirport\":{\"iata\":\"PVG\"}},\"flights\":[{\"sortTime\":\"2026-12-15T03:30:00.000Z\",\"departureTime\":{\"time24\":\"11:30\"},\"arrivalTime\":{\"time24\":\"13:25\"},\"carrier\":{\"fs\":\"MU\",\"name\":\"China Eastern Airlines\",\"flightNumber\":\"587\"},\"airport\":{\"fs\":\"JFK\"}}]}}}}};__NEXT_LOADED_PAGES__=[];";
    NSArray *parsed=parseAlternative(fixture,@"PVG",@"2026-12-15");
    NSCAssert([parsed.firstObject[@"minutes"] integerValue]==895,@"Alternative source UTC");
    NSCAssert(!parseAlternative(fixture,@"PVG",@"2026-12-16").count,@"Reject wrong date");
    NSArray *offline=datedExamples(@"PVG",@"2026-12-15");
    NSCAssert(offline.count>20,@"Bundled departures");
    NSCAssert(!datedExamples(@"PVG",@"2027-12-15").count,@"Never repeat a dated flight");
    BOOL ok=NO;
    for(NSDictionary *row in offline)if([row[@"number"] isEqual:@"MU587"]&&[row[@"minutes"] intValue]==895)ok=YES;
    NSCAssert(ok,@"Offline long haul duration");
    NSString *log=[NSString stringWithFormat:@"Dated source verification: %lu FlightStats departures, %lu offline PVG departures, MU587 time verified\n",(unsigned long)rows.count,(unsigned long)offline.count];
    [log writeToFile:[directory stringByAppendingPathComponent:@"source-check.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}
