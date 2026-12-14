- (void)demoBoard {
    _date.minimumDate=nil;_date.maximumDate=nil;
    _date.date=[formatter(@"yyyy-MM-dd HH:mm",_calendar.timeZone) dateFromString:@"2026-12-14 17:08"];
    _day=@"2026-12-14";_slot=17;
    _departures=parseBoard(sampleTable(),@"PVG",_day);
    _source=@"FlightsFrom · 时刻样例";
    [self menus];[self filter];
    NSCAssert(_shown.count==10,@"Exclude past and next-hour departures");
    _code=@"MU";[self filter];NSCAssert(_shown.count==4,@"Airline filter");
    _filtered=YES;[self filter];NSCAssert(_shown.count==1,@"Destination filter");
    _code=@"";_filtered=NO;[self filter];
}
