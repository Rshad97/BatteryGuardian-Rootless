#pragma once
#include <stdbool.h>
#include <stddef.h>
typedef enum { BGUnknown, BGUnplugged, BGCharging, BGFull, BGPluggedIdle } BGCharge;
typedef enum { BGBalanced, BGSaving, BGUltra, BGPerformance, BGCustom, BGProfileCount } BGProfile;
typedef struct { bool latched; double lastFire; } BGLatch;
typedef struct { double time, percent; BGCharge state; } BGPoint;
typedef struct { double rate, minutes; } BGTrend;
double bg_range(double value, double low, double high);
double bg_signed_ma(double value);
double bg_watts(double millivolts, double milliamps);
double bg_health(double full, double design);
bool bg_threshold(double value, double trip, double margin, bool above, bool previous);
bool bg_event(BGLatch *state, bool match, double now, double cooldown);
bool bg_in_window(int minute, int start, int end);
bool bg_valid_limit(int limit);
bool bg_plugged(BGCharge state);
BGTrend bg_trend(const BGPoint *points, size_t count, double now);
int bg_interval(int requested, bool locked, int thermal, bool reduced, bool expensive);
bool bg_attribute(double elapsed, double expected, const char *previous, const char *current, bool unlocked);
