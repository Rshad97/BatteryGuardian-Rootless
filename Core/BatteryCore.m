#import "BG.h"
#import <notify.h>
#import <mach/mach.h>
#import <sys/resource.h>
static dispatch_queue_t worker;
static BOOL isHost, started, active, busy, ownsBatteryObservation, expensive, quarantined;
static NSUInteger generation;
static NSTimer *timer;static NSArray *observers;
static NSDictionary *config,*lastContext;
static NSMutableDictionary *latches;
static double lastKick,lastAt,lastUptime;
static int interval=60,slowCount;
static void sample(void);
static void reloadConfig(void);
static void schedule(int delay){
    [timer invalidate];timer=nil;
    if(active){timer=[NSTimer scheduledTimerWithTimeInterval:delay repeats:NO block:^(NSTimer *t){sample();}];timer.tolerance=MIN(15,delay*0.15);}
}
static void stopCollection(void){
    active=NO;generation++;[timer invalidate];timer=nil;
    for(id o in observers)[NSNotificationCenter.defaultCenter removeObserver:o];observers=nil;
    if(ownsBatteryObservation && !isHost)UIDevice.currentDevice.batteryMonitoringEnabled=NO;
    ownsBatteryObservation=NO;lastContext=nil;lastAt=lastUptime=0;
}
static void suspendModule(void){
    stopCollection();quarantined=YES;
    [BGStore.shared put:@YES key:@"suspended"];[BGStore.shared event:@"diagnostic" message:@"Monitoring suspended after a failure. Use Recovery in the app."];
    if(isHost)BGApply(@{},@{},YES);
}
static void guard(void(^body)(void)){
    @try{body();}@catch(NSException *e){@try{suspendModule();}@catch(NSException *ignored){}}
}
static double threadCPU(void){
    thread_basic_info_data_t i;mach_msg_type_number_t count=THREAD_BASIC_INFO_COUNT;
    mach_port_t p=mach_thread_self();kern_return_t r=thread_info(p,THREAD_BASIC_INFO,(thread_info_t)&i,&count);
    mach_port_deallocate(mach_task_self(),p);if(r!=KERN_SUCCESS)return NAN;
    return i.user_time.seconds+i.system_time.seconds+(i.user_time.microseconds+i.system_time.microseconds)/1e6;
}
static NSArray *sessionPoints(BGStore *db,double now){
    return [db rows:@"SELECT t,pct,state FROM (SELECT t,pct,state FROM samples WHERE t>=? ORDER BY t DESC LIMIT 256) ORDER BY t" args:@[@(now-3600)]];
}
static void computeTrend(NSMutableDictionary *s,BGStore *db){
    double now=BGNum(s[@"t"]);NSArray *recent=sessionPoints(db,now);BGPoint p[257];size_t n=0;
    for(NSDictionary *r in recent)p[n++]=(BGPoint){BGNum(r[@"t"]),BGNum(r[@"pct"]),[r[@"state"] intValue]};
    p[n++]=(BGPoint){now,BGNum(s[@"pct"]),[s[@"state"] intValue]};
    BGTrend tr=bg_trend(p,n,now);BGPut(s,@"rate",tr.rate);BGPut(s,@"eta",tr.minutes);
}
static void sample(void){
    if(!active)return;
    if(busy){schedule(5);return;}
    double up=NSProcessInfo.processInfo.systemUptime;
    if(lastKick>0 && up-lastKick<5){schedule(5);return;}
    lastKick=up;busy=YES;NSUInteger token=generation;
    NSDictionary *c=config;BOOL host=isHost;
    BOOL wantApps=[c[@"trackApps"] boolValue] || [c[@"whitelist"] count] || [c[@"allowBrightness"] boolValue] || [c[@"allowLPM"] boolValue];
    for(NSDictionary *r in c[@"rules"])if([r[@"enabled"] boolValue] && [r[@"kind"] intValue]==4)wantApps=YES;
    NSDictionary *ctx=BGContext(host,wantApps);double now=NSDate.date.timeIntervalSince1970;
    dispatch_async(worker,^{@autoreleasepool{@try{
        double cpu=threadCPU(),start=NSProcessInfo.processInfo.systemUptime;
        NSMutableDictionary *s=[BGHardware() mutableCopy];
        s[@"t"]=@(now);s[@"source"]=host?@"SpringBoard":@"App";s[@"pct"]=ctx[@"pct"];s[@"thermal"]=ctx[@"thermal"];
        s[@"state"]=s[@"ioState"] ?: ctx[@"state"];[s removeObjectForKey:@"ioState"];
        computeTrend(s,BGStore.shared);
        double elapsed=NSProcessInfo.processInfo.systemUptime-start;
        BGPut(s,@"workerCPUms",(threadCPU()-cpu)*1000);BGPut(s,@"workerWallMs",elapsed*1000);
        dispatch_async(dispatch_get_main_queue(),^{guard(^{
            busy=NO;
            if(token!=generation || !active){if(active)sample();return;}
            BGStore *db=BGStore.shared;NSDictionary *previous=[latches copy];
            NSDictionary *plan=BGPlan(s,ctx,c,latches,now);
            if(![previous isEqual:latches])[db put:latches key:@"latches"];
            s[@"profile"]=plan[@"profile"];s[@"thermalProtection"]=plan[@"thermalProtection"];
            slowCount=elapsed>0.15?slowCount+1:0;
            if(slowCount>=3 && !expensive){expensive=YES;[db event:@"diagnostic" message:@"Sampling slowed after three expensive reads."];}
            interval=bg_interval([c[@"interval"] intValue],host && ![ctx[@"locked"] isEqual:@NO],[s[@"thermal"] intValue],[plan[@"reduced"] boolValue],expensive);
            s[@"interval"]=@(interval);
            if(![db record:s] || ![db put:s key:@"latest"]){suspendModule();return;}
            if([c[@"trackApps"] boolValue] && [c[@"apps"] containsObject:ctx[@"app"] ?: @""] &&
                [lastContext[@"locked"] isEqual:@NO] && [ctx[@"locked"] isEqual:@NO] &&
                fabs((now-lastAt)-(up-lastUptime))<5 &&
                bg_attribute(up-lastUptime,[lastContext[@"interval"] doubleValue],[lastContext[@"app"] UTF8String],[ctx[@"app"] UTF8String],YES))
                [db exec:@"INSERT INTO activity(t,bundle,name,seconds) VALUES(?,?,?,?)"
                    args:@[@(now),ctx[@"app"],ctx[@"name"] ?: ctx[@"app"],@(up-lastUptime)]];
            NSMutableDictionary *last=[ctx mutableCopy];last[@"interval"]=@(interval);lastContext=last;lastAt=now;lastUptime=up;
            if(host)BGApply(plan,c,NO);
            if(host)BGStatus(s,plan,c,ctx);
            BGChargingAndAlerts(s,plan,c,host);
            double prune=[[db value:@"pruned"] doubleValue];
            if(now-prune>=86400 || now<prune){
                [db prune:[c[@"retention"] integerValue] now:now];
                NSDictionary *prior=[db rows:@"SELECT AVG(health) h FROM samples WHERE health IS NOT NULL AND t BETWEEN ? AND ? HAVING COUNT(DISTINCT CAST(t/86400 AS INTEGER))>=2" args:@[@(now-30*86400),@(now-7*86400)]].firstObject;
                if(BGNum(prior[@"h"])-BGNum(s[@"health"])>=5)BGAlert(@"health",@"Estimated capacity fell by at least five points.",c,host);
                [db put:@(now) key:@"pruned"];
            }
            if([c[@"diagnostics"] boolValue] && now-[[db value:@"lastDiagnostic"] doubleValue]>=1800){
                [db event:@"diagnostic" message:[NSString stringWithFormat:BGL(@"Sensor read %.1f ms · next sample %d s"),elapsed*1000,interval]];
                [db put:@(now) key:@"lastDiagnostic"];
            }
            notify_post(BGRefresh);schedule(interval);
        });});
    }@catch(NSException *e){dispatch_async(dispatch_get_main_queue(),^{busy=NO;guard(^{suspendModule();});});}}});
}
static void reloadConfig(void){
    NSDictionary *newConfig=BGSettings();BOOL was=active;
    BOOL suspended=[[BGStore.shared value:@"suspended"] boolValue];
    if(!suspended)quarantined=NO;
    stopCollection();config=newConfig;
    if(isHost){BGStatus(nil,nil,@{},@{});if([[BGStore.shared value:@"removing"] boolValue] || suspended ||
        ![config[@"enabled"] boolValue] || ![config[@"background"] boolValue])BGApply(@{},@{},YES);}
    if(!BGStore.shared.available || ![config[@"enabled"] boolValue] || suspended || quarantined ||
       [[BGStore.shared value:@"removing"] boolValue] || [config[@"background"] boolValue]!=isHost || (!isHost && !started))return;
    if(isHost && !was){
        NSDictionary *g=[BGStore.shared value:@"startup"];double n=NSDate.date.timeIntervalSince1970;
        int count=g && n-[g[@"time"] doubleValue]>=0 && n-[g[@"time"] doubleValue]<180?[g[@"count"] intValue]+1:1;
        if(count>=3){suspendModule();return;}
        [BGStore.shared put:@{@"count":@(count),@"time":@(n)} key:@"startup"];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,180*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(active)[BGStore.shared put:nil key:@"startup"];});
    }
    active=YES;latches=[[BGStore.shared value:@"latches"] mutableCopy] ?: [NSMutableDictionary dictionary];
    if(!UIDevice.currentDevice.batteryMonitoringEnabled){UIDevice.currentDevice.batteryMonitoringEnabled=YES;ownsBatteryObservation=YES;}
    NSMutableArray *os=[NSMutableArray array];
    for(NSString *name in @[UIDeviceBatteryLevelDidChangeNotification,UIDeviceBatteryStateDidChangeNotification,
            NSProcessInfoThermalStateDidChangeNotification,NSProcessInfoPowerStateDidChangeNotification])
        [os addObject:[NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){guard(^{sample();});}]];
    observers=os;sample();
}
void BGStart(BOOL host){
    isHost=host;started=YES;
    static dispatch_once_t once;dispatch_once(&once,^{
        worker=dispatch_queue_create("com.rashad.batteryguardian.sensors",DISPATCH_QUEUE_SERIAL);
        int a,b;notify_register_dispatch(BGChange,&a,dispatch_get_main_queue(),^(int token){guard(^{reloadConfig();});});
        notify_register_dispatch(BGRemoval,&b,dispatch_get_main_queue(),^(int token){guard(^{reloadConfig();});});
        if(host){for(NSString *key in @[@"com.apple.springboard.lockstate",@"com.apple.springboard.frontmostApplicationChanged"]){
            int t;notify_register_dispatch(key.UTF8String,&t,dispatch_get_main_queue(),^(int token){guard(^{sample();});});}}
    });
    guard(^{reloadConfig();});
}
void BGStop(void){started=NO;stopCollection();}
