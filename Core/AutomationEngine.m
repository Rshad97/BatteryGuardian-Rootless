#import "BG.h"
static BOOL matches(NSDictionary *r,NSDictionary *s,NSDictionary *c,BOOL previous,int minute){
    id v=r[@"value"]; double m=[r[@"margin"] doubleValue];
    switch([r[@"kind"] intValue]){
        case 0:return bg_threshold(BGNum(s[@"pct"]),[v doubleValue],m,NO,previous);
        case 1:return bg_threshold(BGNum(s[@"temp"]),[v doubleValue],m,YES,previous);
        case 2:return [s[@"state"] isEqual:v];
        case 3:return bg_in_window(minute,[v intValue],[r[@"end"] intValue]);
        case 4:return [c[@"app"] isEqual:v];
        case 5:return [c[@"wifi"] isEqual:v];
        case 6:return [c[@"locked"] isEqual:v];
        case 7:return BGNum(s[@"thermal"])>=[v doubleValue];
        default:return NO;
    }
}
NSDictionary *BGPlan(NSDictionary *s,NSDictionary *context,NSDictionary *c,NSMutableDictionary *memory,double now){
    NSArray *ordered=[c[@"rules"] sortedArrayUsingDescriptors:@[
        [NSSortDescriptor sortDescriptorWithKey:@"priority" ascending:YES],
        [NSSortDescriptor sortDescriptorWithKey:@"id" ascending:YES selector:@selector(compare:)]]];
    NSMutableArray *messages=[NSMutableArray array];
    NSMutableSet *valid=[NSMutableSet set];
    NSNumber *profile=c[@"profile"]; NSMutableDictionary *over=[NSMutableDictionary dictionary];
    NSDateComponents *dc=[NSCalendar.currentCalendar components:NSCalendarUnitHour|NSCalendarUnitMinute
                    fromDate:[NSDate dateWithTimeIntervalSince1970:now]];
    int minute=(int)(dc.hour*60+dc.minute);
    BOOL restored=NO;
    for(NSDictionary *r in ordered){
        NSString *key=r[@"id"]; if(![r[@"enabled"] boolValue])continue;
        [valid addObject:key];
        NSDictionary *old=memory[key]; BGLatch st={[old[@"latched"] boolValue],[old[@"fire"] doubleValue]};
        if(st.lastFire>now)st.lastFire=0;
        BOOL match=matches(r,s,context,st.latched,minute);
        BOOL fire=bg_event(&st,match,now,[r[@"cooldown"] doubleValue]);
        if(match && !fire && ![old[@"active"] boolValue] && now-st.lastFire>=[r[@"cooldown"] doubleValue]){
            st.lastFire=now;fire=YES;
        }
        BOOL active=match && (fire || [old[@"active"] boolValue]);
        memory[key]=@{@"latched":@(st.latched),@"fire":@(st.lastFire),@"active":@(active)};
        if(!active)continue;
        int a=[r[@"action"] intValue]; id arg=r[@"arg"];
        if(a==3||a==4){
            if(fire)[messages addObject:@{@"id":key,@"text":arg,@"sound":@(a==4)}];
            continue;
        }
        if([r[@"kind"] intValue]==1 && BGNum(s[@"thermal"])<1)continue;
        if([r[@"kind"] intValue]==1 && !s[@"thermal"])continue;
        switch(a){
            case 0:profile=arg;[over removeAllObjects];restored=NO;break;
            case 1:over[@"cap"]=arg;restored=NO;break;
            case 2:over[@"lpm"]=arg;restored=NO;break;
            case 5:over[@"reduced"]=@YES;break;
            case 6:profile=@(BGBalanced);[over removeAllObjects];restored=YES;break;
        }
    }
    for(NSString *key in memory.allKeys)if(![valid containsObject:key])[memory removeObjectForKey:key];
    NSMutableDictionary *plan=[c[@"policies"][[profile integerValue]] mutableCopy];
    if(restored)[plan addEntriesFromDictionary:@{@"cap":@0,@"lpm":@(-1),@"reduced":@NO}];
    if(!restored && [c[@"quickLPM"] intValue]>=0 && [profile isEqual:c[@"profile"]])plan[@"lpm"]=c[@"quickLPM"];
    [plan addEntriesFromDictionary:over];
    BOOL thermal=[c[@"thermalMitigation"] boolValue] && BGNum(s[@"thermal"])>=2;
    if(thermal){plan[@"cap"]=@(plan[@"cap"] && [plan[@"cap"] intValue]>0?MIN(35,[plan[@"cap"] intValue]):35);
        plan[@"lpm"]=@1;plan[@"reduced"]=@YES;}
    NSString *app=context[@"app"];
    if((!app && [c[@"whitelist"] count]) || (app && ([c[@"whitelist"] containsObject:app] || [@[@"com.apple.InCallService",@"com.apple.mobilephone",@"com.apple.mobiletimer",@"com.apple.SOSBuddy"] containsObject:app]))){
        plan[@"cap"]=@0;plan[@"lpm"]=@(-1);
    }
    plan[@"profile"]=profile;plan[@"thermalProtection"]=@(thermal);plan[@"messages"]=messages;return plan;
}
