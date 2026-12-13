#pragma once
#include <math.h>
typedef enum {Boarding, Flying, Holding, Arrived} Phase;
typedef struct {
    Phase phase;
    int duration;
    double deadline;
    double held;
    int speed;
    double start, segment, logged;
} Clock;

static inline int rate(Clock c){return c.speed>=1 && c.speed<=5?c.speed:1;}
static inline double secondsLeft(Clock c,double now) {
    if (c.phase == Arrived) return 0;
    if (c.phase == Boarding) return c.duration;
    return fmax(0,fmin(c.duration,c.phase == Holding ? c.held : (c.deadline - now)*rate(c)));
}
static inline int land(Clock *c,double now) {
    if (c->phase != Flying || now < c->deadline) return 0;
    c->logged+=fmax(0,c->deadline-c->segment);
    c->phase = Arrived;
    return 1;
}
static inline void toggleFlight(Clock *c,double now) {
    if (land(c,now) || c->phase == Arrived) return;
    if (c->phase == Flying) {
        c->held = secondsLeft(*c,now);
        c->logged+=fmax(0,now-c->segment);
        c->phase = Holding;
    } else {
        if(c->phase==Boarding)c->start=now;
        c->segment=now;
        c->deadline = now + secondsLeft(*c,now)/rate(*c);
        c->phase = Flying;
    }
}

static inline void setSpeed(Clock *c,int speed,double now){
    double left=secondsLeft(*c,now);
    c->speed=speed;
    if(c->phase==Flying&&left>0)c->deadline=now+left/rate(*c);
}
