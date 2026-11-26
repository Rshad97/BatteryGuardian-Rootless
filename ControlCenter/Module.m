#import "BG.h"
#import <ControlCenterUIKit/CCUIContentModule-Protocol.h>
#import <objc/message.h>
@interface BGCCView : UIViewController <CCUIContentModuleContentViewController>
@property(nonatomic,weak) id context;
@end
@implementation BGCCView { UIButton *_summary;UIStackView *_buttons;BOOL _expanded; }
- (BOOL)providesOwnPlatter{return NO;}
- (CGFloat)preferredExpandedContentWidth{return 280;}
- (CGFloat)preferredExpandedContentHeight{return 300;}
- (BOOL)shouldBeginTransitionToExpandedContentModule{return YES;}
- (void)viewDidLoad{
    [super viewDidLoad];_summary=[UIButton buttonWithType:UIButtonTypeSystem];_summary.titleLabel.numberOfLines=2;
    _summary.titleLabel.textAlignment=NSTextAlignmentCenter;[_summary addTarget:self action:@selector(open) forControlEvents:UIControlEventTouchUpInside];
    _buttons=[UIStackView new];_buttons.axis=UILayoutConstraintAxisVertical;_buttons.spacing=8;
    for(NSArray *r in @[@[@"Next profile",@"profile"],@[@"Toggle Low Power Mode",@"power"],@[@"Next charge limit",@"limit"],@[@"Open BatteryGuardian",@"open"]]){
        UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:BGL(r[0]) forState:UIControlStateNormal];
        [b addTarget:self action:NSSelectorFromString(r[1]) forControlEvents:UIControlEventTouchUpInside];[_buttons addArrangedSubview:b];
    }
    UIStackView *stack=[[UIStackView alloc] initWithArrangedSubviews:@[_summary,_buttons]];stack.axis=UILayoutConstraintAxisVertical;stack.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:stack];[NSLayoutConstraint activateConstraints:@[[stack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],[stack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],[stack.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor]]];[self update];
}
- (void)update{
    NSDictionary *s=[BGStore.shared value:@"latest"];BOOL fresh=s && NSDate.date.timeIntervalSince1970-[s[@"t"] doubleValue]<720;
    NSString *level=fresh?BGFormat(s[@"pct"],@"%",0):@"—";NSString *thermal=fresh && s[@"thermal"]?BGL(BGThermals()[[s[@"thermal"] intValue]]):@"—";
    NSDictionary *c=BGSettings();_buttons.hidden=!_expanded;
    NSString *extra=[NSString stringWithFormat:@"%@ · %@%%",BGL(BGProfiles()[[c[@"profile"] intValue]]),c[@"chargeLimit"]];
    [_summary setTitle:[NSString stringWithFormat:@"%@\n%@",level,_expanded?extra:thermal] forState:UIControlStateNormal];
}
- (void)controlCenterWillPresent{[self update];}
- (void)didTransitionToExpandedContentMode:(BOOL)v{_expanded=v;[self update];}
- (BOOL)unlocked{
    id sb=UIApplication.sharedApplication;SEL sel=NSSelectorFromString(@"isLocked");
    return BGMethod(sb,sel,"BOOL",@[]) && !((BOOL(*)(id,SEL))objc_msgSend)(sb,sel);
}
- (void)profile{if(![self unlocked])return;BGEditConfig(^BOOL(NSMutableDictionary *c){c[@"profile"]=@(([c[@"profile"] intValue]+1)%5);c[@"quickLPM"]=@(-1);return YES;});[self update];}
- (void)limit{if(![self unlocked])return;BGEditConfig(^BOOL(NSMutableDictionary *c){NSArray *a=BGLimits();c[@"chargeLimit"]=a[([a indexOfObject:c[@"chargeLimit"]]+1)%a.count];return YES;});[self update];}
- (void)power{
    if(![self unlocked])return;NSDictionary *c=BGSettings();
    if(![c[@"allowLPM"] boolValue] || ![c[@"background"] boolValue] || ![c[@"enabled"] boolValue]){[self open];return;}
    BGSet(@"quickLPM",@(!NSProcessInfo.processInfo.lowPowerModeEnabled));[self update];
}
- (void)open{
    SEL sel=NSSelectorFromString(@"openApplication:completionHandler:");
    if(BGMethod(self.context,sel,"v",@[@"@",@"@?"]))((void(*)(id,SEL,id,id))objc_msgSend)(self.context,sel,BGID,nil);
}
@end
@interface BGModule : NSObject <CCUIContentModule>
@end
@implementation BGModule {BGCCView *_vc;}
- (UIViewController<CCUIContentModuleContentViewController> *)contentViewController{if(!_vc)_vc=[BGCCView new];return _vc;}
- (UIViewController *)backgroundViewController{return nil;}
- (void)setContentModuleContext:(id)context{(void)self.contentViewController;_vc.context=context;}
@end
