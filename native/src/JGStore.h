#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, JGKind) {
    JGKindNone = 0,
    JGKindHalf,
    JGKindFull,
    JGKindRest,
    JGKindHours
};

@interface JGWorker : NSObject
@property (nonatomic, copy) NSString *wid;
@property (nonatomic, copy) NSString *name;
@property (nonatomic) double rate;
+ (instancetype)workerWithName:(NSString *)name rate:(double)rate;
@end

@interface JGEntry : NSObject
@property (nonatomic) JGKind kind;
@property (nonatomic) double hours;
+ (instancetype)entry:(JGKind)kind;
+ (instancetype)entryHours:(double)h;
@end

@interface JGStore : NSObject

@property (nonatomic, strong) NSMutableArray<JGWorker *> *workers;
/// key: "2026-12-03"  value: { workerId: JGEntry }
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSMutableDictionary<NSString *, JGEntry *> *> *days;
@property (nonatomic) double hoursPerDay;

+ (instancetype)shared;
- (void)save;

- (double)unitsOf:(nullable JGEntry *)e;
- (JGEntry *)entryOn:(NSString *)day worker:(NSString *)wid;
- (void)setEntry:(nullable JGEntry *)e on:(NSString *)day worker:(NSString *)wid;
- (double)totalUnitsOn:(NSString *)day;
- (NSArray<NSString *> *)sortedDays;

/// 备份：整份 JSON 字符串
- (NSString *)backupJSON;
- (BOOL)restoreJSON:(NSString *)json;
- (NSURL *)backupFileURL;
- (void)writeBackupFile;

@end

/// 工具
NSString *JGToday(void);
NSString *JGDateKey(NSDate *d);
NSString *JGWeekday(NSString *key);
NSString *JGShortDate(NSString *key);
NSString *JGFmt(double v);
NSString *JGFmtH(double h);

NS_ASSUME_NONNULL_END
