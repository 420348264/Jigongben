#import <UIKit/UIKit.h>

@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation SceneDelegate

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session
      options:(UISceneConnectionOptions *)connectionOptions {
    if (![scene isKindOfClass:[UIWindowScene class]]) return;
    UIWindow *w = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    Class cls = NSClassFromString(@"RootViewController");
    w.rootViewController = [[cls alloc] init];
    w.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.window = w;
    [w makeKeyAndVisible];
}

@end
