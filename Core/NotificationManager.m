#import "BG.h"
#import <UserNotifications/UserNotifications.h>
#import <AudioToolbox/AudioToolbox.h>
@interface UNUserNotificationCenter (BatteryGuardianIdentity)
- (instancetype)initWithBundleIdentifier:(NSString *)bundleIdentifier;
@end
static UNUserNotificationCenter *center(BOOL host){
    if(!host)return UNUserNotificationCenter.currentNotificationCenter;
    static UNUserNotificationCenter *nc;static dispatch_once_t once;
    dispatch_once(&once,^{
        UNUserNotificationCenter *obj=[UNUserNotificationCenter alloc];
        if(BGMethod(obj,@selector(initWithBundleIdentifier:),"@",@[@"@"]))nc=[obj initWithBundleIdentifier:BGID];
    });return nc;
}
void BGAlert(NSString *kind,NSString *message,NSDictionary *c,BOOL host){
    BGStore *s=BGStore.shared; BOOL rule=[kind hasPrefix:@"rule."];
    if(![c[@"notifications"] boolValue] || (!rule && ![c[@"alerts"] containsObject:kind]))return;
    NSString *key=[@"alert." stringByAppendingString:kind];double now=NSDate.date.timeIntervalSince1970;
    BOOL accepted=[s transaction:^BOOL{
        double old=[[s value:key] doubleValue];if(old>0 && now>=old && now-old<[c[@"cooldown"] doubleValue])return NO;
        if(![s put:@(now) key:key])return NO;[s event:@"alert" message:message];return YES;
    }];if(!accepted)return;
    UNUserNotificationCenter *nc=center(host);
    if(!nc){[s event:@"diagnostic" message:@"Alert saved. Notification delivery is unavailable."];return;}
    [nc getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings){
        if(settings.authorizationStatus!=UNAuthorizationStatusAuthorized && settings.authorizationStatus!=UNAuthorizationStatusProvisional)return;
        UNMutableNotificationContent *content=[UNMutableNotificationContent new];
        content.title=@"BatteryGuardian";content.body=BGL(message);
        int sound=[c[@"sound"] intValue];
        if(sound==1)content.sound=UNNotificationSound.defaultSound;
        if(sound==2)content.sound=[UNNotificationSound soundNamed:@"Guardian.wav"];
        if([c[@"vibration"] boolValue])AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
        [nc addNotificationRequest:[UNNotificationRequest requestWithIdentifier:NSUUID.UUID.UUIDString content:content trigger:nil] withCompletionHandler:^(NSError *err){
            if(err)[s event:@"diagnostic" message:@"iOS declined notification delivery."];
        }];
    }];
}
