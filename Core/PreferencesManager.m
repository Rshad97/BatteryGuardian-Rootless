#import "BG.h"
#import <notify.h>
static BOOL number(id x,double lo,double hi){return isfinite(bg_range(BGNum(x),lo,hi));}
static BOOL integer(id x,int lo,int hi){return number(x,lo,hi) && floor(BGNum(x))==BGNum(x);}
static BOOL flag(id x){return integer(x,0,1);}
static BOOL shortText(id x,NSUInteger length){return [x isKindOfClass:NSString.class] && [x length]>0 && [x length]<=length;}
static BOOL bundleID(id x){
    if(!shortText(x,180)||![x containsString:@"."])return NO;
    static NSCharacterSet *bad; static dispatch_once_t once;
    dispatch_once(&once,^{bad=[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_"] invertedSet];});
    return [x rangeOfCharacterFromSet:bad].location==NSNotFound;
}
NSArray *BGTriggers(void){return @[@"Battery at or below",@"Temperature at or above",@"Charging state",@"Time window",@"Foreground app",@"Wi-Fi connected",@"Screen locked",@"Thermal level at or above"];}
NSArray *BGActions(void){return @[@"Activate profile",@"Brightness cap",@"Low Power Mode",@"Notify",@"Play warning",@"Reduce monitor activity",@"Restore settings"];}
static NSDictionary *rule(NSString *ident,int level,int profile,int priority){
    return @{@"id":ident,@"enabled":@YES,@"kind":@0,@"value":@(level),@"end":@0,@"action":@0,
             @"arg":@(profile),@"priority":@(priority),@"margin":@3,@"cooldown":@180};
}
NSDictionary *BGDefaults(void){
    return @{@"enabled":@YES,@"background":@NO,@"interval":@60,@"profile":@0,
        @"quickLPM":@(-1),@"allowBrightness":@NO,@"allowLPM":@NO,@"thermalMitigation":@NO,@"thermalMin":@2,
        @"chargeLimit":@80,@"overnight":@NO,@"nightLimit":@80,@"nightStart":@1320,@"nightEnd":@420,
        @"notifications":@YES,@"sound":@1,@"vibration":@NO,@"cooldown":@900,@"retention":@90,
        @"alerts":@[@"limit",@"full",@"thermal",@"low",@"interruption",@"discharge",@"health",@"profile"],
        @"skipCharge":@NO,@"diagnostics":@NO,@"trackApps":@NO,@"apps":@[],@"whitelist":@[],
        @"status":@NO,@"statusField":@0,@"statusSize":@8,@"statusColor":@0,@"statusSide":@0,
        @"policies":@[
            @{@"cap":@0,@"lpm":@(-1),@"reduced":@NO},@{@"cap":@50,@"lpm":@1,@"reduced":@YES},
            @{@"cap":@25,@"lpm":@1,@"reduced":@YES},@{@"cap":@0,@"lpm":@(-1),@"reduced":@NO},
            @{@"cap":@0,@"lpm":@(-1),@"reduced":@NO}],
        @"rules":@[rule(@"low-30",30,BGSaving,30),rule(@"low-10",10,BGUltra,60)]};
}
BOOL BGValidRule(NSDictionary *r){
    if(![r isKindOfClass:NSDictionary.class] || r.count!=10 || !shortText(r[@"id"],80) || !flag(r[@"enabled"]) ||
       !integer(r[@"kind"],0,7)||!integer(r[@"action"],0,6)||!integer(r[@"priority"],0,100)||
       !integer(r[@"cooldown"],0,86400)||!number(r[@"margin"],0,10)||!integer(r[@"end"],0,1439))return NO;
    id v=r[@"value"], a=r[@"arg"];
    switch([r[@"kind"] intValue]){
        case 0: if(!integer(v,0,100))return NO;break;
        case 1: if(!number(v,30,50))return NO;break;
        case 2: if(!integer(v,1,4))return NO;break;
        case 3: if(!integer(v,0,1439) || [v isEqual:r[@"end"]])return NO;break;
        case 4: if(!bundleID(v))return NO;break;
        case 5: case 6: if(!flag(v))return NO;break;
        case 7: if(!integer(v,0,3))return NO;break;
    }
    switch([r[@"action"] intValue]){
        case 0:return integer(a,0,4);case 1:return integer(a,10,100);case 2:return flag(a);
        case 3:case 4:return shortText(a,180);
        default:return integer(a,0,0);
    }
}
BOOL BGValidConfig(NSDictionary *c){
    NSDictionary *d=BGDefaults();
    if(![c isKindOfClass:NSDictionary.class] || ![[NSSet setWithArray:c.allKeys] isEqual:[NSSet setWithArray:d.allKeys]])return NO;
    for(NSString *k in @[@"enabled",@"background",@"allowBrightness",@"allowLPM",@"thermalMitigation",@"overnight",@"notifications",@"vibration",@"skipCharge",@"diagnostics",@"trackApps",@"status"])
        if(!flag(c[k]))return NO;
    if(!integer(c[@"quickLPM"],-1,1)||!integer(c[@"profile"],0,4)||!integer(c[@"interval"],15,300)||!integer(c[@"retention"],1,3650)||
       !integer(c[@"chargeLimit"],60,100)||!integer(c[@"nightLimit"],60,100)||
       !bg_valid_limit([c[@"chargeLimit"] intValue])||!bg_valid_limit([c[@"nightLimit"] intValue])||
       !integer(c[@"nightStart"],0,1439)||!integer(c[@"nightEnd"],0,1439)||[c[@"nightStart"] isEqual:c[@"nightEnd"]]||
       !integer(c[@"thermalMin"],0,3)||!integer(c[@"cooldown"],60,86400)||!integer(c[@"sound"],0,2)||
       !integer(c[@"statusField"],0,5)||!integer(c[@"statusSize"],7,12)||!integer(c[@"statusSide"],0,1)||!integer(c[@"statusColor"],0,3))return NO;
    for(NSString *k in @[@"apps",@"whitelist"]){
        if(![c[k] isKindOfClass:NSArray.class]||[c[k] count]>80)return NO;
        for(id x in c[k])if(!bundleID(x))return NO;
    }
    if(![c[@"policies"] isKindOfClass:NSArray.class]||[c[@"policies"] count]!=5)return NO;
    for(id p in c[@"policies"]){
        if(![p isKindOfClass:NSDictionary.class]||[p count]!=3||!integer(p[@"cap"],0,100)||
           ([p[@"cap"] intValue]>0 && [p[@"cap"] intValue]<10)||!integer(p[@"lpm"],-1,1)||!flag(p[@"reduced"]))return NO;
    }
    if(![c[@"alerts"] isKindOfClass:NSArray.class]||[c[@"alerts"] count]>8 ||
       ![[NSSet setWithArray:c[@"alerts"]] isSubsetOfSet:[NSSet setWithArray:d[@"alerts"]]])return NO;
    if(![c[@"rules"] isKindOfClass:NSArray.class]||[c[@"rules"] count]>64)return NO;
    NSMutableSet *ids=[NSMutableSet set];
    for(id r in c[@"rules"]){if(!BGValidRule(r)||[ids containsObject:r[@"id"]])return NO;[ids addObject:r[@"id"]];}
    return YES;
}
NSDictionary *BGSettings(void){
    id c=[BGStore.shared value:@"settings"];
    if(!c)return BGDefaults();
    return BGValidConfig(c)?c:({NSMutableDictionary *safe=[BGDefaults() mutableCopy];safe[@"enabled"]=@NO;safe;});
}
BOOL BGEditConfig(BOOL(^edit)(NSMutableDictionary *)){
    BGStore *s=BGStore.shared;
    BOOL ok=[s transaction:^BOOL{
        NSMutableDictionary *c=[BGSettings() mutableCopy];
        return edit(c) && BGValidConfig(c) && [s put:c key:@"settings"];
    }];
    if(ok)notify_post(BGChange);return ok;
}
BOOL BGSet(NSString *key,id value){return BGEditConfig(^BOOL(NSMutableDictionary *c){if(!c[key]||!value)return NO;c[key]=value;return YES;});}
BOOL BGSetAll(NSDictionary *c){
    if(!BGValidConfig(c))return NO;
    return BGEditConfig(^BOOL(NSMutableDictionary *d){[d setDictionary:c];return YES;});
}
