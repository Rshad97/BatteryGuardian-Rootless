#import "Panel.h"
@implementation BGRuleEditor
- (void)pick:(NSString *)title key:(NSString *)key labels:(NSArray *)labels values:(NSArray *)values{
    __weak BGRuleEditor *w=self;id original=self.draft[key];NSUInteger n=[values indexOfObject:original];
    [self row:title value:n<labels.count?BGL([labels[n] description]):[original description] action:^{
        [w choose:title labels:labels values:values current:original apply:^(id v){
            w.draft[key]=v;
            if([key isEqual:@"kind"]){NSInteger k=[v integerValue];w.draft[@"value"]=@[@30,@38,@2,@1320,@"com.example.game",@1,@1,@2][k];w.draft[@"end"]=k==3?@420:@0;}
            if([key isEqual:@"action"])w.draft[@"arg"]=@[@1,@40,@1,BGL(@"Battery warning"),BGL(@"Battery warning"),@0,@0][[v integerValue]];
            [w render];
        }];
    }];
}
- (void)field:(NSString *)title key:(NSString *)key numeric:(BOOL)numeric{
    __weak BGRuleEditor *w=self;[self row:title value:[self.draft[key] description] action:^{[w input:title value:[w.draft[key] description] numeric:numeric apply:^(id v){w.draft[key]=v;[w render];}];}];
}
- (void)buildWith:(NSDictionary *)c latest:(NSDictionary *)s{
    __weak BGRuleEditor *w=self;NSDictionary *d=self.draft;if(!d)return;
    [self section:@"If"];[self pick:@"Trigger" key:@"kind" labels:BGTriggers() values:@[@0,@1,@2,@3,@4,@5,@6,@7]];
    int k=[d[@"kind"] intValue],a=[d[@"action"] intValue];
    if(k==2)[self pick:@"Charging state" key:@"value" labels:[BGStates() subarrayWithRange:NSMakeRange(1,4)] values:@[@1,@2,@3,@4]];
    else if(k==7)[self pick:@"Thermal level" key:@"value" labels:BGThermals() values:@[@0,@1,@2,@3]];
    else if(k==5||k==6)[self pick:@"Value" key:@"value" labels:@[@"No",@"Yes"] values:@[@0,@1]];
    else [self field:k==3?@"Start minute (0–1439)":k==4?@"Bundle identifier":k==1?@"Temperature (30–50 °C)":@"Battery level (%)" key:@"value" numeric:k!=4];
    if(k==3)[self field:@"End minute (0–1439)" key:@"end" numeric:YES];
    if(k<2)[self field:@"Hysteresis (0–10)" key:@"margin" numeric:YES];
    [self section:@"Then"];[self pick:@"Action" key:@"action" labels:BGActions() values:@[@0,@1,@2,@3,@4,@5,@6]];
    if(a==0)[self pick:@"Profile" key:@"arg" labels:BGProfiles() values:@[@0,@1,@2,@3,@4]];
    if(a==1)[self field:@"Brightness (10–100%)" key:@"arg" numeric:YES];
    if(a==2)[self pick:@"Low Power Mode" key:@"arg" labels:@[@"Off",@"On"] values:@[@0,@1]];
    if(a==3||a==4)[self field:@"Message" key:@"arg" numeric:NO];
    [self section:@"Rule behavior"];[self pick:@"Enabled" key:@"enabled" labels:@[@"Off",@"On"] values:@[@0,@1]];
    [self field:@"Priority (0–100)" key:@"priority" numeric:YES];[self field:@"Cooldown (seconds)" key:@"cooldown" numeric:YES];
    [self row:@"Save rule" value:nil action:^{
        if(!BGValidRule(w.draft)){[w info:@"Invalid rule values"];return;}
        BOOL ok=BGEditConfig(^BOOL(NSMutableDictionary *cfg){
            NSMutableArray *rules=[cfg[@"rules"] mutableCopy];NSUInteger i=[rules indexOfObjectPassingTest:^BOOL(NSDictionary *r,NSUInteger n,BOOL *stop){return [r[@"id"] isEqual:w.draft[@"id"]];}];
            if(w.original && i==NSNotFound)return NO;
            if(i==NSNotFound)[rules addObject:[w.draft copy]];else rules[i]=[w.draft copy];cfg[@"rules"]=rules;return YES;
        });
        if(ok)[w.navigationController popViewControllerAnimated:YES];else [w info:@"Unable to save rule"];
    }];
    if(self.original)[self row:@"Delete rule" value:nil action:^{[w choose:@"Delete rule?" labels:@[@"Delete"] values:@[@1] current:nil apply:^(id v){
        BOOL ok=BGEditConfig(^BOOL(NSMutableDictionary *cfg){NSMutableArray *rules=[cfg[@"rules"] mutableCopy];[rules filterUsingPredicate:[NSPredicate predicateWithFormat:@"id != %@",w.original]];cfg[@"rules"]=rules;return YES;});
        if(ok)[w.navigationController popViewControllerAnimated:YES];else [w info:@"Unable to save rule"];
    }];}];
}
@end
