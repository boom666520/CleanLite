import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var basket: DeletionBasket
    @AppStorage("showFavoritesTab") private var showFavoritesTab = true

    @State private var deckItems: [MediaItem] = []
    @State private var deckTitle = ""
    @State private var showDeck = false
    @State private var isLoading = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    header

                    NavigationLink {
                        MonthListView()
                    } label: {
                        EntryCard(
                            title: "按月整理",
                            subtitle: "从某个月开始，一张张划过去",
                            symbol: "calendar",
                            tint: .blue
                        )
                    }

                    Button {
                        startRandom()
                    } label: {
                        EntryCard(
                            title: "随机 50 张",
                            subtitle: "从全库随机抽，适合日常清理",
                            symbol: "shuffle",
                            tint: .orange
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        BasketView()
                    } label: {
                        EntryCard(
                            title: "待删篮",
                            subtitle: basket.count == 0 ? "还没有标记要删的" : "\(basket.count) 项等你确认",
                            symbol: "trash",
                            tint: .red
                        )
                    }

                    if !showFavoritesTab {
                        NavigationLink {
                            FavoritesView(embedded: true)
                        } label: {
                            EntryCard(
                                title: "收藏",
                                subtitle: "下滑收藏的都在这里，点开能看大图",
                                symbol: "heart.fill",
                                tint: .pink
                            )
                        }
                    }

                    NavigationLink {
                        AboutView()
                    } label: {
                        EntryCard(
                            title: "说明",
                            subtitle: "能做什么、数据去哪了",
                            symbol: "info.circle",
                            tint: .gray
                        )
                    }

                    Text("上滑标记待删 · 右滑保留 · 下滑收藏\n标记只是记账，真正删除要去待删篮统一确认")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(Color(UIColor.systemGroupedBackground))
            .navigationTitle("净空间")
            .navigationBarTitleDisplayMode(.large)
            .overlay {
                if isLoading {
                    ZStack {
                        Color.black.opacity(0.15).ignoresSafeArea()
                        ProgressView("正在读取相册…")
                            .padding(20)
                            .background(.regularMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
            .navigationDestination(isPresented: $showDeck) {
                SwipeDeckView(title: deckTitle, items: deckItems)
            }
            .alert("提示", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("好") { message = nil }
            } message: {
                Text(message ?? "")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("照片太多，一张张删太费劲")
                .font(.title3.weight(.semibold))
            Text("像刷卡片一样，三秒处理一张。所有处理都在本机完成，不上传任何照片。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }

    private func startRandom() {
        guard !isLoading else { return }
        isLoading = true

        Task {
            let granted = await PhotoLibrary.ensureAuthorized()
            guard granted else {
                isLoading = false
                message = "没有相册权限，请到 设置 → 隐私与安全性 → 照片 里开启"
                return
            }

            let assets = await PhotoLibrary.randomAssets(limit: 50)
            isLoading = false

            guard !assets.isEmpty else {
                message = "相册里没有可处理的照片"
                return
            }

            deckItems = PhotoLibrary.items(from: assets)
            deckTitle = "随机整理"
            showDeck = true
        }
    }
}

struct EntryCard: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(tint.gradient)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}