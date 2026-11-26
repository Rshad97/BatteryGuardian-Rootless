#import "BG.h"
#import <objc/message.h>
#import <dlfcn.h>
static id controller(void){
    static id obj;static dispatch_once_t once;
    dispatch_once(&once,^{
        dlopen("/System/Library/PrivateFrameworks/LowPowerMode.framework/LowPowerMode",RTLD_LAZY|RTLD_LOCAL);
        obj=BGObject(NSClassFromString(@"_PMLowPowerMode"),@"sharedInstance");
    });return obj;
}
BOOL BGLowPowerAvailable(void){
    return BGMethod(controller(),NSSelectorFromString(@"setPowerMode:fromSource:"),"BOOL",@[@"q",@"@"]);
}
static BOOL same(NSNumber *a,NSNumber *b){return a && b && fabs(a.doubleValue-b.doubleValue)<0.012;}
static BOOL writeSetting(NSString *key, NSNumber *v){
    if([key isEqual:@"brightness"]){UIScreen.mainScreen.brightness=v.doubleValue;return same(@(UIScreen.mainScreen.brightness),v);}
    if(!BGLowPowerAvailable())return NO;
    SEL sel=NSSelectorFromString(@"setPowerMode:fromSource:");
    return ((BOOL(*)(id,SEL,long long,id))objc_msgSend)(controller(),sel,v.longLongValue,BGID);
}
// Persist ownership before changing a system setting. A user adjustment releases ownership
// for the rest of that rule's activation and is never overwritten during restoration.
static void reconcile(NSString *key,NSNumber *desired,NSNumber *current){
    BGStore *s=BGStore.shared; NSString *journal=[@"owner." stringByAppendingString:key];
    NSDictionary *j=[s value:journal];
    if(j && !desired){
        if(j[@"manual"] || !same(current,j[@"last"]) || writeSetting(key,j[@"before"]))[s put:nil key:journal];
        return;
    }
    if(!desired)return;
    if(j[@"manual"]){
        if(same(desired,j[@"target"]))return;
        if(![s put:nil key:journal])return;
        j=nil;
    }
    if(j && !same(current,j[@"last"])){
        [s put:@{@"manual":@YES,@"target":desired} key:journal];return;
    }
    NSNumber *before=j[@"before"] ?: current;
    NSNumber *target=[key isEqual:@"brightness"]?@(MIN(before.doubleValue,desired.doubleValue)):desired;
    if(same(current,target))return;
    NSDictionary *next=@{@"before":before,@"last":target,@"target":desired};
    if(![s put:next key:journal])return;
    if(!writeSetting(key,target)){
        [s put:j key:journal];[s event:@"diagnostic" message:@"The system declined a profile change."];
    }
}
void BGApply(NSDictionary *p,NSDictionary *c,BOOL restoring){
    NSNumber *cap=nil,*lpm=nil;
    if(!restoring && [c[@"allowBrightness"] boolValue] && [p[@"cap"] intValue]>=10)cap=@([p[@"cap"] doubleValue]/100);
    if(!restoring && [c[@"allowLPM"] boolValue] && [p[@"lpm"] intValue]>=0)lpm=p[@"lpm"];
    reconcile(@"brightness",cap,@(UIScreen.mainScreen.brightness));
    reconcile(@"lpm",lpm,@(NSProcessInfo.processInfo.lowPowerModeEnabled));
}
