import SwiftUI

@main
struct JigongbenApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .preferredColorScheme(.light)
                .tint(Palette.accent)
        }
    }
}

struct RootTabView: View {
    var body: some View {
        TabView {
            EntryView()
                .tabItem { Label("记工", systemImage: "square.and.pencil") }

            SummaryView()
                .tabItem { Label("汇总", systemImage: "chart.bar.fill") }

            ListView()
                .tabItem { Label("明细", systemImage: "list.bullet.rectangle") }

            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
        }
        // iOS 26 起 tab bar 是浮在内容上的玻璃条，可随滚动收起
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}
