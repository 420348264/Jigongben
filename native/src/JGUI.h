#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

#define JG_PRIMARY   [UIColor colorWithRed:0.090 green:0.361 blue:0.831 alpha:1.0]
#define JG_PRIMARY_BG [UIColor colorWithRed:0.937 green:0.965 blue:1.000 alpha:1.0]
#define JG_BG        [UIColor colorWithRed:0.949 green:0.957 blue:0.969 alpha:1.0]
#define JG_CARD      [UIColor whiteColor]
#define JG_LINE      [UIColor colorWithRed:0.894 green:0.906 blue:0.925 alpha:1.0]
#define JG_INK       [UIColor colorWithRed:0.063 green:0.094 blue:0.157 alpha:1.0]
#define JG_INK2      [UIColor colorWithRed:0.204 green:0.251 blue:0.329 alpha:1.0]
#define JG_MUTED     [UIColor colorWithRed:0.400 green:0.439 blue:0.522 alpha:1.0]
#define JG_ORANGE    [UIColor colorWithRed:0.706 green:0.278 blue:0.031 alpha:1.0]
#define JG_ORANGE_BG [UIColor colorWithRed:1.000 green:0.980 blue:0.922 alpha:1.0]
#define JG_GREEN     [UIColor colorWithRed:0.024 green:0.569 blue:0.251 alpha:1.0]

UIFont *JGFont(CGFloat size, UIFontWeight weight);
UIView *JGCard(CGRect frame);
UIButton *JGChip(NSString *title);
void JGToast(NSString *msg);
void JGHaptic(void);
NSString *JGMoney(double v);

NS_ASSUME_NONNULL_END
