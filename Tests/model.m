#import "../Core/BG.h"
#include <assert.h>
#import <unistd.h>
int main(void){@autoreleasepool{
    NSDictionary *defaults=BGDefaults();assert(BGValidConfig(defaults));
    NSMutableDictionary *c=[defaults mutableCopy];c[@"chargeLimit"]=@75;assert(!BGValidConfig(c));c=[defaults mutableCopy];
    NSMutableDictionary *invalid=[defaults[@"rules"][0] mutableCopy];invalid[@"kind"]=@99;assert(!BGValidRule(invalid));assert(!BGValidRule((id)@"bad"));
    assert(!BGValidConfig((id)@[]));assert(!BGValidConfig(@{}));
    NSDictionary *ctx=@{@"locked":@NO,@"wifi":@YES};NSMutableDictionary *mem=[NSMutableDictionary dictionary];
    NSDictionary *(^plan)(NSNumber *)=^NSDictionary *(NSNumber *pct){return BGPlan(@{@"pct":pct,@"thermal":@0},ctx,c,mem,2000);};
    assert([plan(@30)[@"profile"] intValue]==BGSaving);assert([plan(@31)[@"profile"] intValue]==BGSaving);
    assert([plan(@10)[@"profile"] intValue]==BGUltra);assert([plan(@14)[@"profile"] intValue]==BGSaving);
    assert([plan(@34)[@"profile"] intValue]==BGBalanced);
    c[@"thermalMitigation"]=@YES;c[@"profile"]=@(BGPerformance);
    NSDictionary *p=BGPlan(@{@"state":@(BGCharging),@"thermal":@3},ctx,c,mem,2400);assert([p[@"cap"] intValue]==35 && [p[@"lpm"] intValue]==1);
    p=BGPlan(@{@"thermal":@0},ctx,c,mem,2500);assert([p[@"cap"] intValue]==0);
    NSMutableDictionary *r=[defaults[@"rules"][0] mutableCopy];r[@"id"]=@"hot";r[@"kind"]=@1;r[@"value"]=@38;r[@"action"]=@3;r[@"arg"]=@"Warm";
    c[@"rules"]=@[r];[mem removeAllObjects];assert(BGValidConfig(c));
    p=BGPlan(@{@"temp":@39},ctx,c,mem,2600);assert([p[@"messages"] count]==1);
    p=BGPlan(@{@"temp":@39},ctx,c,mem,2610);assert([p[@"messages"] count]==0);
    p=BGPlan(@{},ctx,c,mem,2620);assert([p[@"messages"] count]==0);
    BGStore *s=BGStore.shared;assert(s.available);assert(BGSetAll(c));assert([BGSettings() isEqual:c]);
    assert(!BGSet(@"interval",@0));assert([BGSettings() isEqual:c]);
    dispatch_apply(24,dispatch_get_global_queue(QOS_CLASS_DEFAULT,0),^(size_t i){assert(BGSet(@"interval",@(60+i)));});
    assert(BGValidConfig(BGSettings()));NSDictionary *unknown=@{@"t":@100,@"state":@0,@"source":@"test"};assert([s record:unknown]);
    assert([s rows:@"SELECT pct FROM samples WHERE pct IS NULL" args:@[]].count==1);
    assert([s transaction:^BOOL{return [s put:@"before" key:@"journal"];}]);
    assert(![s transaction:^BOOL{[s put:@"lost" key:@"journal"];return NO;}]);assert([[s value:@"journal"] isEqual:@"before"]);
    assert([[BGStore.new value:@"journal"] isEqual:@"before"]);
    [s event:@"alert" message:@"Temperature, high"];NSError *err=nil;NSURL *f=[s exportJSON:YES error:&err];
    assert(f && !err);NSArray *json=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfURL:f] options:0 error:nil];
    assert(json.count==2);NSURL *csv=[s exportJSON:NO error:&err];assert([[NSString stringWithContentsOfURL:csv encoding:NSUTF8StringEncoding error:nil] containsString:@"\"Temperature, high\""]);
    [s prune:1 now:1000000];assert([s rows:@"SELECT id FROM samples" args:@[]].count==0);
    assert(BGSetAll(defaults));assert([BGSettings() isEqual:defaults]);
    puts("Objective-C production automation, preference validation, concurrent changes, SQLite persistence, rollback, export and retention passed.");
}return 0;}
