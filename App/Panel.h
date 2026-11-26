#import "UI.h"
@interface BGPanel (Building)
- (void)section:(NSString *)title;
- (void)row:(NSString *)title value:(NSString *)value action:(void(^)(void))action;
- (void)link:(NSString *)title;
- (void)buildWith:(NSDictionary *)c latest:(NSDictionary *)s;
- (void)manage:(NSDictionary *)c latest:(NSDictionary *)s;
- (void)historyPage:(NSDictionary *)c;
- (void)showRule:(NSDictionary *)rule;
- (void)share:(NSURL *)url remove:(BOOL)remove;
- (void)save:(NSString *)key value:(id)value;
- (void)toggle:(NSString *)title key:(NSString *)key config:(NSDictionary *)c;
- (void)select:(NSString *)title key:(NSString *)key labels:(NSArray *)labels values:(NSArray *)values config:(NSDictionary *)c;
@end
