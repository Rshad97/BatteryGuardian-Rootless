#include "Policy.h"
#include <math.h>
#include <string.h>

double bg_range(double v, double lo, double hi) { return isfinite(v) && v >= lo && v <= hi ? v : NAN; }
double bg_signed_ma(double v) {
    if (v >= 4294947296.0 && v <= 4294967295.0) v -= 4294967296.0;
    return bg_range(v, -15000, 15000);
}
double bg_watts(double mv, double ma) { return bg_range(mv, 2000, 5500) * bg_signed_ma(ma) / 1e6; }
double bg_health(double full, double design) {
    return bg_range(100.0 * bg_range(full, 300, 15000) / bg_range(design, 300, 15000), 1, 130);
}
bool bg_threshold(double v, double trip, double margin, bool above, bool previous) {
    if (!isfinite(v) || !isfinite(trip) || margin < 0) return false;
    if (margin == 0) return above ? v >= trip : v <= trip;
    if (above) return previous ? v > trip - margin : v >= trip;
    return previous ? v < trip + margin : v <= trip;
}
bool bg_event(BGLatch *state, bool match, double now, double cooldown) {
    bool rising = match && !state->latched;
    state->latched = match;
    if (!rising || (state->lastFire > 0 && now - state->lastFire < cooldown)) return false;
    state->lastFire = now;
    return true;
}
bool bg_in_window(int minute, int start, int end) {
    if (minute < 0 || minute >= 1440 || start < 0 || start >= 1440 || end < 0 || end >= 1440 || start == end) return false;
    return start < end ? minute >= start && minute < end : minute >= start || minute < end;
}
bool bg_valid_limit(int limit) {
    static const int limits[] = {60, 70, 80, 85, 90, 95, 100};
    for (size_t i = 0; i < sizeof(limits)/sizeof(limits[0]); i++) if (limit == limits[i]) return true;
    return false;
}
bool bg_plugged(BGCharge s) { return s == BGCharging || s == BGFull || s == BGPluggedIdle; }
BGTrend bg_trend(const BGPoint *p, size_t n, double now) {
    BGTrend none = {NAN,NAN};
    if (!p || n < 3) return none;
    BGPoint end = p[n-1];
    if (!isfinite(end.time) || !isfinite(bg_range(end.percent,0,100)) || now < end.time || now-end.time > 900 ||
        (end.state != BGCharging && end.state != BGUnplugged)) return none;
    size_t first = n-1;
    while (first > 0) {
        BGPoint a = p[first-1], b = p[first];
        double dt = b.time - a.time;
        if (a.state != end.state || !isfinite(bg_range(a.percent,0,100)) || !isfinite(dt) || dt <= 0 ||
            dt > 900 || end.time-a.time > 3600) break;
        if ((end.state == BGCharging && b.percent < a.percent) ||
            (end.state == BGUnplugged && b.percent > a.percent)) break;
        first--;
    }
    double hours = (end.time-p[first].time)/3600;
    double delta = end.percent-p[first].percent;
    if (n-first < 3 || hours < 5.0/60 || fabs(delta) < 2) return none;
    double rate = delta/hours;
    if (!isfinite(bg_range(fabs(rate),0.25,160))) return none;
    double minutes = 60*(rate > 0 ? 100-end.percent : -end.percent)/rate;
    return (BGTrend){rate,bg_range(minutes,0,7*24*60)};
}
int bg_interval(int base, bool locked, int thermal, bool reduced, bool expensive) {
    int s = base < 15 ? 15 : base > 300 ? 300 : base;
    if (locked && s < 180) s = 180;
    if (reduced && s < 90) s = 90;
    if ((thermal >= 2 || expensive) && s < 300) s = 300;
    return s;
}
bool bg_attribute(double dt, double expected, const char *a, const char *b, bool unlocked) {
    return unlocked && dt > 0 && dt <= 2*expected+5 && dt <= 305 && a && *a && b && strcmp(a,b)==0;
}
