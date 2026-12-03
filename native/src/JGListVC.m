#import "JGListVC.h"
#import "JGUI.h"
#import "JGStore.h"

NSString *const JGOpenDayNotification = @"JGOpenDayNotification";

#pragma mark - 明细页

@interface JGDayCell : UITableViewCell
@property (nonatomic, strong) UILabel *dateLabel;
@property (nonatomic, strong) UILabel *weekLabel;
@property (nonatomic, strong) UILabel *totalLabel;
@property (nonatomic, strong) UILabel *namesLabel;
@end

@implementation JGDayCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    if (self = [super initWithStyle:style reuseIdentifier:reuseIdentifier]) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = UIColor.clearColor;
        _dateLabel = [UILabel new];
        _dateLabel.font = JGFont(16, UIFontWeightSemibold);
        _dateLabel.textColor = JG_INK;
        _weekLabel = [UILabel new];
        _weekLabel.font = JGFont(12, UIFontWeightMedium);
        _weekLabel.textColor = JG_MUTED;
        _totalLabel = [UILabel new];
        _totalLabel.font = JGFont(14, UIFontWeightSemibold);
        _totalLabel.textColor = JG_PRIMARY;
        _totalLabel.textAlignment = NSTextAlignmentRight;
        _namesLabel = [UILabel new];
        _namesLabel.font = JGFont(13, UIFontWeightRegular);
        _namesLabel.textColor = JG_INK2;
        _namesLabel.numberOfLines = 0;
        [self.contentView addSubview:_dateLabel];
        [self.contentView addSubview:_weekLabel];
        [self.contentView addSubview:_totalLabel];
        [self.contentView addSubview:_namesLabel];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.contentView.frame = CGRectInset(self.bounds, 0, 3);
    CGFloat W = self.contentView.bounds.size.width;
    _dateLabel.frame = CGRectMake(16, 12, 160, 20);
    _weekLabel.frame = CGRectMake(16, 32, 160, 16);
    _totalLabel.frame = CGRectMake(W - 130, 12, 114, 20);
    _namesLabel.frame = CGRectMake(16, 52, W - 32, self.contentView.bounds.size.height - 60);
}
@end

@interface JGListVC () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) NSArray<NSString *> *days;
@property (nonatomic, strong) UILabel *emptyLabel;
@end

@implementation JGListVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = JG_BG;

    UILabel *title = [UILabel new];
    title.text = @"明细";
    title.font = JGFont(22, UIFontWeightBold);
    title.textColor = JG_INK;
    title.tag = 601;
    [self.view addSubview:title];

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.dataSource = self;
    _table.delegate = self;
    _table.backgroundColor = UIColor.clearColor;
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.showsVerticalScrollIndicator = NO;
    [_table registerClass:[JGDayCell class] forCellReuseIdentifier:@"d"];
    [self.view addSubview:_table];

    _emptyLabel = [UILabel new];
    _emptyLabel.text = @"还没有记录。\n去「记工」页点几下就有了。";
    _emptyLabel.font = JGFont(14, UIFontWeightRegular);
    _emptyLabel.textColor = JG_MUTED;
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.numberOfLines = 0;
    [self.view addSubview:_emptyLabel];

    [self reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat W = self.view.bounds.size.width;
    CGFloat H = self.view.bounds.size.height;
    CGFloat top = self.view.safeAreaInsets.top;
    UILabel *title = [self.view viewWithTag:601];
    title.frame = CGRectMake(20, top + 8, W - 40, 32);
    CGFloat botInset = self.view.safeAreaInsets.bottom;
    if (self.tabBarController) botInset = MAX(botInset, self.tabBarController.tabBar.bounds.size.height);
    _table.frame = CGRectMake(16, top + 52, W - 32, H - top - 52 - botInset - 8);
    _emptyLabel.frame = CGRectMake(40, top + 160, W - 80, 60);
}

- (void)reloadData {
    NSArray *all = [[JGStore shared] sortedDays];
    self.days = [[all reverseObjectEnumerator] allObjects];
    _emptyLabel.hidden = self.days.count > 0;
    [_table reloadData];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.days.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 118;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    JGDayCell *c = [tableView dequeueReusableCellWithIdentifier:@"d" forIndexPath:indexPath];
    NSString *day = self.days[indexPath.row];
    JGStore *st = [JGStore shared];

    c.dateLabel.text = JGShortDate(day);
    NSString *tag = [day isEqualToString:JGToday()] ? @" · 今天" : @"";
    c.weekLabel.text = [NSString stringWithFormat:@"周%@%@", JGWeekday(day), tag];
    c.totalLabel.text = [NSString stringWithFormat:@"%@ 个工", JGFmt([st totalUnitsOn:day])];

    NSMutableArray *parts = [NSMutableArray array];
    for (JGWorker *w in st.workers) {
        JGEntry *e = [st entryOn:day worker:w.wid];
        if (!e) continue;
        NSString *t;
        switch (e.kind) {
            case JGKindHalf: t = [NSString stringWithFormat:@"%@ 半天", w.name]; break;
            case JGKindRest: t = [NSString stringWithFormat:@"%@ 休息", w.name]; break;
            case JGKindHours: t = [NSString stringWithFormat:@"%@ %@小时", w.name, JGFmtH(e.hours)]; break;
            default: t = w.name; break;
        }
        [parts addObject:t];
    }
    c.namesLabel.text = [parts componentsJoinedByString:@"、"];
    c.contentView.backgroundColor = UIColor.whiteColor;
    return c;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [[NSNotificationCenter defaultCenter] postNotificationName:JGOpenDayNotification
                                                        object:nil
                                                      userInfo:@{@"day": self.days[indexPath.row]}];
}

@end
