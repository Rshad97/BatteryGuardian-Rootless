#include "../Core/Policy.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <time.h>
static unsigned int checks;
#define CHECK(c) do { ++checks; assert(c); } while (0)
int main(void){
    CHECK(isnan(bg_range(NAN,0,100)));CHECK(isnan(bg_range(-1,0,100)));CHECK(bg_range(100,0,100)==100);
    CHECK(bg_signed_ma(4294967096.0)==-200);CHECK(bg_signed_ma(-200)==-200);CHECK(isnan(bg_signed_ma(65535)));
    CHECK(bg_watts(4000,1500)==6);CHECK(bg_watts(4000,-500)==-2);CHECK(isnan(bg_watts(0,200)));CHECK(isnan(bg_watts(4000,NAN)));
    CHECK(bg_health(3200,4000)==80);CHECK(isnan(bg_health(100,100)));CHECK(isnan(bg_health(3000,0)));
    CHECK(bg_threshold(30,30,3,false,false));CHECK(bg_threshold(31,30,3,false,true));CHECK(!bg_threshold(33,30,3,false,true));
    CHECK(bg_threshold(38,38,2,true,false));CHECK(bg_threshold(37,38,2,true,true));CHECK(!bg_threshold(36,38,2,true,true));
    CHECK(!bg_threshold(NAN,38,2,true,true));CHECK(bg_threshold(38,38,0,true,true));
    BGLatch l={0};CHECK(bg_event(&l,true,100,60));CHECK(!bg_event(&l,true,102,60));CHECK(!bg_event(&l,false,103,60));CHECK(!bg_event(&l,true,104,60));
    CHECK(!bg_event(&l,false,161,60));CHECK(bg_event(&l,true,162,60));
    CHECK(bg_in_window(0,1320,420));CHECK(bg_in_window(1320,1320,420));CHECK(!bg_in_window(420,1320,420));
    CHECK(bg_in_window(500,450,600));CHECK(!bg_in_window(600,450,600));CHECK(!bg_in_window(500,450,450));
    CHECK(bg_valid_limit(60));CHECK(bg_valid_limit(85));CHECK(bg_valid_limit(100));CHECK(!bg_valid_limit(75));
    CHECK(bg_plugged(BGPluggedIdle));CHECK(!bg_plugged(BGUnknown));
    BGPoint p[]={{1000,40,BGCharging},{1300,42,BGCharging},{1600,44,BGCharging}};
    BGTrend t=bg_trend(p,3,1600);CHECK(t.rate==24);CHECK(t.minutes==140);CHECK(isnan(bg_trend(p,2,1600).minutes));
    p[0].state=BGUnplugged;CHECK(isnan(bg_trend(p,3,1600).rate));p[0].state=BGCharging;
    p[1].percent=NAN;CHECK(isnan(bg_trend(p,3,1600).rate));
    BGPoint d[]={{100,55,BGUnplugged},{400,54,BGUnplugged},{700,53,BGUnplugged}};
    CHECK(bg_trend(d,3,700).rate==-12);CHECK(bg_trend(d,3,700).minutes==265);CHECK(isnan(bg_trend(d,3,699).minutes));
    d[2].time=3000;CHECK(isnan(bg_trend(d,3,3000).minutes));
    CHECK(bg_interval(1,false,0,false,false)==15);CHECK(bg_interval(30,true,0,false,false)>=180);
    CHECK(bg_interval(15,false,3,false,false)>=300);CHECK(bg_interval(60,false,0,true,false)>=90);
    CHECK(bg_interval(60,false,0,false,true)>=300);
    CHECK(bg_attribute(62,60,"a","a",true));CHECK(!bg_attribute(600,60,"a","a",true));
    CHECK(!bg_attribute(60,60,"a","b",true));CHECK(!bg_attribute(60,60,NULL,"b",true));CHECK(!bg_attribute(60,60,"a","a",false));
    volatile int observable=0;clock_t begin=clock();for(int i=0;i<1000000;i++)observable+=bg_interval(60,i%2,0,false,false);
    printf("%u policy assertions passed. 1M interval evaluations: %.2f ms host CPU (checksum %d).\n",checks,1000.0*(clock()-begin)/CLOCKS_PER_SEC,observable);
}
