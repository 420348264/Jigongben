#import "JGSummaryVC.h"
#import "JGUI.h"
#import "JGStore.h"

#pragma mark - 汇总行
@interface JGRowCell : UITableViewCell
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *unitLabel;
@property (nonatomic, strong) UILabel *amountLabel;
@property (nonatomic, strong) UIImageView *chev;
@end

@implementation JGRowCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    if (self = [super initWithStyle:style reuseIdentifier:reuseIdentifier]) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _nameLabel = [UILabel new];
        _nameLabel.font = JGFont(16, UIFontWeightMedium);
        _nameLabel.textColor = JG_INK;
        _unitLabel = [UILabel new];
        _unitLabel.font = JGFont(16, UIFontWeightSemibold);
        _unitLabel.textColor = JG_INK;
        _unitLabel.textAlignment = NSTextAlignmentRight;
        _amountLabel = [UILabel new];
        _amountLabel.font = JGFont(15, UIFontWeightMedium);
        _amountLabel.textColor = JG_MUTED;
        _amountLabel.textAlignment = NSTextAlignmentRight;
        _chev = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
        _chev.tintColor = [UIColor colorWithRed:0.78 green:0.80 blue:0.84 alpha:1];
        [self.contentView addSubview:_nameLabel];
        [self.contentView addSubview:_unitLabel];
        [self.contentView addSubview:_amountLabel];
        [self.contentView addSubview:_chev];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.contentView.bounds.size.width;
    BOOL hasAmount = self.amountLabel.text.length > 0;
    CGFloat unitW = 80, amountW = hasAmount ? 100 : 0;
    self.nameLabel.frame = CGRectMake(16, 0, W - 40 - unitW - amountW, 48);
    self.unitLabel.frame = CGRectMake(W - 34 - unitW - amountW, 0, unitW, 48);
    self.amountLabel.frame = CGRectMake(W - 34 - amountW, 0, amountW, 48);
    self.chev.frame = CGRectMake(W - 24, 17, 8, 14);
    self.nameLabel.center = CGPointMake(self.nameLabel.center.x, 24);
    self.unitLabel.center = CGPointMake(self.unitLabel.center.x, 24);
    self.amountLabel.center = CGPointMake(self.amountLabel.center.x, 24);
}
@end

#pragma mark - 汇总页
@interface JGSummaryVC () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, copy) NSString *month;   // yyyy-MM
@property (nonatomic, strong) UILabel *monthLabel;
@property (nonatomic, strong) UIView *statCard;
@property (nonatomic, strong) UILabel *totalLabel;
@property (nonatomic, strong) UILabel *amountLabel;
@property (nonatomic, strong) UILabel *amountCapLabel;
@property (nonatomic, strong) UILabel *totalCapLabel;
@property (nonatomic, strong) UIView *tableCard;
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) UILabel *headName;
@property (nonatomic, strong) UILabel *headUnit;
@property (nonatomic, strong) UILabel *headAmount;
@property (nonatomic, strong) UILabel *footLabel;
@property (nonatomic, strong) UILabel *footUnit;
@property (nonatomic, strong) UILabel *footAmount;
@property (nonatomic, strong) NSArray *rows;
@property (nonatomic) BOOL hasRate;
@property (nonatomic) double grandUnits;
@property (nonatomic) double grandAmount;
@end

@implementation JGSummaryVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = JG_BG;
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"yyyy-MM";
    self.month = [f stringFromDate:[NSDate date]];

    _monthLabel = [UILabel new];
    _monthLabel.font = JGFont(19, UIFontWeightBold);
    _monthLabel.textColor = JG_INK;
    _monthLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:_monthLabel];

    UIButton *prev = [self arrowButton:@"chevron.left" action:@selector(prevMonth)];
    prev.frame = CGRectMake(0, 0, 40, 40);
    [self.view addSubview:prev];
    [prev setTag:201];
    UIButton *next = [self arrowButton:@"chevron.right" action:@selector(nextMonth)];
    [next setTag:202];
    [self.view addSubview:next];

    _statCard = JGCard(CGRectZero);
    [self.view addSubview:_statCard];
    _totalCapLabel = [self captionLabel:@"总工日"];
    _amountCapLabel = [self captionLabel:@"工资合计"];
    _totalLabel = [self valueLabel];
    _amountLabel = [self valueLabel];
    [_statCard addSubview:_totalCapLabel];
    [_statCard addSubview:_amountCapLabel];
    [_statCard addSubview:_totalLabel];
    [_statCard addSubview:_amountLabel];

    _tableCard = JGCard(CGRectZero);
    [self.view addSubview:_tableCard];

    _headName = [self headLabel:@"姓名" align:NSTextAlignmentLeft];
    _headUnit = [self headLabel:@"工日" align:NSTextAlignmentRight];
    _headAmount = [self headLabel:@"工资" align:NSTextAlignmentRight];
    [_tableCard addSubview:_headName];
    [_tableCard addSubview:_headUnit];
    [_tableCard addSubview:_headAmount];

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.dataSource = self;
    _table.delegate = self;
    _table.rowHeight = 48;
    _table.backgroundColor = UIColor.clearColor;
    _table.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    _table.separatorInset = UIEdgeInsetsMake(0, 16, 0, 16);
    _table.separatorColor = JG_LINE;
    _table.showsVerticalScrollIndicator = NO;
    [_table registerClass:[JGRowCell class] forCellReuseIdentifier:@"r"];
    [_tableCard addSubview:_table];

    _footLabel = [self footLabel:@"合计" align:NSTextAlignmentLeft];
    _footUnit = [self footLabel:@"" align:NSTextAlignmentRight];
    _footAmount = [self footLabel:@"" align:NSTextAlignmentRight];
    [_tableCard addSubview:_footLabel];
    [_tableCard addSubview:_footUnit];
    [_tableCard addSubview:_footAmount];

    [self reloadData];
}

- (UILabel *)captionLabel:(NSString *)t {
    UILabel *l = [UILabel new];
    l.text = t;
    l.font = JGFont(12, UIFontWeightMedium);
    l.textColor = JG_MUTED;
    return l;
}
- (UILabel *)valueLabel {
    UILabel *l = [UILabel new];
    l.font = JGFont(26, UIFontWeightBold);
    l.textColor = JG_INK;
    l.text = @"0";
    return l;
}
- (UILabel *)headLabel:(NSString *)t align:(NSTextAlignment)a {
    UILabel *l = [UILabel new];
    l.text = t;
    l.font = JGFont(12, UIFontWeightSemibold);
    l.textColor = JG_MUTED;
    l.textAlignment = a;
    return l;
}
- (UILabel *)footLabel:(NSString *)t align:(NSTextAlignment)a {
    UILabel *l = [UILabel new];
    l.text = t;
    l.font = JGFont(16, UIFontWeightBold);
    l.textColor = JG_INK;
    l.textAlignment = a;
    return l;
}
- (UIButton *)arrowButton:(NSString *)icon action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    [b setImage:[UIImage systemImageNamed:icon] forState:UIControlStateNormal];
    b.tintColor = JG_INK2;
    b.backgroundColor = UIColor.whiteColor;
    b.layer.cornerRadius = 10;
    b.layer.borderWidth = 1;
    b.layer.borderColor = JG_LINE.CGColor;
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat W = self.view.bounds.size.width;
    CGFloat H = self.view.bounds.size.height;
    CGFloat top = self.view.safeAreaInsets.top;

    UIButton *prev = [self.view viewWithTag:201];
    UIButton *next = [self.view viewWithTag:202];
    prev.frame = CGRectMake(16, top + 8, 40, 40);
    next.frame = CGRectMake(W - 56, top + 8, 40, 40);
    _monthLabel.frame = CGRectMake(64, top + 8, W - 128, 40);

    _statCard.frame = CGRectMake(16, top + 58, W - 32, 92);
    CGFloat half = (W - 32) / 2;
    _totalCapLabel.frame = CGRectMake(16, 16, half - 24, 16);
    _totalLabel.frame = CGRectMake(16, 36, half - 24, 36);
    _amountCapLabel.frame = CGRectMake(half + 4, 16, half - 24, 16);
    _amountLabel.frame = CGRectMake(half + 4, 36, half - 24, 36);

    CGFloat tableTop = top + 162;
    CGFloat botInset = self.view.safeAreaInsets.bottom;
    if (self.tabBarController) botInset = MAX(botInset, self.tabBarController.tabBar.bounds.size.height);
    CGFloat tableH = H - botInset - tableTop - 12;
    _tableCard.frame = CGRectMake(16, tableTop, W - 32, tableH);

    CGFloat cw = W - 32;
    _headName.frame = CGRectMake(16, 12, cw - 240, 16);
    _headUnit.frame = CGRectMake(cw - 34 - 80 - (_hasRate ? 100 : 0), 12, 80, 16);
    _headAmount.frame = CGRectMake(cw - 34 - (_hasRate ? 100 : 0), 12, _hasRate ? 100 : 0, 16);
    _headAmount.hidden = !_hasRate;

    _table.frame = CGRectMake(0, 36, cw, tableH - 36 - 54);

    _footLabel.frame = CGRectMake(16, tableH - 46, cw - 240, 34);
    _footUnit.frame = CGRectMake(cw - 34 - 80 - (_hasRate ? 100 : 0), tableH - 46, 80, 34);
    _footAmount.frame = CGRectMake(cw - 34 - (_hasRate ? 100 : 0), tableH - 46, _hasRate ? 100 : 0, 34);
    _footAmount.hidden = !_hasRate;
}

#pragma mark - 数据

- (void)reloadData {
    JGStore *st = [JGStore shared];
    NSMutableArray *rows = [NSMutableArray array];
    double grandU = 0, grandA = 0;
    BOOL hasRate = NO;

    for (JGWorker *w in st.workers) {
        double u = 0;
        for (NSString *day in st.days) {
            if (![day hasPrefix:self.month]) continue;
            u += [st unitsOf:st.days[day][w.wid]];
        }
        double amt = u * w.rate;
        if (w.rate > 0) hasRate = YES;
        grandU += u; grandA += amt;
        [rows addObject:@{@"w": w, @"u": @(u), @"a": @(amt)}];
    }
    self.rows = rows;
    self.hasRate = hasRate;
    self.grandUnits = grandU;
    self.grandAmount = grandA;

    NSArray *a = [self.month componentsSeparatedByString:@"-"];
    _monthLabel.text = [NSString stringWithFormat:@"%d 年 %d 月", [a[0] intValue], [a[1] intValue]];
    _totalLabel.text = JGFmt(grandU);
    if (hasRate) {
        _amountCapLabel.text = @"工资合计";
        _amountLabel.text = [NSString stringWithFormat:@"¥%@", JGMoney(grandA)];
    } else {
        _amountCapLabel.text = @"人数";
        _amountLabel.text = [NSString stringWithFormat:@"%ld", (long)st.workers.count];
    }
    _footUnit.text = JGFmt(grandU);
    _footAmount.text = hasRate ? [NSString stringWithFormat:@"¥%@", JGMoney(grandA)] : @"";
    [_table reloadData];
    [self.view setNeedsLayout];
}

- (void)prevMonth { [self shiftMonth:-1]; }
- (void)nextMonth { [self shiftMonth:1]; }

- (void)shiftMonth:(NSInteger)n {
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"yyyy-MM";
    NSDate *d = [f dateFromString:self.month];
    d = [NSCalendar.currentCalendar dateByAddingUnit:NSCalendarUnitMonth value:n toDate:d options:0];
    self.month = [f stringFromDate:d];
    [self reloadData];
}

#pragma mark - Table

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.rows.count; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    JGRowCell *c = [tableView dequeueReusableCellWithIdentifier:@"r" forIndexPath:indexPath];
    NSDictionary *r = self.rows[indexPath.row];
    JGWorker *w = r[@"w"];
    c.nameLabel.text = w.name;
    c.unitLabel.text = JGFmt([r[@"u"] doubleValue]);
    if (w.rate > 0) {
        c.amountLabel.text = [NSString stringWithFormat:@"¥%@", JGMoney([r[@"a"] doubleValue])];
    } else {
        c.amountLabel.text = @"";
    }
    c.backgroundColor = UIColor.whiteColor;
    return c;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    JGWorker *w = self.rows[indexPath.row][@"w"];
    JGCalendarVC *cal = [[JGCalendarVC alloc] initWithWorker:w.wid month:self.month];
    cal.modalPresentationStyle = UIModalPresentationPageSheet;
    [self presentViewController:cal animated:YES completion:nil];
}

@end

#pragma mark - 日历
@interface JGCalendarVC ()
@property (nonatomic, copy) NSString *wid;
@property (nonatomic, copy) NSString *month;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subLabel;
@property (nonatomic, strong) UILabel *statsLabel;
@property (nonatomic, strong) UIView *gridBox;
@property (nonatomic, strong) NSMutableArray<UIView *> *cells;
@property (nonatomic, strong) UILabel *legend;
@end

@implementation JGCalendarVC

- (instancetype)initWithWorker:(NSString *)wid month:(NSString *)month {
    if (self = [super init]) { _wid = [wid copy]; _month = [month copy]; }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = JG_CARD;
    self.cells = [NSMutableArray array];

    _titleLabel = [UILabel new];
    _titleLabel.font = JGFont(18, UIFontWeightBold);
    _titleLabel.textColor = JG_INK;
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:_titleLabel];

    _subLabel = [UILabel new];
    _subLabel.font = JGFont(12, UIFontWeightMedium);
    _subLabel.textColor = JG_MUTED;
    _subLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:_subLabel];

    UIButton *prev = [UIButton buttonWithType:UIButtonTypeCustom];
    [prev setImage:[UIImage systemImageNamed:@"chevron.left"] forState:UIControlStateNormal];
    prev.tintColor = JG_INK2;
    prev.tag = 301;
    [prev addTarget:self action:@selector(prevMonth) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:prev];
    UIButton *next = [UIButton buttonWithType:UIButtonTypeCustom];
    [next setImage:[UIImage systemImageNamed:@"chevron.right"] forState:UIControlStateNormal];
    next.tintColor = JG_INK2;
    next.tag = 302;
    [next addTarget:self action:@selector(nextMonth) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:next];

    _statsLabel = [UILabel new];
    _statsLabel.font = JGFont(13, UIFontWeightMedium);
    _statsLabel.textColor = JG_INK2;
    _statsLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:_statsLabel];

    _gridBox = [UIView new];
    [self.view addSubview:_gridBox];

    NSArray *wd = @[@"日", @"一", @"二", @"三", @"四", @"五", @"六"];
    for (NSString *t in wd) {
        UILabel *l = [UILabel new];
        l.text = t;
        l.font = JGFont(11, UIFontWeightMedium);
        l.textColor = JG_MUTED;
        l.textAlignment = NSTextAlignmentCenter;
        l.tag = 400;
        [_gridBox addSubview:l];
    }

    _legend = [UILabel new];
    _legend.font = JGFont(11, UIFontWeightRegular);
    _legend.textColor = JG_MUTED;
    _legend.textAlignment = NSTextAlignmentCenter;
    _legend.text = @"深蓝 一天 · 浅蓝 半天/小时 · 橙 休息 · 灰 未记";
    _legend.adjustsFontSizeToFitWidth = YES;
    [self.view addSubview:_legend];

    UIButton *close = [UIButton buttonWithType:UIButtonTypeCustom];
    [close setTitle:@"关闭" forState:UIControlStateNormal];
    close.titleLabel.font = JGFont(16, UIFontWeightSemibold);
    [close setTitleColor:JG_INK2 forState:UIControlStateNormal];
    close.backgroundColor = [UIColor colorWithRed:0.957 green:0.961 blue:0.969 alpha:1];
    close.layer.cornerRadius = 12;
    [close addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    close.tag = 303;
    [self.view addSubview:close];

    [self build];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)prevMonth {
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"yyyy-MM";
    NSDate *d = [f dateFromString:self.month];
    d = [NSCalendar.currentCalendar dateByAddingUnit:NSCalendarUnitMonth value:-1 toDate:d options:0];
    self.month = [f stringFromDate:d];
    [self build];
}

- (void)nextMonth {
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"yyyy-MM";
    NSDate *d = [f dateFromString:self.month];
    d = [NSCalendar.currentCalendar dateByAddingUnit:NSCalendarUnitMonth value:1 toDate:d options:0];
    self.month = [f stringFromDate:d];
    [self build];
}

- (void)build {
    JGStore *st = [JGStore shared];
    JGWorker *wk = nil;
    for (JGWorker *w in st.workers) if ([w.wid isEqualToString:self.wid]) { wk = w; break; }
    _titleLabel.text = wk.name ?: @"";
    NSArray *a = [self.month componentsSeparatedByString:@"-"];
    _subLabel.text = [NSString stringWithFormat:@"%d 年 %d 月", [a[0] intValue], [a[1] intValue]];

    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"yyyy-MM";
    NSDate *first = [f dateFromString:self.month];
    NSCalendar *cal = [NSCalendar currentCalendar];
    NSRange daysR = [cal rangeOfUnit:NSCalendarUnitDay inUnit:NSCalendarUnitMonth forDate:first];
    NSInteger lead = [cal component:NSCalendarUnitWeekday fromDate:first] - 1;

    for (UIView *v in self.cells) [v removeFromSuperview];
    [self.cells removeAllObjects];

    NSInteger workDays = 0, restDays = 0;
    double units = 0;
    NSInteger totalCells = lead + daysR.length;
    NSInteger rowsN = (totalCells + 6) / 7;

    for (NSInteger i = 0; i < rowsN * 7; i++) {
        UIView *c = [UIView new];
        c.layer.cornerRadius = 9;
        c.layer.cornerCurve = kCACornerCurveContinuous;
        c.backgroundColor = UIColor.whiteColor;
        c.tag = 500;

        NSInteger day = i - lead + 1;
        if (day >= 1 && day <= (NSInteger)daysR.length) {
            NSString *key = [NSString stringWithFormat:@"%@-%02ld", self.month, (long)day];
            JGEntry *e = [st entryOn:key worker:self.wid];
            UILabel *num = [UILabel new];
            num.text = [NSString stringWithFormat:@"%ld", (long)day];
            num.font = JGFont(15, UIFontWeightSemibold);
            num.textAlignment = NSTextAlignmentCenter;
            num.tag = 501;
            [c addSubview:num];
            UILabel *sub = [UILabel new];
            sub.font = JGFont(9.5, UIFontWeightSemibold);
            sub.textAlignment = NSTextAlignmentCenter;
            sub.tag = 502;
            [c addSubview:sub];

            UIColor *fg = JG_MUTED;
            NSString *subText = @"";
            if (e) {
                if (e.kind == JGKindRest) {
                    c.backgroundColor = JG_ORANGE_BG;
                    num.textColor = JG_ORANGE;
                    sub.textColor = JG_ORANGE;
                    subText = @"休息";
                    restDays++;
                } else {
                    double u = [st unitsOf:e];
                    units += u;
                    workDays++;
                    if (u >= 0.999) {
                        c.backgroundColor = JG_PRIMARY;
                        num.textColor = UIColor.whiteColor;
                        sub.textColor = [UIColor colorWithWhite:1 alpha:0.88];
                        subText = (u > 1.001) ? [NSString stringWithFormat:@"%@工", JGFmt(u)] : @"一天";
                    } else {
                        c.backgroundColor = JG_PRIMARY_BG;
                        num.textColor = JG_PRIMARY;
                        sub.textColor = JG_PRIMARY;
                        if (e.kind == JGKindHalf) subText = @"半天";
                        else if (e.kind == JGKindHours) subText = [NSString stringWithFormat:@"%@h", JGFmtH(e.hours)];
                        else subText = [NSString stringWithFormat:@"%@工", JGFmt(u)];
                    }
                }
            } else {
                num.textColor = JG_MUTED;
                fg = JG_MUTED;
            }
            if ([key isEqualToString:JGToday()]) {
                c.layer.borderWidth = 1.5;
                c.layer.borderColor = [UIColor colorWithWhite:0.06 alpha:0.6].CGColor;
            }
            sub.text = subText;
            (void)fg;
        } else {
            c.backgroundColor = UIColor.clearColor;
        }
        [self.gridBox addSubview:c];
        [self.cells addObject:c];
    }
    _statsLabel.text = [NSString stringWithFormat:@"上班 %ld 天 · 休息 %ld 天 · 工日 %@", (long)workDays, (long)restDays, JGFmt(units)];
    [self.view setNeedsLayout];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat W = self.view.bounds.size.width;
    CGFloat top = self.view.safeAreaInsets.top;
    UIButton *prev = [self.view viewWithTag:301];
    UIButton *next = [self.view viewWithTag:302];
    UIButton *close = [self.view viewWithTag:303];

    prev.frame = CGRectMake(16, top + 12, 36, 36);
    next.frame = CGRectMake(W - 52, top + 12, 36, 36);
    _titleLabel.frame = CGRectMake(60, top + 8, W - 120, 24);
    _subLabel.frame = CGRectMake(60, top + 32, W - 120, 16);
    _statsLabel.frame = CGRectMake(16, top + 56, W - 32, 20);

    CGFloat gridTop = top + 86;
    CGFloat side = 16;
    CGFloat cellW = (W - side * 2 - 6 * 4) / 7.0;
    CGFloat cellH = 46;
    NSInteger rowsN = (self.cells.count + 6) / 7;
    _gridBox.frame = CGRectMake(side, gridTop, W - side * 2, rowsN * (cellH + 4) + 20);

    // 星期标题
    NSInteger wi = 0;
    for (UIView *v in _gridBox.subviews) {
        if (v.tag == 400) {
            v.frame = CGRectMake(wi * (cellW + 4), 0, cellW, 16);
            wi++;
        }
    }
    for (NSInteger i = 0; i < (NSInteger)self.cells.count; i++) {
        NSInteger r = i / 7, c = i % 7;
        UIView *cell = self.cells[i];
        cell.frame = CGRectMake(c * (cellW + 4), 20 + r * (cellH + 4), cellW, cellH);
        UILabel *num = [cell viewWithTag:501];
        UILabel *sub = [cell viewWithTag:502];
        num.frame = CGRectMake(0, 7, cellW, 18);
        sub.frame = CGRectMake(0, cellH - 16, cellW, 12);
    }

    CGFloat legendY = CGRectGetMaxY(_gridBox.frame) + 6;
    _legend.frame = CGRectMake(16, legendY, W - 32, 16);
    CGFloat safeB = self.view.safeAreaInsets.bottom;
    close.frame = CGRectMake(16, self.view.bounds.size.height - safeB - 58, W - 32, 48);
}

@end
