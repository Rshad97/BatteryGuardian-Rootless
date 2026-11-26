#import "UI.h"
#import <UserNotifications/UserNotifications.h>
@interface BGDelegate : UIResponder <UIApplicationDelegate,UNUserNotificationCenterDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation BGDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options{
    self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    UITabBarController *tabs=[UITabBarController new];NSMutableArray *views=[NSMutableArray array];
    NSArray *icons=@[@"battery.75",@"chart.xyaxis.line",@"slider.horizontal.3"];
    NSUInteger i=0;
    for(NSString *title in @[@"Overview",@"History",@"Manage"]){
        BGPanel *p=[BGPanel page:title];UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:p];
        nav.navigationBar.prefersLargeTitles=YES;nav.tabBarItem=[[UITabBarItem alloc] initWithTitle:BGL(title) image:[UIImage systemImageNamed:icons[i]] tag:i];
        [views addObject:nav];i++;
    }
    tabs.viewControllers=views;self.window.rootViewController=tabs;self.window.tintColor=UIColor.systemTealColor;
    [self.window makeKeyAndVisible];UNUserNotificationCenter.currentNotificationCenter.delegate=self;return YES;
}
- (void)applicationDidBecomeActive:(UIApplication *)app{BGStart(NO);}
- (void)applicationWillResignActive:(UIApplication *)app{BGStop();}
- (BOOL)application:(UIApplication *)app openURL:(NSURL *)url options:(NSDictionary *)options{
    if(![url.scheme isEqual:@"batteryguardian"])return NO;
    NSDictionary *routes=@{@"settings":@"Settings",@"charging":@"Charging",@"thermal":@"Thermal",@"apps":@"Application usage",@"rules":@"Automation",@"status":@"Status bar",@"profiles":@"Power profiles",@"notifications":@"Alerts",@"recovery":@"Recovery"};
    NSString *p=routes[url.host ?: @""];if(!p)return NO;
    UITabBarController *tabs=(id)self.window.rootViewController;tabs.selectedIndex=2;
    UINavigationController *nav=(id)tabs.selectedViewController;[nav popToRootViewControllerAnimated:NO];[nav pushViewController:[BGPanel page:p] animated:NO];return YES;
}
- (void)userNotificationCenter:(UNUserNotificationCenter *)center willPresentNotification:(UNNotification *)note withCompletionHandler:(void(^)(UNNotificationPresentationOptions))completion{
    completion(UNNotificationPresentationOptionBanner|UNNotificationPresentationOptionList|UNNotificationPresentationOptionSound);
}
@end
int main(int argc,char **argv){@autoreleasepool{return UIApplicationMain(argc,argv,nil,NSStringFromClass(BGDelegate.class));}}
