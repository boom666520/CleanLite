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

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("整理", systemImage: "rectangle.stack.fill") }

            BasketView()
                .tabItem { Label("待删", systemImage: "trash.fill") }
                .badge(basket.count)

            FavoritesView()
                .tabItem { Label("收藏", systemImage: "heart.fill") }

            SearchView()
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
        }
        .tint(Color.accentColor)
    }
}