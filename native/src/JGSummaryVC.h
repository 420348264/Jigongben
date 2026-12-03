#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface JGSummaryVC : UIViewController
- (void)reloadData;
@end

@interface JGCalendarVC : UIViewController
- (instancetype)initWithWorker:(NSString *)wid month:(NSString *)month;
@end

NS_ASSUME_NONNULL_END
