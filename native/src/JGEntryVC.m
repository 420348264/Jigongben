#import "JGEntryVC.h"
#import "JGUI.h"

@interface JGWorkerCell : UITableViewCell
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *valLabel;
@property (nonatomic, strong) NSMutableArray<UIButton *> *chips;
@property (nonatomic, copy) void (^onTap)(JGKind kind, BOOL custom);
- (void)configureWithWorker:(JGWorker *)w entry:(JGEntry *)e store:(JGStore *)store;
@end

@implementation JGWorkerCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    if (self = [super initWithStyle:style reuseIdentifier:reuseIdentifier]) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = UIColor.clearColor;
        _nameLabel = [UILabel new];
        _nameLabel.font = JGFont(17, UIFontWeightSemibold);
        _nameLabel.textColor = JG_INK;
        [self.contentView addSubview:_nameLabel];

        _valLabel = [UILabel new];
        _valLabel.font = JGFont(13, UIFontWeightMedium);
        _valLabel.textColor = JG_MUTED;
        _valLabel.textAlignment = NSTextAlignmentRight;
        [self.contentView addSubview:_valLabel];

        _chips = [NSMutableArray array];
        NSArray *titles = @[@"半天", @"一天", @"休息", @"自定义"];
        for (NSString *t in titles) {
            UIButton *b = JGChip(t);
            b.tag = 100 + _chips.count;
            [b addTarget:self action:@selector(chipTapped:) forControlEvents:UIControlEventTouchUpInside];
            [self.contentView addSubview:b];
            [_chips addObject:b];
        }

        UIView *line = [UIView new];
        line.tag = 999;
        line.backgroundColor = JG_LINE;
        [self.contentView addSubview:line];
    }
    return self;
}

- (void)chipTapped:(UIButton *)sender {
    NSInteger idx = sender.tag - 100;
    if (idx == 3) { if (self.onTap) self.onTap(JGKindHours, YES); return; }
    JGKind k = idx == 0 ? JGKindHalf : (idx == 1 ? JGKindFull : JGKindRest);
    if (self.onTap) self.onTap(k, NO);
}

- (void)configureWithWorker:(JGWorker *)w entry:(JGEntry *)e store:(JGStore *)store {
    self.nameLabel.text = w.name;

    NSString *val = @"—";
    UIColor *vc = JG_MUTED;
    if (e) {
        switch (e.kind) {
            case JGKindHalf: val = @"半天"; vc = JG_PRIMARY; break;
            case JGKindFull: val = @"一天"; vc = JG_PRIMARY; break;
            case JGKindRest: val = @"休息"; vc = JG_ORANGE; break;
            case JGKindHours: val = [NSString stringWithFormat:@"%@ 小时", JGFmtH(e.hours)]; vc = JG_PRIMARY; break;
            default: break;
        }
    }
    self.valLabel.text = val;
    self.valLabel.textColor = vc;

    NSArray *defaults = @[@"半天", @"一天", @"休息", @"自定义"];
    for (NSInteger i = 0; i < self.chips.count; i++) {
        UIButton *b = self.chips[i];
        BOOL on = NO;
        NSString *title = defaults[i];
        if (i == 3) {
            on = (e && e.kind == JGKindHours);
            if (on) title = [NSString stringWithFormat:@"%@小时", JGFmtH(e.hours)];
        } else if (e) {
            JGKind k = i == 0 ? JGKindHalf : (i == 1 ? JGKindFull : JGKindRest);
            on = (e.kind == k);
        }
        [b setTitle:title forState:UIControlStateNormal];
        b.selected = on;
        if (on) {
            UIColor *bg = (i == 2) ? JG_ORANGE : JG_PRIMARY;
            b.backgroundColor = bg;
            b.layer.borderColor = bg.CGColor;
            [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        } else {
            b.backgroundColor = [UIColor colorWithRed:0.973 green:0.976 blue:0.980 alpha:1.0];
            b.layer.borderColor = JG_LINE.CGColor;
            [b setTitleColor:JG_INK2 forState:UIControlStateNormal];
        }
        b.alpha = 1.0;
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.contentView.bounds.size.width;
    self.nameLabel.frame = CGRectMake(16, 12, W - 190, 24);
    self.valLabel.frame = CGRectMake(W - 180, 13, 164, 22);

    CGFloat gap = 8, x0 = 16;
    CGFloat bw = (W - x0 * 2 - gap * 3) / 4.0;
    for (NSInteger i = 0; i < self.chips.count; i++) {
        UIButton *b = self.chips[i];
        b.frame = CGRectMake(x0 + i * (bw + gap), 44, bw, 34);
    }
    UIView *line = [self.contentView viewWithTag:999];
    line.frame = CGRectMake(16, self.contentView.bounds.size.height - 0.5, W - 16, 0.5);
}

@end

#pragma mark -

@interface JGEntryVC () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property (nonatomic, copy) NSString *day;
@property (nonatomic) BOOL unlocked;
@property (nonatomic, strong) NSTimer *lockTimer;
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) UILabel *dateLabel;
@property (nonatomic, strong) UILabel *weekLabel;
@property (nonatomic, strong) UILabel *lockLabel;
@property (nonatomic, strong) UIImageView *lockIcon;
@property (nonatomic, strong) UIView *lockBar;
@property (nonatomic, strong) UIButton *lockBtn;
@property (nonatomic, strong) UIButton *prevBtn;
@property (nonatomic, strong) UIButton *nextBtn;
@property (nonatomic, strong) UIButton *fillBtn;
@property (nonatomic, strong) UIButton *btnCopy;
@property (nonatomic, strong) UIView *bottomBar;
@end

@implementation JGEntryVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = JG_BG;
    self.day = JGToday();

    _dateLabel = [UILabel new];
    _dateLabel.font = JGFont(19, UIFontWeightBold);
    _dateLabel.textColor = JG_INK;
    _dateLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:_dateLabel];

    _weekLabel = [UILabel new];
    _weekLabel.font = JGFont(12, UIFontWeightMedium);
    _weekLabel.textColor = JG_MUTED;
    _weekLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:_weekLabel];

    _prevBtn = [self arrowButton:@"chevron.left" action:@selector(prevDay)];
    _nextBtn = [self arrowButton:@"chevron.right" action:@selector(nextDay)];
    [self.view addSubview:_prevBtn];
    [self.view addSubview:_nextBtn];

    _lockBar = [UIView new];
    _lockBar.backgroundColor = [UIColor colorWithRed:0.937 green:0.941 blue:0.953 alpha:1.0];
    _lockBar.layer.cornerRadius = 11;
    _lockBar.layer.cornerCurve = kCACornerCurveContinuous;
    [self.view addSubview:_lockBar];

    _lockIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"lock.fill"]];
    _lockIcon.tintColor = JG_MUTED;
    _lockIcon.contentMode = UIViewContentModeScaleAspectFit;
    [_lockBar addSubview:_lockIcon];

    _lockLabel = [UILabel new];
    _lockLabel.font = JGFont(13, UIFontWeightMedium);
    _lockLabel.textColor = JG_INK2;
    [_lockBar addSubview:_lockLabel];

    _lockBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    _lockBtn.titleLabel.font = JGFont(14, UIFontWeightSemibold);
    [_lockBtn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    _lockBtn.backgroundColor = JG_PRIMARY;
    _lockBtn.layer.cornerRadius = 8;
    _lockBtn.layer.cornerCurve = kCACornerCurveContinuous;
    [_lockBtn addTarget:self action:@selector(toggleLock) forControlEvents:UIControlEventTouchUpInside];
    [_lockBar addSubview:_lockBtn];

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.dataSource = self;
    _table.delegate = self;
    _table.backgroundColor = JG_CARD;
    _table.layer.cornerRadius = 14;
    _table.layer.cornerCurve = kCACornerCurveContinuous;
    _table.clipsToBounds = YES;
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.rowHeight = 92;
    _table.showsVerticalScrollIndicator = NO;
    [_table registerClass:[JGWorkerCell class] forCellReuseIdentifier:@"w"];
    [self.view addSubview:_table];

    _bottomBar = [UIView new];
    _bottomBar.backgroundColor = UIColor.clearColor;
    [self.view addSubview:_bottomBar];

    _fillBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    [_fillBtn setTitle:@"全部一天" forState:UIControlStateNormal];
    _fillBtn.titleLabel.font = JGFont(16, UIFontWeightSemibold);
    [_fillBtn setTitleColor:JG_INK2 forState:UIControlStateNormal];
    _fillBtn.backgroundColor = UIColor.whiteColor;
    _fillBtn.layer.cornerRadius = 12;
    _fillBtn.layer.borderWidth = 1;
    _fillBtn.layer.borderColor = JG_LINE.CGColor;
    [_fillBtn addTarget:self action:@selector(fillAll) forControlEvents:UIControlEventTouchUpInside];
    [_bottomBar addSubview:_fillBtn];

    _btnCopy = [UIButton buttonWithType:UIButtonTypeCustom];
    [_btnCopy setTitle:@"复制文字" forState:UIControlStateNormal];
    _btnCopy.titleLabel.font = JGFont(16, UIFontWeightSemibold);
    [_btnCopy setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    _btnCopy.backgroundColor = JG_PRIMARY;
    _btnCopy.layer.cornerRadius = 12;
    [_btnCopy addTarget:self action:@selector(copyDay) forControlEvents:UIControlEventTouchUpInside];
    [_bottomBar addSubview:_btnCopy];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(lockNow)
                                                 name:UIApplicationDidEnterBackgroundNotification object:nil];

    [self refresh];
}

- (UIButton *)arrowButton:(NSString *)icon action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    UIImage *img = [UIImage systemImageNamed:icon];
    [b setImage:img forState:UIControlStateNormal];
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
    CGFloat bot = self.view.safeAreaInsets.bottom;
    if (self.tabBarController) bot = MAX(bot, self.tabBarController.tabBar.bounds.size.height);

    _prevBtn.frame = CGRectMake(16, top + 8, 40, 40);
    _nextBtn.frame = CGRectMake(W - 56, top + 8, 40, 40);
    _dateLabel.frame = CGRectMake(64, top + 10, W - 128, 24);
    _weekLabel.frame = CGRectMake(64, top + 34, W - 128, 16);

    _lockBar.frame = CGRectMake(16, top + 60, W - 32, 44);
    _lockIcon.frame = CGRectMake(12, 14, 16, 16);
    _lockLabel.frame = CGRectMake(36, 0, W - 160, 44);
    _lockBtn.frame = CGRectMake(W - 32 - 12 - 76, 7, 76, 30);

    CGFloat bottomH = 78 + bot;
    _bottomBar.frame = CGRectMake(0, H - bottomH, W, bottomH);
    _fillBtn.frame = CGRectMake(16, 10, (W - 44) / 2, 50);
    _btnCopy.frame = CGRectMake(16 + (W - 44) / 2 + 12, 10, (W - 44) / 2, 50);

    CGFloat tableTop = top + 112;
    CGFloat tableH = H - bottomH - tableTop - 8;
    _table.frame = CGRectMake(16, tableTop, W - 32, tableH);
}

#pragma mark - 数据

- (void)refresh {
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"yyyy-MM-dd";
    NSDate *d = [f dateFromString:self.day];
    _dateLabel.text = [NSString stringWithFormat:@"%ld月%ld日", (long)([NSCalendar.currentCalendar component:NSCalendarUnitMonth fromDate:d]),
                       (long)([NSCalendar.currentCalendar component:NSCalendarUnitDay fromDate:d])];
    NSString *tag = [self.day isEqualToString:JGToday()] ? @" · 今天" : @"";
    _weekLabel.text = [NSString stringWithFormat:@"周%@%@", JGWeekday(self.day), tag];

    if (self.unlocked) {
        _lockBar.backgroundColor = [UIColor colorWithRed:1.0 green:0.973 blue:0.898 alpha:1.0];
        _lockIcon.image = [UIImage systemImageNamed:@"lock.open.fill"];
        _lockIcon.tintColor = JG_ORANGE;
        _lockLabel.text = @"已解锁 · 可以修改";
        _lockLabel.textColor = JG_ORANGE;
        [_lockBtn setTitle:@"锁定" forState:UIControlStateNormal];
        _lockBtn.backgroundColor = JG_ORANGE;
    } else {
        _lockBar.backgroundColor = [UIColor colorWithRed:0.937 green:0.941 blue:0.953 alpha:1.0];
        _lockIcon.image = [UIImage systemImageNamed:@"lock.fill"];
        _lockIcon.tintColor = JG_MUTED;
        _lockLabel.text = @"已锁定 · 防止误触";
        _lockLabel.textColor = JG_INK2;
        [_lockBtn setTitle:@"解锁" forState:UIControlStateNormal];
        _lockBtn.backgroundColor = JG_PRIMARY;
    }
    [_table reloadData];
}

- (void)reloadData {
    [self lockNow];
    [self refresh];
}

- (void)showDay:(NSString *)day {
    if (!day.length) return;
    self.day = day;
    [self lockNow];
    [self refresh];
}

- (void)prevDay { [self shiftDay:-1]; }
- (void)nextDay { [self shiftDay:1]; }

- (void)shiftDay:(NSInteger)n {
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"yyyy-MM-dd";
    NSDate *d = [f dateFromString:self.day];
    d = [NSCalendar.currentCalendar dateByAddingUnit:NSCalendarUnitDay value:n toDate:d options:0];
    self.day = [f stringFromDate:d];
    [self lockNow];
    [self refresh];
}

#pragma mark - 锁定

- (void)toggleLock {
    if (self.unlocked) { [self lockNow]; }
    else {
        self.unlocked = YES;
        [self scheduleAutoLock];
        JGHaptic();
    }
    [self refresh];
}

- (void)scheduleAutoLock {
    [self.lockTimer invalidate];
    self.lockTimer = [NSTimer scheduledTimerWithTimeInterval:90 target:self selector:@selector(autoLock) userInfo:nil repeats:NO];
}

- (void)autoLock {
    if (!self.unlocked) return;
    [self lockNow];
    [self refresh];
    JGToast(@"闲置一会儿，已自动锁定");
}

- (void)lockNow {
    if (!self.unlocked) return;
    self.unlocked = NO;
    [self.lockTimer invalidate];
    self.lockTimer = nil;
    [_table reloadData];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self lockNow];
}

#pragma mark - 操作

- (void)setKind:(JGKind)kind forWorker:(JGWorker *)w {
    if (!self.unlocked) { JGToast(@"先点上方「解锁」才能修改"); return; }
    JGEntry *cur = [[JGStore shared] entryOn:self.day worker:w.wid];
    if (kind != JGKindHours && cur && cur.kind == kind) {
        [[JGStore shared] setEntry:nil on:self.day worker:w.wid];
    } else {
        [[JGStore shared] setEntry:[JGEntry entry:kind] on:self.day worker:w.wid];
    }
    [[JGStore shared] save];
    [self scheduleAutoLock];
    JGHaptic();
    [self refresh];
}

- (void)askHoursForWorker:(JGWorker *)w {
    if (!self.unlocked) { JGToast(@"先点上方「解锁」才能修改"); return; }
    JGEntry *cur = [[JGStore shared] entryOn:self.day worker:w.wid];
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:w.name
                                                               message:[NSString stringWithFormat:@"输入今天干了几小时（一天算 %@ 小时）", JGFmtH([JGStore shared].hoursPerDay)]
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.keyboardType = UIKeyboardTypeDecimalPad;
        tf.placeholder = @"例如 7.5";
        if (cur && cur.kind == JGKindHours) tf.text = JGFmtH(cur.hours);
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *t = ac.textFields.firstObject.text;
        double h = [t doubleValue];
        if (h <= 0 || h > 24) { JGToast(@"小时数填得不对"); return; }
        [[JGStore shared] setEntry:[JGEntry entryHours:h] on:weakSelf.day worker:w.wid];
        [[JGStore shared] save];
        JGHaptic();
        [weakSelf refresh];
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)fillAll {
    if (!self.unlocked) { JGToast(@"先点上方「解锁」才能修改"); return; }
    NSInteger n = 0;
    for (JGWorker *w in [JGStore shared].workers) {
        if (![[JGStore shared] entryOn:self.day worker:w.wid]) {
            [[JGStore shared] setEntry:[JGEntry entry:JGKindFull] on:self.day worker:w.wid];
            n++;
        }
    }
    if (!n) { JGToast(@"今天都已经记过了"); return; }
    [[JGStore shared] save];
    JGHaptic();
    [self refresh];
    JGToast([NSString stringWithFormat:@"已把 %ld 人记为一天", (long)n]);
}

- (void)copyDay {
    JGStore *st = [JGStore shared];
    NSMutableArray *parts = [NSMutableArray array];
    for (JGWorker *w in st.workers) {
        JGEntry *e = [st entryOn:self.day worker:w.wid];
        if (!e) continue;
        NSString *t = w.name;
        switch (e.kind) {
            case JGKindHalf: t = [t stringByAppendingString:@" 半天"]; break;
            case JGKindFull: t = [t stringByAppendingString:@" 一天"]; break;
            case JGKindRest: t = [t stringByAppendingString:@" 休息"]; break;
            case JGKindHours: t = [t stringByAppendingFormat:@" %@小时", JGFmtH(e.hours)]; break;
            default: break;
        }
        [parts addObject:t];
    }
    if (!parts.count) { JGToast(@"这一天还没记录"); return; }
    NSString *s = [NSString stringWithFormat:@"%@（周%@）共 %@ 个工\n%@",
                   JGShortDate(self.day), JGWeekday(self.day), JGFmt([st totalUnitsOn:self.day]),
                   [parts componentsJoinedByString:@"、"]];
    UIPasteboard.generalPasteboard.string = s;
    JGHaptic();
    JGToast(@"已复制，可直接粘贴到微信群");
}

#pragma mark - Table

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [JGStore shared].workers.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    JGWorkerCell *cell = [tableView dequeueReusableCellWithIdentifier:@"w" forIndexPath:indexPath];
    JGWorker *w = [JGStore shared].workers[indexPath.row];
    JGEntry *e = [[JGStore shared] entryOn:self.day worker:w.wid];
    [cell configureWithWorker:w entry:e store:[JGStore shared]];
    __weak typeof(self) weakSelf = self;
    cell.onTap = ^(JGKind kind, BOOL custom) {
        if (custom) [weakSelf askHoursForWorker:w];
        else [weakSelf setKind:kind forWorker:w];
    };
    CGFloat alpha = self.unlocked ? 1.0 : 0.72;
    for (UIButton *b in cell.chips) b.alpha = alpha;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}

@end
