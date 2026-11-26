#import "BG.h"
void BGChargingAndAlerts(NSDictionary *s,NSDictionary *plan,NSDictionary *c,BOOL host){
    BGStore *db=BGStore.shared;int state=[s[@"state"] intValue];
    NSDictionary *old=[db value:@"alertState"] ?: @{};
    NSMutableDictionary *next=[old mutableCopy];double pct=BGNum(s[@"pct"]),th=BGNum(s[@"thermal"]);
    NSDateComponents *dc=[NSCalendar.currentCalendar components:NSCalendarUnitHour|NSCalendarUnitMinute fromDate:NSDate.date];
    BOOL night=[c[@"overnight"] boolValue] && bg_in_window((int)(dc.hour*60+dc.minute),[c[@"nightStart"] intValue],[c[@"nightEnd"] intValue]);
    int limit=[c[night?@"nightLimit":@"chargeLimit"] intValue];
    BOOL plugged=bg_plugged(state),was=bg_plugged([old[@"state"] intValue]);
    if(state==BGUnplugged){
        if(was && [old[@"state"] intValue]!=BGFull && isfinite(pct) && pct<limit && ![c[@"skipCharge"] boolValue])
            BGAlert(@"interruption",@"Charging ended before the reminder level.",c,host);
        [next removeObjectForKey:@"limit"];
        if([c[@"skipCharge"] boolValue])BGSet(@"skipCharge",@NO);
    }
    if(plugged && !(state==BGFull && limit==100) && ![c[@"skipCharge"] boolValue] && pct>=limit && [old[@"limit"] intValue]!=limit){
        BGAlert(@"limit",[NSString stringWithFormat:BGL(@"Charge target reached (%d%%)."),limit],c,host);next[@"limit"]=@(limit);
    }
    if(state==BGFull && [old[@"state"] intValue]!=BGFull && ![c[@"skipCharge"] boolValue])BGAlert(@"full",@"Battery fully charged.",c,host);
    if(state!=BGUnknown)next[@"state"]=@(state);
    BOOL low=bg_threshold(pct,20,3,NO,[old[@"low"] boolValue]);
    if(low && ![old[@"low"] boolValue])BGAlert(@"low",@"Battery is at or below 20%.",c,host);
    if(isfinite(pct))next[@"low"]=@(low);
    if(isfinite(th)){
        if(th>=[c[@"thermalMin"] intValue] && ![old[@"thermal"] isEqual:s[@"thermal"]])
            BGAlert(@"thermal",[NSString stringWithFormat:BGL(@"Thermal state · %@"),BGL(BGThermals()[(int)th])],c,host);
        next[@"thermal"]=s[@"thermal"];
    }
    if([s[@"rate"] doubleValue]<=-30 && state==BGUnplugged)BGAlert(@"discharge",@"Recent discharge exceeds 30% per hour.",c,host);
    if(old[@"profile"] && ![old[@"profile"] isEqual:plan[@"profile"]])BGAlert(@"profile",[NSString stringWithFormat:BGL(@"Active profile · %@"),BGL(BGProfiles()[[plan[@"profile"] intValue]])],c,host);
    next[@"profile"]=plan[@"profile"];
    if(![old isEqual:next])[db put:next key:@"alertState"];
    for(NSDictionary *msg in plan[@"messages"]){
        NSMutableDictionary *prefs=[c mutableCopy];if([msg[@"sound"] boolValue])prefs[@"sound"]=@2;
        BGAlert([@"rule." stringByAppendingString:msg[@"id"]],msg[@"text"],prefs,host);
    }
}
