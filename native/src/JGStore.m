#import "JGStore.h"

@implementation JGWorker
+ (instancetype)workerWithName:(NSString *)name rate:(double)rate {
    JGWorker *w = [JGWorker new];
    w.wid = [[NSUUID UUID].UUIDString substringToIndex:8];
    w.name = name;
    w.rate = rate;
    return w;
}
@end

@implementation JGEntry
+ (instancetype)entry:(JGKind)kind {
    JGEntry *e = [JGEntry new];
    e.kind = kind;
    return e;
}
+ (instancetype)entryHours:(double)h {
    JGEntry *e = [JGEntry new];
    e.kind = JGKindHours;
    e.hours = h;
    return e;
}
@end

@implementation JGStore

+ (instancetype)shared {
    static JGStore *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [JGStore new]; [s load]; });
    return s;
}

- (instancetype)init {
    if (self = [super init]) {
        _workers = [NSMutableArray array];
        _days = [NSMutableDictionary dictionary];
        _hoursPerDay = 9.0;
    }
    return self;
}

#pragma mark - 路径

- (NSString *)dataPath {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    return [docs stringByAppendingPathComponent:@"jigongben.json"];
}

- (NSURL *)backupFileURL {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    return [NSURL fileURLWithPath:[docs stringByAppendingPathComponent:@"记工本备份.json"]];
}

#pragma mark - 序列化

/// 输出成网页版同款格式，保证 App / 网页 / 壳版三端备份互通：
/// 0.5 = 半天，1 = 一天，{"r":1} = 休息，{"h":6} = 6 小时
- (id)valueOfEntry:(JGEntry *)e {
    if (!e) return nil;
    switch (e.kind) {
        case JGKindHalf: return @0.5;
        case JGKindFull: return @1;
        case JGKindRest: return @{@"r": @1};
        case JGKindHours: return @{@"h": @(e.hours)};
        default: return nil;
    }
}

/// 同时兼容网页格式与原生旧格式
- (JGEntry *)entryFromAny:(id)v {
    if ([v isKindOfClass:[NSNumber class]]) {
        double d = [v doubleValue];
        if (d <= 0) return nil;
        if (fabs(d - 0.5) < 0.01) return [JGEntry entry:JGKindHalf];
        if (fabs(d - 1.0) < 0.01) return [JGEntry entry:JGKindFull];
        return [JGEntry entryHours:d * (self.hoursPerDay > 0 ? self.hoursPerDay : 9.0)];
    }
    if ([v isKindOfClass:[NSDictionary class]]) {
        NSDictionary *d = (NSDictionary *)v;
        if (d[@"kind"]) {
            JGKind k = (JGKind)[d[@"kind"] integerValue];
            if (k == JGKindHours) return [JGEntry entryHours:[d[@"hours"] doubleValue]];
            if (k == JGKindNone) return nil;
            return [JGEntry entry:k];
        }
        if (d[@"r"]) return [JGEntry entry:JGKindRest];
        if (d[@"h"]) return [JGEntry entryHours:[d[@"h"] doubleValue]];
    }
    return nil;
}

- (NSDictionary *)dictionary {
    NSMutableArray *ws = [NSMutableArray array];
    for (JGWorker *w in self.workers) {
        [ws addObject:@{@"id": w.wid, @"name": w.name, @"rate": @(w.rate)}];
    }
    NSMutableDictionary *ds = [NSMutableDictionary dictionary];
    [self.days enumerateKeysAndObjectsUsingBlock:^(NSString *day, NSDictionary *rec, BOOL *stop) {
        NSMutableDictionary *r = [NSMutableDictionary dictionary];
        [rec enumerateKeysAndObjectsUsingBlock:^(NSString *wid, JGEntry *e, BOOL *s2) {
            id d = [self valueOfEntry:e];
            if (d) r[wid] = d;
        }];
        if (r.count) ds[day] = r;
    }];
    return @{@"version": @1, @"hpd": @(self.hoursPerDay), @"workers": ws, @"days": ds};
}

- (void)load {
    NSData *data = [NSData dataWithContentsOfFile:[self dataPath]];
    if (data.length == 0) data = [NSData dataWithContentsOfURL:[self backupFileURL]];
    if (data.length) {
        NSDictionary *d = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if ([d isKindOfClass:[NSDictionary class]] && [self applyDictionary:d]) return;
    }
    // 首次启动：预置名单
    NSArray *names = @[@"王辰光", @"张连旺", @"田仲双", @"二樊", @"杨柳军", @"张如松"];
    for (NSString *n in names) [self.workers addObject:[JGWorker workerWithName:n rate:0]];
}

- (BOOL)applyDictionary:(NSDictionary *)d {
    if (![d isKindOfClass:[NSDictionary class]]) return NO;
    NSArray *ws = d[@"workers"];
    if (![ws isKindOfClass:[NSArray class]] || ws.count == 0) return NO;

    NSMutableArray *arr = [NSMutableArray array];
    for (NSDictionary *wd in ws) {
        if (![wd isKindOfClass:[NSDictionary class]]) continue;
        JGWorker *w = [JGWorker new];
        w.wid = [wd[@"id"] isKindOfClass:[NSString class]] ? wd[@"id"] : [[NSUUID UUID].UUIDString substringToIndex:8];
        w.name = [wd[@"name"] isKindOfClass:[NSString class]] ? wd[@"name"] : @"";
        w.rate = [wd[@"rate"] doubleValue];
        [arr addObject:w];
    }
    if (!arr.count) return NO;

    double hpd = [d[@"hpd"] doubleValue];
    self.hoursPerDay = (hpd > 0 && hpd <= 24) ? hpd : 9.0;
    self.workers = arr;

    NSMutableDictionary *ds = [NSMutableDictionary dictionary];
    NSDictionary *days = d[@"days"];
    if ([days isKindOfClass:[NSDictionary class]]) {
        [days enumerateKeysAndObjectsUsingBlock:^(NSString *day, NSDictionary *rec, BOOL *stop) {
            if (![rec isKindOfClass:[NSDictionary class]]) return;
            NSMutableDictionary *r = [NSMutableDictionary dictionary];
            [rec enumerateKeysAndObjectsUsingBlock:^(NSString *wid, id ed, BOOL *s2) {
                JGEntry *e = [self entryFromAny:ed];
                if (e) r[wid] = e;
            }];
            if (r.count) ds[day] = r;
        }];
    }
    self.days = ds;
    return YES;
}

- (void)save {
    NSDictionary *d = [self dictionary];
    NSData *data = [NSJSONSerialization dataWithJSONObject:d options:0 error:nil];
    if (data) [data writeToFile:[self dataPath] atomically:YES];
    [self writeBackupFile];
}

- (void)writeBackupFile {
    NSData *data = [NSJSONSerialization dataWithJSONObject:[self dictionary] options:NSJSONWritingPrettyPrinted error:nil];
    if (data) [data writeToURL:[self backupFileURL] atomically:YES];
}

- (NSString *)backupJSON {
    NSData *data = [NSJSONSerialization dataWithJSONObject:[self dictionary] options:0 error:nil];
    return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"";
}

- (BOOL)restoreJSON:(NSString *)json {
    NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *d = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    if (![self applyDictionary:d]) return NO;
    [self save];
    return YES;
}

#pragma mark - 查询

- (double)unitsOf:(JGEntry *)e {
    if (!e) return 0;
    switch (e.kind) {
        case JGKindHalf: return 0.5;
        case JGKindFull: return 1.0;
        case JGKindRest: return 0;
        case JGKindHours: return e.hours / (self.hoursPerDay > 0 ? self.hoursPerDay : 9.0);
        default: return 0;
    }
}

- (JGEntry *)entryOn:(NSString *)day worker:(NSString *)wid {
    return self.days[day][wid];
}

- (void)setEntry:(JGEntry *)e on:(NSString *)day worker:(NSString *)wid {
    if (!e) {
        [self.days[day] removeObjectForKey:wid];
        if ([self.days[day] count] == 0) [self.days removeObjectForKey:day];
        return;
    }
    NSMutableDictionary *rec = self.days[day];
    if (!rec) { rec = [NSMutableDictionary dictionary]; self.days[day] = rec; }
    rec[wid] = e;
}

- (double)totalUnitsOn:(NSString *)day {
    double t = 0;
    for (NSString *wid in self.days[day]) t += [self unitsOf:self.days[day][wid]];
    return t;
}

- (NSArray<NSString *> *)sortedDays {
    return [[self.days allKeys] sortedArrayUsingSelector:@selector(compare:)];
}

@end

#pragma mark - 工具函数

NSString *JGDateKey(NSDate *d) {
    static NSDateFormatter *f;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        f = [NSDateFormatter new];
        f.dateFormat = @"yyyy-MM-dd";
    });
    return [f stringFromDate:d];
}

NSString *JGToday(void) { return JGDateKey([NSDate date]); }

NSString *JGWeekday(NSString *key) {
    NSArray *w = @[@"日", @"一", @"二", @"三", @"四", @"五", @"六"];
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"yyyy-MM-dd";
    NSDate *d = [f dateFromString:key];
    if (!d) return @"";
    NSCalendar *c = [NSCalendar currentCalendar];
    NSInteger i = [c component:NSCalendarUnitWeekday fromDate:d];
    return w[(i - 1) % 7];
}

NSString *JGShortDate(NSString *key) {
    NSArray *a = [key componentsSeparatedByString:@"-"];
    if (a.count < 3) return key;
    return [NSString stringWithFormat:@"%d月%d日", [a[1] intValue], [a[2] intValue]];
}

NSString *JGFmt(double v) {
    if (fabs(v - round(v)) < 0.001) return [NSString stringWithFormat:@"%ld", (long)round(v)];
    NSString *s = [NSString stringWithFormat:@"%.2f", v];
    while ([s hasSuffix:@"0"]) s = [s substringToIndex:s.length - 1];
    return s;
}

NSString *JGFmtH(double h) {
    if (fabs(h - round(h)) < 0.001) return [NSString stringWithFormat:@"%ld", (long)round(h)];
    return [NSString stringWithFormat:@"%.1f", h];
}
