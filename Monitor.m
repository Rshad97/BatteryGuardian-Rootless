#import "Core/BG.h"
__attribute__((constructor)) static void attachObserver(void){
    dispatch_async(dispatch_get_main_queue(),^{
        if(![NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.springboard"])return;
        // Defer initialization until SpringBoard has completed normal startup.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,12*NSEC_PER_SEC),dispatch_get_main_queue(),^{BGStart(YES);});
    });
}
