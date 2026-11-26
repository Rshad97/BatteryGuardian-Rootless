#import "BG.h"
#import <IOKit/IOKitLib.h>
#import <ifaddrs.h>
#import <net/if.h>
#import <netinet/in.h>

static double metric(NSDictionary *d,NSString *key,double lo,double hi){
    id v=d[key];
    if(![v isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)v)==CFBooleanGetTypeID())return NAN;
    return bg_range([v doubleValue],lo,hi);
}
NSDictionary *BGHardware(void){
    NSMutableDictionary *s=[NSMutableDictionary dictionary];
    io_service_t battery=IOServiceGetMatchingService(MACH_PORT_NULL,IOServiceMatching("AppleSmartBattery"));
    if(!battery)return s;
    CFMutableDictionaryRef raw=NULL;
    kern_return_t rc=IORegistryEntryCreateCFProperties(battery,&raw,kCFAllocatorDefault,0);
    IOObjectRelease(battery);
    if(rc!=KERN_SUCCESS || !raw){if(raw)CFRelease(raw);return s;}
    NSDictionary *d=CFBridgingRelease(raw);
    BGPut(s,@"temp",metric(d,@"Temperature",-2000,8000)/100.0);
    BGPut(s,@"mv",metric(d,@"Voltage",2000,5500));
    NSNumber *ma=d[@"InstantAmperage"];
    if([ma isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)ma)!=CFBooleanGetTypeID()){
        double current=bg_signed_ma(ma.longLongValue); BGPut(s,@"ma",current);
        BGPut(s,@"watts",bg_watts(BGNum(s[@"mv"]),current));
    }
    NSDictionary *bd=[d[@"BatteryData"] isKindOfClass:NSDictionary.class]?d[@"BatteryData"]:@{};
    double design=metric(d,@"DesignCapacity",300,15000);
    if(!isfinite(design))design=metric(bd,@"DesignCapacity",300,15000);
    double full=metric(d,@"NominalChargeCapacity",300,15000);
    if(!isfinite(full))full=metric(d,@"AppleRawMaxCapacity",300,15000);
    BGPut(s,@"design",design);BGPut(s,@"full",full);BGPut(s,@"health",bg_health(full,design));
    double cycles=metric(d,@"CycleCount",0,20000);
    if(!isfinite(cycles))cycles=metric(bd,@"CycleCount",0,20000);
    if(cycles==floor(cycles))BGPut(s,@"cycles",cycles);
    if([d[@"ExternalConnected"] isKindOfClass:NSNumber.class]){
        if(![d[@"ExternalConnected"] boolValue])s[@"ioState"]=@(BGUnplugged);
        else if([d[@"FullyCharged"] boolValue])s[@"ioState"]=@(BGFull);
        else if([d[@"IsCharging"] isKindOfClass:NSNumber.class])s[@"ioState"]=@([d[@"IsCharging"] boolValue]?BGCharging:BGPluggedIdle);
    }
    return s;
}
static NSNumber *wifi(void){
    struct ifaddrs *list=NULL; if(getifaddrs(&list))return nil;
    BOOL yes=NO;
    for(struct ifaddrs *a=list;a;a=a->ifa_next){
        if(a->ifa_addr && !strcmp(a->ifa_name,"en0") && (a->ifa_flags&IFF_UP) && (a->ifa_flags&IFF_RUNNING) &&
           (a->ifa_addr->sa_family==AF_INET||a->ifa_addr->sa_family==AF_INET6)){yes=YES;break;}
    }
    freeifaddrs(list);return @(yes);
}
NSDictionary *BGContext(BOOL host,BOOL apps){
    NSMutableDictionary *c=[NSMutableDictionary dictionary];
    UIDevice *dev=UIDevice.currentDevice;
    BGPut(c,@"pct",round(bg_range(dev.batteryLevel,0,1)*100));
    static const BGCharge states[]={BGUnknown,BGUnplugged,BGCharging,BGFull};
    NSInteger b=dev.batteryState;
    c[@"state"]=@(b>=0 && b<4?states[b]:BGUnknown);
    NSInteger th=NSProcessInfo.processInfo.thermalState;if(th>=0 && th<=3)c[@"thermal"]=@(th);
    c[@"wifi"]=wifi();
    if(host){
        UIApplication *sb=UIApplication.sharedApplication;
        SEL lock=NSSelectorFromString(@"isLocked");
        if(BGMethod(sb,lock,"BOOL",@[])){ BOOL (*f)(id,SEL)=(void *)[sb methodForSelector:lock];c[@"locked"]=@(f(sb,lock));}
        if(apps && [c[@"locked"] isEqual:@NO]){
            id app=BGObject(sb,@"_accessibilityFrontMostApplication");
            id bundle=BGObject(app,@"bundleIdentifier"), name=BGObject(app,@"displayName");
            if([bundle isKindOfClass:NSString.class])c[@"app"]=bundle;
            if([name isKindOfClass:NSString.class])c[@"name"]=name;
        }
    }else{
        c[@"app"]=BGID;c[@"name"]=@"BatteryGuardian";c[@"locked"]=@NO;
    }
    return c;
}
