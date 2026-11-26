#import "BG.h"
#ifndef BG_HOST_TESTS
#import <rootless.h>
#endif
#import <objc/runtime.h>
#import <objc/message.h>
NSString * const BGID=@"com.rashad.batteryguardian";
const char *BGChange="com.rashad.batteryguardian.settings";
const char *BGRefresh="com.rashad.batteryguardian.refresh";
const char *BGRemoval="com.rashad.batteryguardian.remove";
NSString *BGDirectory(void) {
#ifdef BG_HOST_TESTS
 return NSProcessInfo.processInfo.environment[@"BG_TEST_DB"];
#else
 return @"/var/mobile/Library/BatteryGuardian";
#endif
 }
NSString *BGL(NSString *s) {
    #ifdef BG_HOST_TESTS
    return s;
#else
    static NSBundle *b; static dispatch_once_t once;
    dispatch_once(&once,^{ b=[NSBundle bundleWithPath:ROOT_PATH_NS(@"/Applications/BatteryGuardian.app")] ?: NSBundle.mainBundle; });
    return [b localizedStringForKey:s value:s table:nil];
#endif
}
NSArray *BGProfiles(void){return @[@"Balanced",@"Power Saving",@"Ultra Power Saving",@"Performance",@"Custom"];}
NSArray *BGStates(void){return @[@"Unavailable",@"Unplugged",@"Charging",@"Full",@"Connected, paused"];}
NSArray *BGThermals(void){return @[@"Normal",@"Elevated",@"High",@"Critical"];}
NSArray *BGLimits(void){return @[@60,@70,@80,@85,@90,@95,@100];}
double BGNum(id v){return [v isKindOfClass:NSNumber.class] ? [v doubleValue] : NAN;}
void BGPut(NSMutableDictionary *d, NSString *k, double v){if(isfinite(v)) d[k]=@(v);}
NSString *BGFormat(id v,NSString *unit,NSInteger digits){
    if (!isfinite(BGNum(v))) return BGL(@"Unavailable");
    NSNumberFormatter *f=[NSNumberFormatter new]; f.numberStyle=NSNumberFormatterDecimalStyle;
    f.maximumFractionDigits=digits; f.minimumFractionDigits=digits;
    return [NSString stringWithFormat:@"%@%@",[f stringFromNumber:v],unit];
}
NSString *BGStamp(NSNumber *t){
    if (!isfinite(BGNum(t))) return BGL(@"Unavailable");
    return [NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:t.doubleValue]
         dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle];
}
static BOOL matchType(const char *actual,const char *expected){
    if(!actual) return NO;
    while(*actual && strchr("rnNoORV",*actual)) actual++;
    if(!strcmp(expected,"BOOL")) return !strcmp(actual,"B") || !strcmp(actual,"c");
    if(!strcmp(expected,"@")) return actual[0]=='@' && actual[1]!='?';
    return !strcmp(actual,expected);
}
BOOL BGMethod(id target, SEL selector, const char *result, NSArray<NSString *> *args){
    if(!target || ![target respondsToSelector:selector])return NO;
    NSMethodSignature *s=[target methodSignatureForSelector:selector];
    if(!s || s.numberOfArguments!=args.count+2 || !matchType(s.methodReturnType,result)) return NO;
    for(NSUInteger i=0;i<args.count;i++)if(!matchType([s getArgumentTypeAtIndex:i+2],args[i].UTF8String))return NO;
    return YES;
}
id BGObject(id target,NSString *name){
    SEL sel=NSSelectorFromString(name);
    if(!BGMethod(target,sel,"@",@[]))return nil;
    return ((id(*)(id,SEL))objc_msgSend)(target,sel);
}
