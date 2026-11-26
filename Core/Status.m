#import "BG.h"
static UILabel *badge;
static UIView *bar(UIView *v,int depth){
    if(depth>12 || v.hidden || v.alpha<0.05)return nil;
    if([NSStringFromClass(v.class) isEqual:@"_UIStatusBar"])return v;
    for(UIView *sub in v.subviews){UIView *found=bar(sub,depth+1);if(found)return found;}
    return nil;
}
static BOOL overlaps(UIView *root,UIView *host,CGRect frame,int depth){
    if(root==badge||root.hidden||root.alpha<0.05||depth>14)return NO;
    if(!CGRectIntersectsRect([root convertRect:root.bounds toView:host],frame))return NO;
    if(root.subviews.count==0)return YES;
    for(UIView *s in root.subviews)if(overlaps(s,host,frame,depth+1))return YES;
    return NO;
}
void BGStatus(NSDictionary *s,NSDictionary *p,NSDictionary *c,NSDictionary *ctx){
    [badge removeFromSuperview];
    if(![c[@"status"] boolValue] || ![ctx[@"locked"] isEqual:@NO] || !s)return;
    NSString *text=nil;switch([c[@"statusField"] intValue]){
        case 0:if(s[@"temp"])text=BGFormat(s[@"temp"],@"°",0);break;
        case 1:if(s[@"ma"])text=BGFormat(s[@"ma"],@"mA",0);break;
        case 2:if(s[@"watts"])text=BGFormat(s[@"watts"],@"W",1);break;
        case 3:if(s[@"eta"])text=BGFormat(s[@"eta"],BGL(@" min"),0);break;
        case 4:text=BGL(BGProfiles()[[p[@"profile"] intValue]]);break;
        case 5:if(s[@"thermal"])text=BGL(BGThermals()[[s[@"thermal"] intValue]]);break;
    }
    if(!text)return;
    if(!badge){badge=[UILabel new];badge.userInteractionEnabled=NO;badge.textAlignment=NSTextAlignmentCenter;badge.isAccessibilityElement=NO;}
    badge.font=[UIFont monospacedDigitSystemFontOfSize:[c[@"statusSize"] doubleValue] weight:UIFontWeightSemibold];badge.text=text;
    badge.textColor=@[UIColor.labelColor,UIColor.systemTealColor,UIColor.whiteColor,UIColor.systemOrangeColor][[c[@"statusColor"] integerValue]];
    CGSize size=[badge sizeThatFits:CGSizeMake(80,16)];if(size.width>76)return;
    for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
        if(![scene isKindOfClass:UIWindowScene.class] || scene.activationState!=UISceneActivationStateForegroundActive)continue;
        for(UIWindow *win in ((UIWindowScene *)scene).windows){
            UIView *host=bar(win,0);if(!host || win.safeAreaInsets.top<40 || host.bounds.size.width<300)continue;
            CGFloat width=ceil(size.width)+2,room=host.bounds.size.width*0.21;
            if(width>room)continue;
            CGFloat x=[c[@"statusSide"] boolValue]?host.bounds.size.width-room+(room-width)/2:(room-width)/2;
            CGRect frame=CGRectMake(x,host.bounds.size.height-ceil(size.height)-1,width,ceil(size.height));
            if(CGRectContainsRect(host.bounds,frame) && !overlaps(host,host,frame,0)){badge.frame=frame;[host addSubview:badge];return;}
        }
    }
}
