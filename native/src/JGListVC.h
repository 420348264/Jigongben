#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface JGListVC : UIViewController
- (void)reloadData;
@end

@interface JGSettingsVC : UIViewController
- (void)reloadData;
@end

@interface JGTabBarController : UITabBarController
@end

extern NSString *const JGOpenDayNotification;

NS_ASSUME_NONNULL_END
