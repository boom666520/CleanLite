import SwiftUI

@main
struct CleanLiteApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("首页", systemImage: "house.fill") }
            PhotoCleanView()
                .tabItem { Label("照片", systemImage: "photo.on.rectangle.angled") }
            ContactCleanView()
                .tabItem { Label("通讯录", systemImage: "person.2.fill") }
            AboutView()
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
    }
}