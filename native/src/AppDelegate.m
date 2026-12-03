#import <UIKit/UIKit.h>

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    // 若 Info.plist 声明了 UIApplicationSceneManifest，窗口由 SceneDelegate 创建。
    // 此处必须直接返回，否则会多建一个没有 scene 的 window，导致启动黑屏。
    if ([[NSBundle mainBundle] objectForInfoDictionaryKey:@"UIApplicationSceneManifest"]) {
        return YES;
    }
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    Class cls = NSClassFromString(@"JGTabBarController");
    UIViewController *vc = cls ? [[cls alloc] init] : nil;
    self.window.rootViewController = vc;
    self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
