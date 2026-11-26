#import "BG.h"
#import <unistd.h>
#import <grp.h>
#import <pwd.h>
#import <notify.h>
int main(int argc,char **argv){
    if(argc!=2)return 2;
    if(getuid()==0){
        struct passwd *mobile=getpwnam("mobile");
        if(!mobile || setgroups(0,NULL) || setgid(mobile->pw_gid) || setuid(mobile->pw_uid))return 1;
    }
    @autoreleasepool{
        BOOL removeAction=!strcmp(argv[1],"remove");
        if(!removeAction && strcmp(argv[1],"install"))return 2;
        if(![NSFileManager.defaultManager fileExistsAtPath:BGDirectory()])return 0;
        BGStore *s=BGStore.shared;if(!s.available)return 1;
        if(![s put:removeAction?@YES:nil key:@"removing"])return 1;
        notify_post(BGRemoval);
        if(!removeAction)return 0;
        for(int i=0;i<50;i++){
            if(![s value:@"owner.brightness"] && ![s value:@"owner.lpm"])return 0;
            usleep(100000);
        }
        fprintf(stderr,"BatteryGuardian has settings to restore. Open BatteryGuardian, use Recovery, then retry removal.\n");
        return 1;
    }
}
