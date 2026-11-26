#import "Panel.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <UserNotifications/UserNotifications.h>
#import <notify.h>
static NSArray *indices(NSArray *a){NSMutableArray *n=[NSMutableArray array];for(NSUInteger i=0;i<a.count;i++)[n addObject:@(i)];return n;}
static NSString *clockText(NSNumber *v){return [NSString stringWithFormat:@"%02d:%02d",v.intValue/60,v.intValue%60];}
@implementation BGPanel (Manage)
- (void)ids:(NSString *)key config:(NSDictionary *)c title:(NSString *)title{
    __weak BGPanel *w=self;[self section:title];
    for(NSString *ident in c[key]){
        [self row:ident value:BGL(@"Tap to remove") action:^{
            if(!BGEditConfig(^BOOL(NSMutableDictionary *d){NSMutableArray *a=[d[key] mutableCopy];[a removeObject:ident];d[key]=a;return YES;}))[w info:@"Storage unavailable"];
            [w render];
        }];
    }
    [self row:@"Add bundle identifier" value:@"com.example.app" action:^{[w input:title value:@"" numeric:NO apply:^(NSString *v){
        BOOL ok=BGEditConfig(^BOOL(NSMutableDictionary *d){NSMutableArray *a=[d[key] mutableCopy];if(![a containsObject:v])[a addObject:v];d[key]=a;return YES;});
        if(!ok)[w info:@"Invalid bundle identifier"];[w render];
    }];}];
}
- (void)timeKey:(NSString *)k title:(NSString *)title config:(NSDictionary *)c{
    __weak BGPanel *w=self;[self row:title value:clockText(c[k]) action:^{[w input:BGL(@"Local time (HH:MM)") value:clockText(c[k]) numeric:NO apply:^(NSString *v){
        NSArray *a=[v componentsSeparatedByString:@":"];
        NSRegularExpression *re=[NSRegularExpression regularExpressionWithPattern:@"^([01]?[0-9]|2[0-3]):[0-5][0-9]$" options:0 error:nil];
        if(a.count!=2||![re numberOfMatchesInString:v options:0 range:NSMakeRange(0,v.length)]){[w info:@"Invalid value"];return;}
        [w save:k value:@([a[0] intValue]*60+[a[1] intValue])];
    }];}];
}
- (void)policy:(NSInteger)index config:(NSDictionary *)c{
    NSDictionary *p=c[@"policies"][index];__weak BGPanel *w=self;
    for(NSArray *r in @[@[@"Brightness cap",@"cap",@[@"System",@"15%",@"25%",@"35%",@"50%",@"70%",@"90%"],@[@0,@15,@25,@35,@50,@70,@90]],
        @[@"Low Power Mode",@"lpm",@[@"System",@"Off",@"On"],@[@(-1),@0,@1]],@[@"Reduce monitor activity",@"reduced",@[@"Off",@"On"],@[@0,@1]]]){
        NSArray *values=r[3],*labels=r[2];id current=p[r[1]];NSUInteger j=[values indexOfObject:current];
        [self row:r[0] value:j<labels.count?BGL(labels[j]):[current description] action:^{[w choose:r[0] labels:labels values:values current:current apply:^(id v){
            BOOL ok=BGEditConfig(^BOOL(NSMutableDictionary *d){NSMutableArray *arr=[d[@"policies"] mutableCopy];NSMutableDictionary *settings=[arr[index] mutableCopy];settings[r[1]]=v;arr[index]=settings;d[@"policies"]=arr;return YES;});
            if(!ok)[w info:@"Invalid value"];[w render];
        }];}];
    }
}
- (void)manage:(NSDictionary *)c latest:(NSDictionary *)s{
    __weak BGPanel *w=self;NSString *page=self.page;
    if([page isEqual:@"Settings"]){
        [self toggle:@"Enable BatteryGuardian" key:@"enabled" config:c];[self toggle:@"Background monitoring" key:@"background" config:c];
        [self select:@"Monitoring interval (seconds)" key:@"interval" labels:@[@15,@30,@60,@120,@300] values:@[@15,@30,@60,@120,@300] config:c];
        [self select:@"Retention (days)" key:@"retention" labels:@[@1,@7,@30,@90,@365,@3650] values:@[@1,@7,@30,@90,@365,@3650] config:c];
        [self toggle:@"Diagnostic mode" key:@"diagnostics" config:c];
        [self section:@"Settings backup"];
        [self row:@"Export settings" value:nil action:^{NSData *d=[NSJSONSerialization dataWithJSONObject:BGSettings() options:NSJSONWritingPrettyPrinted error:nil];
            NSURL *u=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"BatteryGuardian-settings-%@.json",NSUUID.UUID.UUIDString]]];
            if([d writeToURL:u atomically:YES])[w share:u remove:YES];else [w info:@"Export failed"];
        }];
        [self row:@"Import settings" value:nil action:^{UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];p.delegate=w;[w presentViewController:p animated:YES completion:nil];}];
        [self row:@"Reset to defaults" value:nil action:^{[w choose:@"Reset settings and restore managed changes?" labels:@[@"Reset"] values:@[@1] current:nil apply:^(id v){if(!BGSetAll(BGDefaults()))[w info:@"Storage unavailable"];[w render];}];}];
        [self row:@"Version" value:@"1.0.0" action:nil];
    }else if([page isEqual:@"Charging"]){
        [self section:@"Notification-based charging limits"];[self select:@"Charge reminder (%)" key:@"chargeLimit" labels:BGLimits() values:BGLimits() config:c];
        [self toggle:@"Overnight reminder" key:@"overnight" config:c];if([c[@"overnight"] boolValue]){
            [self select:@"Overnight limit (%)" key:@"nightLimit" labels:BGLimits() values:BGLimits() config:c];
            [self timeKey:@"nightStart" title:@"Start" config:c];[self timeKey:@"nightEnd" title:@"End" config:c];
        }
        [self toggle:@"Skip reminders until unplugged" key:@"skipCharge" config:c];
        [self row:@"Battery temperature" value:BGFormat(s[@"temp"],@" °C",1) action:nil];
        [self row:@"Estimated time to full" value:BGFormat([s[@"state"] intValue]==BGCharging?s[@"eta"]:nil,BGL(@" min"),0) action:nil];
        [self link:@"Charging sessions"];[self link:@"Alerts"];
    }else if([page isEqual:@"Thermal"]){
        [self row:@"System thermal state" value:s[@"thermal"]?BGL(BGThermals()[[s[@"thermal"] intValue]]):BGL(@"Unavailable") action:nil];
        [self row:@"Battery temperature" value:BGFormat(s[@"temp"],@" °C",1) action:nil];
        [self select:@"Notify from level" key:@"thermalMin" labels:BGThermals() values:indices(BGThermals()) config:c];
        [self toggle:@"Mitigate High and Critical states" key:@"thermalMitigation" config:c];
        [self link:@"Power profiles"];[self link:@"Automation"];
    }else if([page isEqual:@"Power profiles"]){
        [self select:@"Default profile" key:@"profile" labels:BGProfiles() values:indices(BGProfiles()) config:c];
        [self section:@"Permissions for background profiles"];[self toggle:@"Allow brightness changes" key:@"allowBrightness" config:c];
        if(BGLowPowerAvailable())[self toggle:@"Allow Low Power Mode changes" key:@"allowLPM" config:c];
        else [self row:@"Low Power Mode control" value:BGL(@"Unavailable") action:nil];
        [self section:@"Edit profiles"];for(NSString *x in BGProfiles())[self link:x];
    }else if([BGProfiles() containsObject:page]){[self policy:[BGProfiles() indexOfObject:page] config:c];
    }else if([page isEqual:@"Automation"]){
        for(NSDictionary *r in c[@"rules"]){[self row:BGTriggers()[[r[@"kind"] intValue]] value:[NSString stringWithFormat:@"%@ · %@",[r[@"value"] description],BGL(BGActions()[[r[@"action"] intValue]])] action:^{[w showRule:r];}];}
        [self row:@"Add rule" value:nil action:^{[w showRule:nil];}];
    }else if([page isEqual:@"Application usage"]){
        [self toggle:@"Record selected foreground apps" key:@"trackApps" config:c];
        [self row:@"Coverage" value:BGL(@"Observed unlocked foreground intervals. Cross-app CPU, background time, network and energy are unavailable.") action:nil];
        [self ids:@"apps" config:c title:@"Apps to measure"];[self ids:@"whitelist" config:c title:@"Application whitelist"];
        [self link:@"Foreground ranking"];
    }else if([page isEqual:@"Foreground ranking"]){
        NSArray *apps=[BGStore.shared rows:@"SELECT bundle,MAX(name) name,SUM(seconds)/60 minutes FROM activity GROUP BY bundle ORDER BY minutes DESC LIMIT 80" args:@[]];
        if(!apps.count)[self row:@"No observations yet" value:nil action:nil];
        for(NSDictionary *r in apps)[self row:r[@"name"] value:[NSString stringWithFormat:@"%@ · %@",r[@"bundle"],BGFormat(r[@"minutes"],BGL(@" min"),1)] action:nil];
    }else if([page isEqual:@"Status bar"]){
        [self toggle:@"Show in available status bar space" key:@"status" config:c];
        NSArray *f=@[@"Battery temperature",@"Battery current",@"Net battery power",@"Estimated remaining use",@"Active profile",@"System thermal state"];
        [self select:@"Indicator" key:@"statusField" labels:f values:indices(f) config:c];
        [self select:@"Position" key:@"statusSide" labels:@[@"Left",@"Right"] values:@[@0,@1] config:c];
        [self select:@"Font size" key:@"statusSize" labels:@[@7,@8,@9,@10,@11,@12] values:@[@7,@8,@9,@10,@11,@12] config:c];
        [self select:@"Text color" key:@"statusColor" labels:@[@"Automatic",@"Teal",@"White",@"Orange"] values:@[@0,@1,@2,@3] config:c];
    }else if([page isEqual:@"Alerts"]){
        [self toggle:@"Enable alerts" key:@"notifications" config:c];
        [self row:@"Request notification permission" value:nil action:^{[UNUserNotificationCenter.currentNotificationCenter requestAuthorizationWithOptions:UNAuthorizationOptionAlert|UNAuthorizationOptionSound completionHandler:^(BOOL ok,NSError *err){
            dispatch_async(dispatch_get_main_queue(),^{[w info:ok?@"Notifications authorized":@"Review notification permission in iOS Settings"];});}];}];
        [self select:@"Warning sound" key:@"sound" labels:@[@"Silent",@"System",@"Guardian chime"] values:@[@0,@1,@2] config:c];
        [self toggle:@"Vibration" key:@"vibration" config:c];
        NSArray *seconds=@[@60,@180,@300,@900,@1800,@3600];[self select:@"Cooldown (seconds)" key:@"cooldown" labels:seconds values:seconds config:c];
        NSArray *names=@[@"Charge limit",@"Charging completion",@"Thermal warnings",@"Low battery",@"Charging interruptions",@"Rapid discharge",@"Health changes",@"Profile changes"];
        NSArray *keys=BGDefaults()[@"alerts"];
        for(NSUInteger i=0;i<keys.count;i++){NSString *key=keys[i];BOOL on=[c[@"alerts"] containsObject:key];[self row:names[i] value:BGL(on?@"On":@"Off") action:^{
            BGEditConfig(^BOOL(NSMutableDictionary *d){NSMutableArray *a=[d[@"alerts"] mutableCopy];if([a containsObject:key])[a removeObject:key];else [a addObject:key];d[@"alerts"]=a;return YES;});[w render];
        }];}[self link:@"Alert history"];
    }else if([page isEqual:@"Recovery"]){
        [self row:@"Observer state" value:BGL([[BGStore.shared value:@"suspended"] boolValue]?@"Suspended":@"Ready") action:nil];
        [self row:@"Restore settings and disable monitoring" value:nil action:^{BGSet(@"enabled",@NO);BGApply(@{},@{},YES);[w render];}];
        [self row:@"Clear suspension" value:nil action:^{BGStore *db=BGStore.shared;[db transaction:^BOOL{return [db put:nil key:@"startup"] && [db put:nil key:@"suspended"];}];notify_post(BGChange);[w render];}];
        [self row:@"Sensor worker CPU per sample" value:BGFormat(s[@"workerCPUms"],@" ms",2) action:nil];
        [self row:@"Sensor worker elapsed time" value:BGFormat(s[@"workerWallMs"],@" ms",2) action:nil];
        [self row:@"Actual sampling interval" value:BGFormat(s[@"interval"],@" s",0) action:nil];
        [self link:@"Diagnostic log"];
    }
}
- (void)showRule:(NSDictionary *)rule{
    BGRuleEditor *e=[BGRuleEditor page:@"Rule"];e.original=rule[@"id"];
    e.draft=[(rule ?: @{@"id":NSUUID.UUID.UUIDString,@"enabled":@YES,@"kind":@0,@"value":@30,@"end":@0,@"action":@0,@"arg":@1,@"priority":@50,@"margin":@3,@"cooldown":@180}) mutableCopy];
    [self.navigationController pushViewController:e animated:YES];
}
@end
