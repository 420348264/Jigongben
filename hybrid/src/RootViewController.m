#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface RootViewController : UIViewController <WKScriptMessageHandler, UIDocumentPickerDelegate>
@property (nonatomic, strong) WKWebView *webView;
@end

@implementation RootViewController

#pragma mark - 路径

- (NSString *)backupPath {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    return [docs stringByAppendingPathComponent:@"记工本备份.json"];
}

#pragma mark - 生命周期

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.97 green:0.98 blue:0.99 alpha:1.0];

    WKWebViewConfiguration *cfg = [[WKWebViewConfiguration alloc] init];
    cfg.allowsInlineMediaPlayback = YES;
    cfg.dataDetectorTypes = WKDataDetectorTypeNone;
    [cfg.userContentController addScriptMessageHandler:self name:@"gongji"];

    // 启动时把 App 内的备份注入页面：即使浏览器缓存被清，也能自动恢复
    NSData *bak = [NSData dataWithContentsOfFile:[self backupPath]];
    if (bak.length > 0) {
        NSString *json = [[NSString alloc] initWithData:bak encoding:NSUTF8StringEncoding];
        if (json.length > 2) {
            NSString *src = [NSString stringWithFormat:@"window.__NATIVE_BACKUP__=%@;window.__NATIVE_FLAG__=1;", json];
            WKUserScript *us = [[WKUserScript alloc] initWithSource:src
                                                     injectionTime:WKUserScriptInjectionTimeAtDocumentStart
                                                  forMainFrameOnly:YES];
            [cfg.userContentController addUserScript:us];
        }
    }
    NSString *flag = @"window.__NATIVE_FLAG__=1;";
    WKUserScript *uf = [[WKUserScript alloc] initWithSource:flag
                                              injectionTime:WKUserScriptInjectionTimeAtDocumentStart
                                           forMainFrameOnly:YES];
    [cfg.userContentController addUserScript:uf];

    WKWebView *wv = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:cfg];
    wv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    wv.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    wv.scrollView.bounces = NO;
    wv.scrollView.showsVerticalScrollIndicator = NO;
    wv.opaque = NO;
    wv.backgroundColor = [UIColor colorWithRed:0.97 green:0.98 blue:0.99 alpha:1.0];
    [self.view addSubview:wv];
    self.webView = wv;

    NSURL *url = [[NSBundle mainBundle] URLForResource:@"index" withExtension:@"html" subdirectory:@"www"];
    if (url) {
        [wv loadFileURL:url allowingReadAccessToURL:[url URLByDeletingLastPathComponent]];
    } else {
        NSURL *u2 = [[NSBundle mainBundle] URLForResource:@"index" withExtension:@"html"];
        if (u2) [wv loadFileURL:u2 allowingReadAccessToURL:[u2 URLByDeletingLastPathComponent]];
    }
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleDarkContent;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    UIEdgeInsets in = self.view.safeAreaInsets;
    NSString *js = [NSString stringWithFormat:
        @"document.documentElement.style.setProperty('--sat','%.0fpx');"
        @"document.documentElement.style.setProperty('--sab','%.0fpx');"
        @"window.__sab=%.0f;", in.top, in.bottom, in.bottom];
    [self.webView evaluateJavaScript:js completionHandler:nil];
}

#pragma mark - JS Bridge

- (void)userContentController:(WKUserContentController *)ucc didReceiveScriptMessage:(WKScriptMessage *)message {
    if (![message.body isKindOfClass:[NSDictionary class]]) return;
    NSDictionary *body = (NSDictionary *)message.body;
    NSString *action = body[@"action"];
    if (![action isKindOfClass:[NSString class]]) return;

    if ([action isEqualToString:@"backup"]) {
        NSString *data = body[@"data"];
        if (![data isKindOfClass:[NSString class]] || data.length < 2) return;
        BOOL ok = [[data dataUsingEncoding:NSUTF8StringEncoding] writeToFile:[self backupPath] atomically:YES];
        [self evalBool:@"__nativeAfterBackup" ok:ok];
    } else if ([action isEqualToString:@"export"]) {
        [self shareBackup];
    } else if ([action isEqualToString:@"import"]) {
        [self pickBackup];
    } else if ([action isEqualToString:@"importClipboard"]) {
        NSString *txt = [UIPasteboard generalPasteboard].string;
        if (!txt.length) { [self evalBool:@"__nativeImportResult" ok:NO]; return; }
        NSData *packed = [NSJSONSerialization dataWithJSONObject:@[txt] options:0 error:nil];
        NSString *arr = [[NSString alloc] initWithData:packed encoding:NSUTF8StringEncoding];
        NSString *js = [NSString stringWithFormat:@"window.__nativeImport && window.__nativeImport(%@[0]);",
                        [arr substringToIndex:arr.length - 1]];
        [self.webView evaluateJavaScript:js completionHandler:nil];
    } else if ([action isEqualToString:@"copy"]) {
        NSString *text = body[@"text"];
        if ([text isKindOfClass:[NSString class]]) {
            [UIPasteboard generalPasteboard].string = text;
            [self tapFeedback];
        }
    } else if ([action isEqualToString:@"haptic"]) {
        [self tapFeedback];
    } else if ([action isEqualToString:@"clearBackup"]) {
        [[NSFileManager defaultManager] removeItemAtPath:[self backupPath] error:nil];
    } else if ([action isEqualToString:@"shareText"]) {
        NSString *text = body[@"text"];
        if ([text isKindOfClass:[NSString class]]) {
            UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[text] applicationActivities:nil];
            [self presentActivity:av];
        }
    }
}

- (void)evalBool:(NSString *)fn ok:(BOOL)ok {
    NSString *js = [NSString stringWithFormat:@"window.%@ && window.%@(%@);", fn, fn, ok ? @"true" : @"false"];
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.webView evaluateJavaScript:js completionHandler:nil];
    });
}

- (void)tapFeedback {
    UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [g impactOccurred];
}

#pragma mark - 备份文件

- (void)shareBackup {
    if (![[NSFileManager defaultManager] fileExistsAtPath:[self backupPath]]) {
        [self evalBool:@"__nativeExportResult" ok:NO];
        return;
    }
    NSURL *url = [NSURL fileURLWithPath:[self backupPath]];
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    av.completionWithItemsHandler = ^(UIActivityType t, BOOL done, NSArray *items, NSError *err) {
        [self evalBool:@"__nativeExportResult" ok:(done && !err)];
    };
    [self presentActivity:av];
}

- (void)presentActivity:(UIActivityViewController *)av {
    av.popoverPresentationController.sourceView = self.view;
    av.popoverPresentationController.sourceRect = CGRectMake(self.view.bounds.size.width / 2,
                                                             self.view.bounds.size.height - 60, 1, 1);
    [self presentViewController:av animated:YES completion:nil];
}

- (void)pickBackup {
    UIDocumentPickerViewController *p =
        [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON, UTTypePlainText] asCopy:YES];
    p.delegate = self;
    p.allowsMultipleSelection = NO;
    [self presentViewController:p animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (!urls.count) return;
    NSURL *u = urls.firstObject;
    BOOL scoped = [u startAccessingSecurityScopedResource];
    NSData *d = [NSData dataWithContentsOfURL:u];
    if (scoped) [u stopAccessingSecurityScopedResource];
    NSString *text = d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : nil;
    if (!text) { [self evalBool:@"__nativeImportResult" ok:NO]; return; }

    NSData *packed = [NSJSONSerialization dataWithJSONObject:@[text] options:0 error:nil];
    NSString *arr = [[NSString alloc] initWithData:packed encoding:NSUTF8StringEncoding];
    NSString *js = [NSString stringWithFormat:@"window.__nativeImport && window.__nativeImport(%@[0]);",
                    [arr substringToIndex:arr.length - 1]];
    [self.webView evaluateJavaScript:js completionHandler:nil];
}

@end
