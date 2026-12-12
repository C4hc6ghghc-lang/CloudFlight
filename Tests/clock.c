#include "../App/Clock.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    for (int minutes=1; minutes<=180; minutes++) {
        Clock c = {Boarding,minutes*60,0,0};
        assert(secondsLeft(c,999999)==60*minutes);
        toggleFlight(&c,1000);
        assert(secondsLeft(c,990)==c.duration);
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
    puts("Clock OK (180 durations, pause, resume, expiry and duplicate landing)");
}
