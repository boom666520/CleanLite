import SwiftUI

@main
struct CleanLiteApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(DeletionBasket.shared)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var basket: DeletionBasket
    @AppStorage("showFavoritesTab") private var showFavoritesTab = true
    @State private var selection = 0

    var body: some View {
        TabView(selection: $selection) {
            HomeView()
                .tabItem { Label("整理", systemImage: "rectangle.stack.fill") }
                .tag(0)

            BasketView()
                .tabItem { Label("待删", systemImage: "trash.fill") }
                .badge(basket.count)
                .tag(1)

            if showFavoritesTab {
                FavoritesView()
                    .tabItem { Label("收藏", systemImage: "heart.fill") }
                    .tag(2)
            }

            SearchView()
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
                .tag(3)
        }
        .tint(Color.accentColor)
        .onChange(of: showFavoritesTab) { shown in
            if !shown && selection == 2 {
                selection = 0
            }
        }
    }
}
