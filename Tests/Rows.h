// Selected dated facts only. Simulator-only test inputs, never offered as bookable trips.
static NSString *sampleTable(void) {
    NSMutableString *s=[NSMutableString string];
    for(NSString *v in @[
        @"2026-12-14#CA1884#PEK#17:00#19:25#480",
        @"2026-12-14#MU271#NRT#17:10#20:55#540",
        @"2026-12-14#MU2512#WUH#17:15#19:20#480",
        @"2026-12-14#TG665#BKK#17:15#20:55#420",
        @"2026-12-14#FM861#KUL#17:15#23:15#480",
        @"2026-12-14#HO1365#PEN#17:15#23:00#480",
        @"2026-12-14#MU6719#KWL#17:15#20:10#480",
        @"2026-12-14#FM9365#YIH#17:15#19:35#480",
        @"2026-12-14#FM857#HKT#17:20#22:00#420",
        @"2026-12-14#MU575#HND#17:25#20:50#540",
        @"2026-12-14#CX369#HKG#17:30#20:35#480",
        @"2026-12-14#JL86#HND#18:30#22:20#540",
        @"2026-12-15#MU587#JFK#11:30#13:25#-300"]){
        NSArray *p=[v componentsSeparatedByString:@"#"];
        [s appendFormat:@"<a class=\"map-left-dep-item\" data-airport-iata=\"%@\" data-airline-code=\"%@\" data-arrival-time=\"%@\" data-departure-offset=\"480\" data-arrival-offset=\"%@\" aria-label=\"%@, %@, %@, City\" href=\"/PVG/departures#/%@/%@/%@\">",p[2],[p[1] substringToIndex:2],p[4],p[5],p[3],p[1],p[2],p[0],p[2],p[1]];
    }
    return s;
}
