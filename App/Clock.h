#pragma once
#include <math.h>
typedef enum {Boarding, Flying, Holding, Arrived} Phase;
typedef struct {
    Phase phase;
    int duration;
    double deadline;
    double held;
} Clock;

static inline double secondsLeft(Clock c,double now) {
    if (c.phase == Arrived) return 0;
    if (c.phase == Boarding) return c.duration;
    return fmax(0,fmin(c.duration,c.phase == Holding ? c.held : c.deadline - now));
}
static inline int land(Clock *c,double now) {
    if (c->phase != Flying || now < c->deadline) return 0;
    c->phase = Arrived;
    return 1;
}
static inline void toggleFlight(Clock *c,double now) {
    if (land(c,now) || c->phase == Arrived) return;
    if (c->phase == Flying) {
        c->held = secondsLeft(*c,now);
        c->phase = Holding;
    } else {
        c->deadline = now + secondsLeft(*c,now);
        c->phase = Flying;
    }
}
