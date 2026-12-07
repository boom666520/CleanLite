import Photos
import SwiftUI
import UIKit

/// 收藏：整理时下滑收藏的照片都落在这里，点开能看大图、缩放、裁剪。
struct FavoritesView: View {
    @State private var items: [MediaItem] = []
    @State private var loading = true
    @State private var viewerItem: MediaItem?
    @State private var message: String?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 3)

    var body: some View {
        NavigationStack {
            Group {
                if loading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if items.isEmpty {
                    emptyView
                } else {
                    grid
                }
            }
            .navigationTitle(items.isEmpty ? "收藏" : "收藏 \(items.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await load() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .task { await load() }
            .fullScreenCover(item: $viewerItem) { item in
                ViewerPage(item: item)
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

    private var emptyView: some View {
        VStack(spacing: 14) {
            Image(systemName: "heart.slash")
                .font(.system(size: 46))
                .foregroundStyle(.secondary)
            Text("还没有收藏")
                .font(.headline)
            Text("整理时下滑卡片就收藏了，会同步到系统相册的「个人收藏」")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(items) { item in
                    Button {
                        viewerItem = item
                    } label: {
                        ThumbCell(id: item.id)
                            .overlay(alignment: .bottomTrailing) {
                                if item.kind == .video {
                                    Image(systemName: "video.fill")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.white)
                                        .padding(4)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            unfavorite(item)
                        } label: {
                            Label("取消收藏", systemImage: "heart.slash")
                        }
                    }
                }
            }
            .padding(3)
        }
    }

    private func load() async {
        let granted = await PhotoLibrary.ensureAuthorized()
        guard granted else {
            loading = false
            message = "没有相册权限，去设置里允许「净空间」访问照片"
            return
        }
        let assets = PhotoLibrary.favoriteAssets()
        items = PhotoLibrary.items(from: assets)
        loading = false
    }

    private func unfavorite(_ item: MediaItem) {
        Task {
            await PhotoLibrary.setFavorite(item.id, value: false)
            items.removeAll { $0.id == item.id }
        }
    }
}
