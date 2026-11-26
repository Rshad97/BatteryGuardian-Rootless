#import "BG.h"
typedef void(^BGChoice)(id value);
@interface BGPanel : UITableViewController <UIDocumentPickerDelegate>
@property(nonatomic,copy) NSString *page;
+ (instancetype)page:(NSString *)page;
- (void)render;
- (void)choose:(NSString *)title labels:(NSArray *)labels values:(NSArray *)values current:(id)current apply:(BGChoice)apply;
- (void)input:(NSString *)title value:(NSString *)value numeric:(BOOL)numeric apply:(BGChoice)apply;
- (void)info:(NSString *)message;
@end
@interface BGRuleEditor : BGPanel
@property(nonatomic,strong) NSMutableDictionary *draft;
@property(nonatomic,copy) NSString *original;
@end
@interface BGChartController : UIViewController
@end
