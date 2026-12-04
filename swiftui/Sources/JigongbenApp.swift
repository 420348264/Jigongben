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
    @EnvironmentObject private var store: Store
    @State private var selection = 0

    var body: some View {
        TabView(selection: $selection) {
            EntryView()
                .tag(0)
                .tabItem { Label("记工", systemImage: "square.and.pencil") }

            SummaryView()
                .tag(1)
                .tabItem { Label("汇总", systemImage: "chart.bar.fill") }

            ListView()
                .tag(2)
                .tabItem { Label("明细", systemImage: "list.bullet.rectangle") }

            SettingsView()
                .tag(3)
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
        }
        // iOS 26 起 tab bar 是浮在内容上的玻璃条，可随滚动收起
        .tabBarMinimizeBehavior(.onScrollDown)
        // 离开记工页就上锁：哪怕 EntryView 的 onDisappear 没被调用，
        // 这里也一定能拿到切换事件
        .onChange(of: selection) { _, newValue in
            if newValue != 0 {
                store.unlockedDays.removeAll()
            }
        }
    }
}
