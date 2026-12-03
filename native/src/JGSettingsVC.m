#import "JGListVC.h"
#import "JGEntryVC.h"
#import "JGSummaryVC.h"
#import "JGUI.h"
#import "JGStore.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface JGSettingsVC () <UITableViewDataSource, UITableViewDelegate, UIDocumentPickerDelegate>
@property (nonatomic, strong) UITableView *table;
@end

@implementation JGSettingsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = JG_BG;

    UILabel *title = [UILabel new];
    title.text = @"设置";
    title.font = JGFont(22, UIFontWeightBold);
    title.textColor = JG_INK;
    title.tag = 701;
    [self.view addSubview:title];

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    _table.dataSource = self;
    _table.delegate = self;
    _table.backgroundColor = JG_BG;
    _table.rowHeight = 50;
    _table.separatorColor = JG_LINE;
    [_table registerClass:[UITableViewCell class] forCellReuseIdentifier:@"c"];
    [self.view addSubview:_table];

    [self reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat W = self.view.bounds.size.width;
    CGFloat H = self.view.bounds.size.height;
    CGFloat top = self.view.safeAreaInsets.top;
    UILabel *title = [self.view viewWithTag:701];
    title.frame = CGRectMake(20, top + 8, W - 40, 32);
    CGFloat botInset = self.view.safeAreaInsets.bottom;
    if (self.tabBarController) botInset = MAX(botInset, self.tabBarController.tabBar.bounds.size.height);
    _table.frame = CGRectMake(0, top + 48, W, H - top - 48 - botInset + 34);
}

- (void)reloadData { [_table reloadData]; }

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 1;
    if (section == 1) return [JGStore shared].workers.count + 1;
    if (section == 2) return 3;
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"计工规则";
        case 1: return @"工人名单";
        case 2: return @"数据与备份";
        default: return @"关于";
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return [NSString stringWithFormat:@"点「自定义」记小时数时，按这个折算工日：例如一天按 %@ 小时，记 6 小时 = %@ 个工。", JGFmtH([JGStore shared].hoursPerDay), JGFmt(6.0 / [JGStore shared].hoursPerDay)];
    if (section == 2) return @"每次修改都会自动存一份备份到 App 里，可在「文件」App → 我的 iPhone → 记工本 找到。";
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *c = [tableView dequeueReusableCellWithIdentifier:@"c" forIndexPath:indexPath];
    c.backgroundColor = UIColor.whiteColor;
    c.textLabel.font = JGFont(16, UIFontWeightRegular);
    c.textLabel.textColor = JG_INK;
    c.detailTextLabel.font = JGFont(14, UIFontWeightRegular);
    c.accessoryType = UITableViewCellAccessoryNone;
    c.selectionStyle = UITableViewCellSelectionStyleDefault;

    JGStore *st = [JGStore shared];
    if (indexPath.section == 0) {
        c.textLabel.text = @"一天算几小时";
        c.detailTextLabel.text = [NSString stringWithFormat:@"%@ 小时", JGFmtH(st.hoursPerDay)];
        c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else if (indexPath.section == 1) {
        if (indexPath.row < (NSInteger)st.workers.count) {
            JGWorker *w = st.workers[indexPath.row];
            c.textLabel.text = w.name;
            c.detailTextLabel.text = w.rate > 0 ? [NSString stringWithFormat:@"¥%@/天", JGMoney(w.rate)] : @"未填日薪";
            c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            c.textLabel.text = @"添加工人";
            c.textLabel.textColor = JG_PRIMARY;
        }
    } else if (indexPath.section == 2) {
        NSArray *t = @[@"导出到 iCloud / 文件", @"从文件恢复", @"从剪贴板恢复"];
        c.textLabel.text = t[indexPath.row];
        c.textLabel.textColor = indexPath.row == 0 ? JG_PRIMARY : JG_INK;
    } else {
        NSArray *t = @[@"版本 1.0（原生版）", @"数据存在本机，不上传"];
        c.textLabel.text = t[indexPath.row];
        c.textLabel.textColor = JG_MUTED;
        c.textLabel.font = JGFont(14, UIFontWeightRegular);
        c.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    return c;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    JGStore *st = [JGStore shared];

    if (indexPath.section == 0) {
        [self editHoursPerDay];
    } else if (indexPath.section == 1) {
        if (indexPath.row < (NSInteger)st.workers.count) [self editWorker:st.workers[indexPath.row]];
        else [self addWorker];
    } else if (indexPath.section == 2) {
        if (indexPath.row == 0) [self exportBackup];
        else if (indexPath.row == 1) [self pickFile];
        else [self pasteRestore];
    }
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section != 1 || indexPath.row >= (NSInteger)[JGStore shared].workers.count) return nil;
    __weak typeof(self) weakSelf = self;
    UIContextualAction *del = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                     title:@"删除"
                                                                   handler:^(UIContextualAction *a, UIView *v, void (^done)(BOOL)) {
        JGWorker *w = [JGStore shared].workers[indexPath.row];
        UIAlertController *ac = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"删除 %@？", w.name]
                                                                   message:@"他名下的历史记录也会一起删除，删了不能恢复。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { done(NO); }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
            [[JGStore shared].workers removeObjectAtIndex:indexPath.row];
            [[JGStore shared] save];
            [weakSelf reloadData];
            done(YES);
        }]];
        [weakSelf presentViewController:ac animated:YES completion:nil];
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[del]];
}

#pragma mark - 编辑

- (void)editHoursPerDay {
    JGStore *st = [JGStore shared];
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"一天算几小时"
                                                               message:@"改完所有历史记录会按新标准重算工日"
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.keyboardType = UIKeyboardTypeDecimalPad;
        tf.text = JGFmtH(st.hoursPerDay);
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        double v = [ac.textFields.firstObject.text doubleValue];
        if (v <= 0 || v > 24) { JGToast(@"小时数填得不对"); return; }
        [JGStore shared].hoursPerDay = v;
        [[JGStore shared] save];
        [weakSelf reloadData];
        JGToast([NSString stringWithFormat:@"已改为一天 %@ 小时", JGFmtH(v)]);
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)editWorker:(JGWorker *)w {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"编辑工人"
                                                               message:@"日薪不填就只统计工日"
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"姓名";
        tf.text = w.name;
    }];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"日薪（元），可不填";
        tf.keyboardType = UIKeyboardTypeDecimalPad;
        tf.text = w.rate > 0 ? JGMoney(w.rate) : @"";
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *name = [ac.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (!name.length) { JGToast(@"名字不能空着"); return; }
        w.name = name;
        w.rate = [ac.textFields[1].text doubleValue];
        [[JGStore shared] save];
        [weakSelf reloadData];
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)addWorker {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"添加工人"
                                                               message:@"先填名字，日薪可以以后再补"
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"姓名"; }];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"添加" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *name = [ac.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (!name.length) { JGToast(@"名字不能空着"); return; }
        [[JGStore shared].workers addObject:[JGWorker workerWithName:name rate:0]];
        [[JGStore shared] save];
        [weakSelf reloadData];
        JGToast([NSString stringWithFormat:@"已添加 %@", name]);
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}

#pragma mark - 备份

- (void)exportBackup {
    [[JGStore shared] writeBackupFile];
    NSURL *url = [[JGStore shared] backupFileURL];
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    av.popoverPresentationController.sourceView = self.view;
    av.popoverPresentationController.sourceRect = CGRectMake(self.view.bounds.size.width / 2, self.view.bounds.size.height - 80, 1, 1);
    [self presentViewController:av animated:YES completion:nil];
}

- (void)pickFile {
    UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON, UTTypePlainText] asCopy:YES];
    p.delegate = self;
    [self presentViewController:p animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (!urls.count) return;
    NSURL *u = urls.firstObject;
    BOOL scoped = [u startAccessingSecurityScopedResource];
    NSData *d = [NSData dataWithContentsOfURL:u];
    if (scoped) [u stopAccessingSecurityScopedResource];
    NSString *text = d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : nil;
    [self applyRestore:text];
}

- (void)pasteRestore {
    [self applyRestore:UIPasteboard.generalPasteboard.string];
}

- (void)applyRestore:(NSString *)text {
    if (!text.length) { JGToast(@"剪贴板里没有备份文字"); return; }
    if ([[JGStore shared] restoreJSON:text]) {
        [self reloadData];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"JGDataChanged" object:nil];
        JGToast([NSString stringWithFormat:@"已恢复：%ld 人，%ld 天记录",
                 (long)[JGStore shared].workers.count, (long)[JGStore shared].days.count]);
    } else {
        JGToast(@"这个备份不对，检查一下是否完整");
    }
}

@end

#pragma mark - TabBar

@implementation JGTabBarController

- (void)viewDidLoad {
    [super viewDidLoad];

    JGEntryVC *e = [JGEntryVC new];
    JGListVC *l = [JGListVC new];
    JGSummaryVC *s = [JGSummaryVC new];
    JGSettingsVC *st = [JGSettingsVC new];

    e.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"记工" image:[UIImage systemImageNamed:@"square.and.pencil"] tag:0];
    l.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"明细" image:[UIImage systemImageNamed:@"list.bullet.rectangle"] tag:1];
    s.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"汇总" image:[UIImage systemImageNamed:@"chart.bar.fill"] tag:2];
    st.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"设置" image:[UIImage systemImageNamed:@"gearshape.fill"] tag:3];

    self.viewControllers = @[e, l, s, st];
    self.tabBar.tintColor = JG_PRIMARY;
    self.tabBar.unselectedItemTintColor = JG_MUTED;
    self.tabBar.backgroundColor = UIColor.whiteColor;

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(openDay:) name:JGOpenDayNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(dataChanged) name:@"JGDataChanged" object:nil];
}

- (void)openDay:(NSNotification *)n {
    NSString *day = n.userInfo[@"day"];
    JGEntryVC *e = (JGEntryVC *)self.viewControllers.firstObject;
    self.selectedIndex = 0;
    [e showDay:day];
}

- (void)dataChanged {
    [(JGEntryVC *)self.viewControllers[0] reloadData];
    [(JGListVC *)self.viewControllers[1] reloadData];
    [(JGSummaryVC *)self.viewControllers[2] reloadData];
    [(JGSettingsVC *)self.viewControllers[3] reloadData];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [(JGSummaryVC *)self.viewControllers[2] reloadData];
}

@end
