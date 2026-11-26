#import "Panel.h"
#import <objc/message.h>
#import <notify.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
@interface BGPanel ()
@property(nonatomic,strong) NSMutableArray *groups;
@property(nonatomic,strong) NSMutableArray *titles;
@end
@implementation BGPanel {int _token;BOOL _subscribed;}
+ (instancetype)page:(NSString *)page{BGPanel *p=[[self alloc] initWithStyle:UITableViewStyleInsetGrouped];p.page=page;return p;}
- (void)viewDidLoad{
    [super viewDidLoad];self.title=BGL(self.page);self.tableView.estimatedRowHeight=56;
    self.tableView.rowHeight=UITableViewAutomaticDimension;
    if([self.page isEqual:@"Overview"]){self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(refreshPage) forControlEvents:UIControlEventValueChanged];}
}
- (void)viewWillAppear:(BOOL)animated{
    [super viewWillAppear:animated];[self render];
    if([@[@"Overview",@"Live readings",@"Diagnostics",@"Thermal",@"Charging",@"Application usage"] containsObject:self.page] && !_subscribed){
        __weak BGPanel *w=self;_subscribed=notify_register_dispatch(BGRefresh,&_token,dispatch_get_main_queue(),^(int t){[w render];})==0;
    }
}
- (void)viewWillDisappear:(BOOL)animated{[super viewWillDisappear:animated];if(_subscribed){notify_cancel(_token);_subscribed=NO;}}
- (void)refreshPage{[self render];[self.refreshControl endRefreshing];}
- (void)render{
    self.groups=[NSMutableArray array];self.titles=[NSMutableArray array];
    [self buildWith:BGSettings() latest:[BGStore.shared value:@"latest"] ?: @{}];[self.tableView reloadData];
}
- (void)section:(NSString *)title{[self.titles addObject:BGL(title)];[self.groups addObject:[NSMutableArray array]];}
- (void)row:(NSString *)title value:(NSString *)v action:(void(^)(void))action{
    if(!self.groups.count)[self section:@""];
    NSMutableDictionary *r=[@{@"text":BGL(title),@"value":v ?: @""} mutableCopy];if(action)r[@"action"]=[action copy];[self.groups.lastObject addObject:r];
}
- (void)link:(NSString *)title{__weak BGPanel *w=self;[self row:title value:nil action:^{[w.navigationController pushViewController:[BGPanel page:title] animated:YES];}];}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv{return self.groups.count;}
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)i{return [self.groups[i] count];}
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)i{return self.titles[i];}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)i{
    NSDictionary *r=self.groups[i.section][i.row];
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    UIListContentConfiguration *d=[UIListContentConfiguration subtitleCellConfiguration];d.text=r[@"text"];d.secondaryText=r[@"value"];
    d.secondaryTextProperties.color=UIColor.secondaryLabelColor;d.textProperties.numberOfLines=0;d.secondaryTextProperties.numberOfLines=0;
    if([self.page isEqual:@"Overview"] && i.section==0 && i.row==0){
        d.textProperties.font=[UIFont preferredFontForTextStyle:UIFontTextStyleTitle1];
        NSNumber *pct=[[BGStore.shared value:@"latest"] objectForKey:@"pct"];
        d.image=[UIImage systemImageNamed:@"battery.75"];d.imageProperties.tintColor=!pct?UIColor.secondaryLabelColor:pct.intValue<=20?UIColor.systemOrangeColor:UIColor.systemTealColor;
    }
    if([self.page isEqual:@"Foreground ranking"] && [r[@"value"] containsString:@" · "]){
        NSString *bundle=[r[@"value"] componentsSeparatedByString:@" · "].firstObject;
        SEL selector=NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
        id cls=UIImage.class;double scale=UIScreen.mainScreen.scale;
        if(BGMethod(cls,selector,"@",@[@"@",@"i",@"d"]))
            d.image=((id(*)(id,SEL,id,int,double))objc_msgSend)(cls,selector,bundle,0,scale);
        else if(BGMethod(cls,selector,"@",@[@"@",@"q",@"d"]))
            d.image=((id(*)(id,SEL,id,long long,double))objc_msgSend)(cls,selector,bundle,0,scale);
        d.imageProperties.maximumSize=CGSizeMake(36,36);
    }
    cell.contentConfiguration=d;cell.accessoryType=r[@"action"]?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;
    cell.selectionStyle=r[@"action"]?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;return cell;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)i{[tv deselectRowAtIndexPath:i animated:YES];void(^a)(void)=self.groups[i.section][i.row][@"action"];if(a)a();}
- (void)choose:(NSString *)title labels:(NSArray *)labels values:(NSArray *)values current:(id)current apply:(BGChoice)apply{
    UIAlertController *a=[UIAlertController alertControllerWithTitle:BGL(title) message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [labels enumerateObjectsUsingBlock:^(id label,NSUInteger i,BOOL *stop){
        NSString *text=BGL([label description]);if([current isEqual:values[i]])text=[text stringByAppendingString:@"  ✓"];
        [a addAction:[UIAlertAction actionWithTitle:text style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){apply(values[i]);}]];
    }];
    [a addAction:[UIAlertAction actionWithTitle:BGL(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView=self.view;a.popoverPresentationController.sourceRect=CGRectMake(self.view.bounds.size.width/2,self.view.bounds.size.height/2,1,1);
    [self presentViewController:a animated:YES completion:nil];
}
- (void)input:(NSString *)title value:(NSString *)value numeric:(BOOL)numeric apply:(BGChoice)apply{
    UIAlertController *a=[UIAlertController alertControllerWithTitle:BGL(title) message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *t){t.text=value;t.keyboardType=numeric?UIKeyboardTypeNumbersAndPunctuation:UIKeyboardTypeDefault;t.autocapitalizationType=UITextAutocapitalizationTypeNone;t.autocorrectionType=UITextAutocorrectionTypeNo;}];
    [a addAction:[UIAlertAction actionWithTitle:BGL(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:BGL(@"Save") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
        NSString *v=[a.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if(!numeric){apply(v);return;}
        NSScanner *scanner=[NSScanner scannerWithString:v];double n=0;
        if(![scanner scanDouble:&n]||!scanner.isAtEnd||!isfinite(n)){[self info:BGL(@"Invalid value")];return;}apply(@(n));
    }]];[self presentViewController:a animated:YES completion:nil];
}
- (void)info:(NSString *)message{
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"BatteryGuardian" message:BGL(message) preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:BGL(@"OK") style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)save:(NSString *)key value:(id)value{if(!BGSet(key,value))[self info:@"Invalid value or storage unavailable"];[self render];}
- (void)toggle:(NSString *)title key:(NSString *)key config:(NSDictionary *)c{
    __weak BGPanel *w=self;[self row:title value:BGL([c[key] boolValue]?@"On":@"Off") action:^{[w save:key value:@(![c[key] boolValue])];}];
}
- (void)select:(NSString *)title key:(NSString *)key labels:(NSArray *)labels values:(NSArray *)values config:(NSDictionary *)c{
    NSUInteger i=[values indexOfObject:c[key]];__weak BGPanel *w=self;
    [self row:title value:i<labels.count?BGL([labels[i] description]):[c[key] description] action:^{
        [w choose:title labels:labels values:values current:c[key] apply:^(id v){[w save:key value:v];}];
    }];
}
- (void)share:(NSURL *)url remove:(BOOL)remove{
    if(!url){[self info:@"Export failed"];return;}
    UIActivityViewController *a=[[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    a.popoverPresentationController.sourceView=self.view;a.popoverPresentationController.sourceRect=self.view.bounds;
    a.completionWithItemsHandler=^(UIActivityType type,BOOL done,NSArray *items,NSError *err){if(remove)[NSFileManager.defaultManager removeItemAtURL:url error:nil];};
    [self presentViewController:a animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls{
    NSURL *u=urls.firstObject;if(!u)return;BOOL scoped=[u startAccessingSecurityScopedResource];
    NSNumber *size=nil;[u getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
    NSData *d=size && size.unsignedLongLongValue<=262144?[NSData dataWithContentsOfURL:u]:nil;
    if(scoped)[u stopAccessingSecurityScopedResource];
    id obj=d?[NSJSONSerialization JSONObjectWithData:d options:0 error:nil]:nil;
    if(!BGValidConfig(obj)){[self info:@"Invalid settings file"];return;}
    UIAlertController *a=[UIAlertController alertControllerWithTitle:BGL(@"Import settings") message:BGL(@"Apply the imported profiles, rules and device-control permissions?") preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:BGL(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:BGL(@"Apply") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){if(!BGSetAll(obj))[self info:@"Storage unavailable"];[self render];}]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)buildWith:(NSDictionary *)c latest:(NSDictionary *)s{
    NSString *page=self.page;__weak BGPanel *w=self;
    if([page isEqual:@"Overview"]){
        [self section:@""];
        NSString *pct=BGFormat(s[@"pct"],@"%",0);
        [self row:pct value:s[@"t"]?[NSString stringWithFormat:@"%@ · %@",BGL(BGStates()[[s[@"state"] integerValue]]),BGStamp(s[@"t"])]:BGL(@"Waiting for the first observation") action:nil];
        if(!BGStore.shared.available)[self row:@"Storage unavailable" value:nil action:nil];
        else if([[BGStore.shared value:@"suspended"] boolValue])[self link:@"Recovery"];
        else if(![c[@"enabled"] boolValue])[self row:@"Monitoring disabled" value:nil action:nil];
        else if(s[@"t"] && NSDate.date.timeIntervalSince1970-[s[@"t"] doubleValue]>MAX(120,[s[@"interval"] doubleValue]*2+15))[self row:@"Last recorded sample" value:BGL(@"Monitoring has not reported a recent sample.") action:nil];
        [self row:@"Collection" value:BGL([c[@"background"] boolValue]?@"SpringBoard background observer":@"While BatteryGuardian is open") action:nil];
        [self row:@"Active profile" value:s[@"profile"]?BGL(BGProfiles()[[s[@"profile"] integerValue]]):BGL(@"Unavailable") action:^{[w.navigationController pushViewController:[BGPanel page:@"Power profiles"] animated:YES];}];
        [self section:@"Battery"];for(NSString *x in @[@"Live readings",@"Diagnostics",@"Charging",@"Thermal"])[self link:x];
    }else if([page isEqual:@"Live readings"]||[page isEqual:@"Diagnostics"]){
        [self section:@"Reported by the system or battery gauge"];
        for(NSArray *r in @[@[@"Battery level",@"pct",@"%",@0],@[@"Battery temperature",@"temp",@" °C",@1],@[@"Battery voltage",@"mv",@" mV",@0],@[@"Battery current",@"ma",@" mA",@0],@[@"Design capacity",@"design",@" mAh",@0],@[@"Full-charge capacity",@"full",@" mAh",@0],@[@"Cycle count",@"cycles",@"",@0]])
            [self row:r[0] value:BGFormat(s[r[1]],r[2],[r[3] integerValue]) action:nil];
        [self section:@"Calculated from readings"];
        [self row:@"Net battery power" value:BGFormat(s[@"watts"],@" W",2) action:nil];
        [self row:@"Estimated battery health" value:BGFormat(s[@"health"],@"%",1) action:nil];
        [self row:@"Recent rate" value:BGFormat(s[@"rate"],BGL(@" %/h"),1) action:nil];
        [self row:[s[@"state"] intValue]==BGCharging?@"Estimated time to full":@"Estimated remaining use" value:BGFormat(s[@"eta"],BGL(@" min"),0) action:nil];
        [self row:@"Service condition" value:BGL(@"Unavailable") action:nil];
    }else if([page isEqual:@"Manage"]){
        for(NSString *x in @[@"Power profiles",@"Automation",@"Charging",@"Thermal",@"Application usage",@"Status bar",@"Alerts",@"Settings",@"Recovery"])[self link:x];
    }else if([@[@"History",@"Charging sessions",@"Discharging sessions",@"Alert history",@"Diagnostic log"] containsObject:page])[self historyPage:c];
    else [self manage:c latest:s];
}
@end
