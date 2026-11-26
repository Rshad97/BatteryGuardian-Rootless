#import "BG.h"
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <rootless.h>
#import <spawn.h>
extern char **environ;
@interface BGPrefsRoot : PSListController
@end
@implementation BGPrefsRoot
- (NSArray *)specifiers{
    if(_specifiers)return _specifiers;
    NSMutableArray *list=[NSMutableArray array];
    for(NSArray *item in @[@[@"Enable BatteryGuardian",@"enabled"],@[@"Background monitoring",@"background"]]){
        PSSpecifier *s=[PSSpecifier preferenceSpecifierNamed:BGL(item[0]) target:self set:@selector(setValue:specifier:) get:@selector(read:) detail:nil cell:PSSwitchCell edit:nil];
        [s setProperty:item[1] forKey:@"BGKey"];[list addObject:s];
    }
    NSArray *items=@[@[@"Monitoring and retention",@"settings"],@[@"Charging",@"charging"],@[@"Thermal",@"thermal"],
        @[@"Power profiles",@"profiles"],@[@"Application whitelist",@"apps"],@[@"Automation",@"rules"],@[@"Alerts",@"notifications"],
        @[@"Status bar",@"status"],@[@"Diagnostics and recovery",@"recovery"]];
    for(NSArray *r in items){
        PSSpecifier *s=[PSSpecifier preferenceSpecifierNamed:BGL(r[0]) target:self set:nil get:nil detail:nil cell:PSButtonCell edit:nil];
        s->action=@selector(open:);[s setProperty:r[1] forKey:@"route"];[list addObject:s];
    }
    PSSpecifier *r=[PSSpecifier preferenceSpecifierNamed:BGL(@"Restart SpringBoard") target:self set:nil get:nil detail:nil cell:PSButtonCell edit:nil];
    r->action=@selector(respring);[list addObject:r];
    PSSpecifier *version=[PSSpecifier preferenceSpecifierNamed:@"BatteryGuardian 1.0.0" target:self set:nil get:nil detail:nil cell:PSTitleValueCell edit:nil];[list addObject:version];
    _specifiers=list;return list;
}
- (id)read:(PSSpecifier *)s{return BGSettings()[[s propertyForKey:@"BGKey"]];}
- (void)setValue:(id)v specifier:(PSSpecifier *)s{BGSet([s propertyForKey:@"BGKey"],v);[self reloadSpecifier:s];}
- (void)open:(PSSpecifier *)s{
    NSURL *url=[NSURL URLWithString:[@"batteryguardian://" stringByAppendingString:[s propertyForKey:@"route"]]];
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}
- (void)respring{
    UIAlertController *a=[UIAlertController alertControllerWithTitle:BGL(@"Restart SpringBoard") message:BGL(@"The Home Screen will restart.") preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:BGL(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:BGL(@"Restart") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
        const char *p=ROOT_PATH("/usr/bin/sbreload");pid_t pid;char *const args[]={(char *)p,NULL};posix_spawn(&pid,p,NULL,NULL,args,environ);
    }]];[self presentViewController:a animated:YES completion:nil];
}
@end
