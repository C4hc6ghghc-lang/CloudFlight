#pragma once
#include <math.h>
// 0..3 are persisted by v3. Waiting contains the absolute scheduled interval.
typedef enum {Boarding, Flying, Holding, Arrived, Waiting} Phase;
typedef struct {
    Phase phase;
    int duration;
    double deadline, held;
    double start, segment, logged;
} Clock;

static inline double secondsLeft(Clock c,double now) {
    if (c.phase==Arrived) return 0;
    if (c.phase==Boarding || c.phase==Waiting) return c.duration;
    return fmax(0,fmin(c.duration,c.phase==Holding ? c.held : c.deadline-now));
}
static inline int reserveFlight(Clock *c,double departure,double arrival,double now) {
    if(c->phase!=Boarding || !isfinite(departure) || !isfinite(arrival) ||
       departure<=now || arrival-departure<60 || arrival-departure>2147483646.) return 0;
    *c=(Clock){.phase=Waiting,.duration=(int)round(arrival-departure),.deadline=arrival,.start=departure};
    return 1;
}
static inline int depart(Clock *c,double now){
    if(c->phase!=Waiting||now<c->start)return 0;
    c->phase=Flying;c->segment=c->start;return 1;
}
static inline int land(Clock *c,double now) {
    if (c->phase!=Flying || now<c->deadline) return 0;
    c->logged+=fmax(0,c->deadline-c->segment);
    c->phase=Arrived;
    return 1;
}
static inline void toggleFlight(Clock *c,double now) {
    if(c->phase==Waiting||c->phase==Arrived||land(c,now))return;
    if(c->phase==Flying) {
        c->held=secondsLeft(*c,now);
        c->logged+=fmax(0,now-c->segment);
        c->phase=Holding;
    }else{
        if(c->phase==Boarding)c->start=now;
        c->segment=now;
        c->deadline=now+secondsLeft(*c,now);
        c->phase=Flying;
    }
}

// Smooth the map position only. Schedule, focus time and live countdown all stay at 1:1.
static inline double distanceFraction(Clock c,double time) {
    double duration=fmax(1,c.duration);
    double elapsed=fmin(duration,fmax(0,duration-secondsLeft(c,time)));
    double up=fmin(235.,duration*.17),down=fmin(205.,duration*.16);
    double span=duration-(up+down)/2.;
    if(elapsed<up)return elapsed*elapsed/(2*up*span);
    double left=duration-elapsed;
    if(left<down)return 1.-left*left/(2*down*span);
    return (elapsed-up*.5)/span;
}
