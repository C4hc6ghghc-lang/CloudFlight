#include "../App/Clock.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    for (int minutes=1; minutes<=1800; minutes++) {
        Clock c = {Boarding,minutes*60,0,0};
        assert(secondsLeft(c,999999)==60*minutes);
        toggleFlight(&c,1000);
        assert(secondsLeft(c,990)==c.duration);
        double previous=0;
        for(int step=0;step<=1000;step++){
            double f=distanceFraction(c,1000+c.duration*(step/1000.));
            assert(f>=previous&&f<=1);
            previous=f;
        }
        assert(previous==1.);
        toggleFlight(&c,1023.125);
        assert(c.phase==Holding && secondsLeft(c,70000)==c.duration-23.125);
        assert(!land(&c,70000));
        toggleFlight(&c,70000);
        assert(c.deadline==70000+c.duration-23.125);
        assert(!land(&c,c.deadline-0.01));
        assert(land(&c,c.deadline));
        assert(!land(&c,c.deadline+1));
        assert(c.phase==Arrived && secondsLeft(c,100000)==0);
        c=(Clock){Boarding,minutes*60,0,0};
        toggleFlight(&c,1);
        toggleFlight(&c,1+minutes*60);
        assert(c.phase==Arrived);
    }
    Clock trip={Boarding};
    assert(!reserveFlight(&trip,100,600,101));
    double start=1500000000,end=start+53700;
    assert(reserveFlight(&trip,start,end,start-86400));
    assert(!depart(&trip,start-1)&&trip.logged==0);
    toggleFlight(&trip,start-10);
    assert(trip.phase==Waiting && secondsLeft(trip,start-30)==53700);
    assert(depart(&trip,start+60)&&secondsLeft(trip,start+60)==53640);
    assert(distanceFraction(trip,start+60)*12000<2.0);
    assert(distanceFraction(trip,start+53700)==1.);
    assert(!depart(&trip,start+100)&&!land(&trip,end-1));
    assert(land(&trip,end)&&trip.logged==53700);
    trip=(Clock){Boarding};
    assert(reserveFlight(&trip,start,end,start-1));
    assert(depart(&trip,end+300)&&land(&trip,end+300));
    assert(trip.logged==53700&&!land(&trip,end+301));
    puts("Clock OK (1..1800 minutes, scheduled departure, long-haul, restoration, single landing)");
}
