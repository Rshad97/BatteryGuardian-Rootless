#ifdef BG_HOST_TESTS
#import <Foundation/Foundation.h>
#else
#import <UIKit/UIKit.h>
#endif
#import "Policy.h"
#import <math.h>
extern NSString * const BGID;
extern const char *BGChange;
extern const char *BGRefresh;
extern const char *BGRemoval;
NSString *BGL(NSString *s);
NSArray<NSString *> *BGProfiles(void);
NSArray<NSString *> *BGStates(void);
NSArray<NSString *> *BGThermals(void);
NSArray *BGLimits(void);
NSString *BGDirectory(void);
NSString *BGStamp(NSNumber *t);
NSString *BGFormat(id value, NSString *unit, NSInteger decimals);
double BGNum(id v);
void BGPut(NSMutableDictionary *d, NSString *key, double value);
@interface BGStore : NSObject
+ (instancetype)shared;
@property(nonatomic,readonly) BOOL available;
- (NSArray<NSDictionary *> *)rows:(NSString *)sql args:(NSArray *)args;
- (BOOL)exec:(NSString *)sql args:(NSArray *)args;
- (BOOL)transaction:(BOOL(^)(void))body;
- (id)value:(NSString *)key;
- (BOOL)put:(id)value key:(NSString *)key;
- (BOOL)record:(NSDictionary *)sample;
- (void)event:(NSString *)kind message:(NSString *)message;
- (void)prune:(NSInteger)days now:(double)now;
- (NSURL *)exportJSON:(BOOL)json error:(NSError **)error;
@end
NSDictionary *BGDefaults(void);
NSArray *BGTriggers(void);
NSArray *BGActions(void);
BOOL BGValidRule(NSDictionary *rule);
BOOL BGValidConfig(NSDictionary *settings);
NSDictionary *BGSettings(void);
BOOL BGSet(NSString *key, id value);
BOOL BGSetAll(NSDictionary *settings);
BOOL BGEditConfig(BOOL(^edit)(NSMutableDictionary *config));
BOOL BGMethod(id target, SEL selector, const char *result, NSArray<NSString *> *args);
id BGObject(id target, NSString *selector);
NSDictionary *BGHardware(void);
NSDictionary *BGContext(BOOL host, BOOL apps);
NSDictionary *BGPlan(NSDictionary *sample, NSDictionary *context, NSDictionary *config,
                     NSMutableDictionary *latches, double now);
void BGApply(NSDictionary *plan, NSDictionary *config, BOOL restoring);
BOOL BGLowPowerAvailable(void);
void BGAlert(NSString *kind, NSString *message, NSDictionary *config, BOOL host);
void BGStart(BOOL host);
void BGStop(void);
void BGStatus(NSDictionary *sample, NSDictionary *plan, NSDictionary *config, NSDictionary *context);

void BGChargingAndAlerts(NSDictionary *sample, NSDictionary *plan, NSDictionary *config, BOOL host);
