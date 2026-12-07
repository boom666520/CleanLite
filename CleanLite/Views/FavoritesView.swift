import Photos
import SwiftUI
import UIKit

/// 收藏：整理时下滑收藏的照片都落在这里，点开能看大图、缩放、裁剪。
/// embedded = true 时不套 NavigationStack，方便从「整理」首页推入。
struct FavoritesView: View {
    var embedded = false

    @State private var items: [MediaItem] = []
    @State private var loading = true
    @State private var loadedOnce = false
    @State private var viewerItem: MediaItem?
    @State private var message: String?
    @State private var lastLoad = Date.distantPast

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 3)

    var body: some View {
        if embedded {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        } else {
            NavigationStack {
                content
                    .navigationTitle(title)
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    private var title: String {
        items.isEmpty ? "收藏" : "收藏 \(items.count)"
    }

    private var content: some View {
        Group {
            if loading && !loadedOnce {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if items.isEmpty {
                emptyView
            } else {
                grid
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await load(force: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .task { await load() }
        .onAppear {
            // 隔一会儿再回来看，悄悄刷新一次；内容没变不会跳
            if Date().timeIntervalSince(lastLoad) > 5 {
                Task { await load(force: true) }
            }
        }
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

    private func load(force: Bool = false) async {
        if loadedOnce && !force {
            return
        }

        if items.isEmpty {
            loading = true
        }

        let granted = await PhotoLibrary.ensureAuthorized()
        guard granted else {
            loading = false
            loadedOnce = true
            message = "没有相册权限，去设置里允许「净空间」访问照片"
            return
        }

        // 取数在后台队列里做，主线程只负责换列表
        let fresh = await PhotoLibrary.favoriteItems()

        loading = false
        loadedOnce = true
        lastLoad = Date()

        // 内容没变就不动数组，避免无谓的重新布局
        let same = fresh.count == items.count
            && zip(fresh, items).allSatisfy { $0.id == $1.id }
        if !same {
            items = fresh
        }
    }

    private func unfavorite(_ item: MediaItem) {
        Task {
            await PhotoLibrary.setFavorite(item.id, value: false)
            items.removeAll { $0.id == item.id }
        }
    }
}
