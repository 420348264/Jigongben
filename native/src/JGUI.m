#import "JGUI.h"

UIFont *JGFont(CGFloat size, UIFontWeight weight) {
    UIFont *f = [UIFont systemFontOfSize:size weight:weight];
    if (!f) f = [UIFont boldSystemFontOfSize:size];
    return f;
}

UIView *JGCard(CGRect frame) {
    UIView *v = [[UIView alloc] initWithFrame:frame];
    v.backgroundColor = JG_CARD;
    v.layer.cornerRadius = 14;
    v.layer.cornerCurve = kCACornerCurveContinuous;
    return v;
}

UIButton *JGChip(NSString *title) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = JGFont(14, UIFontWeightSemibold);
    [b setTitleColor:JG_INK2 forState:UIControlStateNormal];
    b.backgroundColor = [UIColor colorWithRed:0.973 green:0.976 blue:0.980 alpha:1.0];
    b.layer.cornerRadius = 9;
    b.layer.borderWidth = 1;
    b.layer.borderColor = JG_LINE.CGColor;
    b.layer.cornerCurve = kCACornerCurveContinuous;
    return b;
}

NSString *JGMoney(double v) {
    if (fabs(v - round(v)) < 0.005) return [NSString stringWithFormat:@"%ld", (long)round(v)];
    return [NSString stringWithFormat:@"%.2f", v];
}

void JGHaptic(void) {
    UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [g impactOccurred];
}

void JGToast(NSString *msg) {
    UIWindow *win = nil;
    for (UIWindowScene *sc in UIApplication.sharedApplication.connectedScenes) {
        for (UIWindow *w in sc.windows) { if (w.isKeyWindow) { win = w; break; } }
        if (win) break;
    }
    if (!win) win = UIApplication.sharedApplication.windows.firstObject;
    if (!win) return;

    UILabel *l = [UILabel new];
    l.text = msg;
    l.font = JGFont(14, UIFontWeightMedium);
    l.textColor = UIColor.whiteColor;
    l.backgroundColor = [UIColor colorWithRed:0.063 green:0.094 blue:0.157 alpha:0.96];
    l.textAlignment = NSTextAlignmentCenter;
    l.numberOfLines = 0;
    l.layer.cornerRadius = 18;
    l.layer.masksToBounds = YES;

    CGFloat maxW = win.bounds.size.width - 64;
    CGSize sz = [msg boundingRectWithSize:CGSizeMake(maxW - 36, CGFLOAT_MAX)
                                  options:NSStringDrawingUsesLineFragmentOrigin
                               attributes:@{NSFontAttributeName: l.font}
                                  context:nil].size;
    CGFloat w = ceil(sz.width) + 36, h = ceil(sz.height) + 20;
    l.frame = CGRectMake((win.bounds.size.width - w) / 2, win.bounds.size.height - 150, w, h);
    l.alpha = 0;
    [win addSubview:l];

    [UIView animateWithDuration:0.2 animations:^{ l.alpha = 1; } completion:^(BOOL f) {
        [UIView animateWithDuration:0.25 delay:1.6 options:0 animations:^{ l.alpha = 0; } completion:^(BOOL f2) {
            [l removeFromSuperview];
        }];
    }];
}
