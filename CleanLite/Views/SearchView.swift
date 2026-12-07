import SwiftUI
import Photos
import UIKit

enum SearchMode: String, CaseIterable, Identifiable {
    case content = "内容"
    case screenshot = "截图"
    case video = "视频"
    case live = "实况"
    case gif = "GIF"
    case favorite = "收藏"

    var id: String { rawValue }
}

struct SearchView: View {
    @StateObject private var tagger = VisionTagger()

    @State private var keyword = ""
    @State private var mode: SearchMode = .content
    @State private var results: [MediaItem] = []
    @State private var isWorking = false
    @State private var hasSearched = false
    @State private var message: String?

    @State private var deckItems: [MediaItem] = []
    @State private var showDeck = false
    @State private var viewerItem: MediaItem?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 3)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                modeBar
                Divider()

                if isWorking {
                    loadingView
                } else if tagger.isIndexing {
                    indexingView
                } else {
                    resultArea
                }
            }
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $showDeck) {
                SwipeDeckView(title: "搜索结果", items: deckItems)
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
    }

    // MARK: - 顶部

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("输入关键词，如 猫、海、食物", text: $keyword)
                .submitLabel(.search)
                .onSubmit { runSearch() }
            if !keyword.isEmpty {
                Button {
                    keyword = ""
                    results = []
                    hasSearched = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
            }
            Button("搜索") { runSearch() }
                .font(.subheadline.weight(.semibold))
        }
        .padding(10)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var modeBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SearchMode.allCases) { item in
                    Button {
                        mode = item
                        if item != .content { runSearch() }
                    } label: {
                        Text(item.rawValue)
                            .font(.footnote.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(mode == item ? Color.accentColor : Color(UIColor.secondarySystemGroupedBackground))
                            .foregroundStyle(mode == item ? .white : .primary)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
    }

    // MARK: - 状态区

    private var loadingView: some View {
        VStack(spacing: 10) {
            ProgressView()
            Text("正在筛选…").font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var indexingView: some View {
        VStack(spacing: 12) {
            ProgressView(value: tagger.progress)
                .padding(.horizontal, 40)
            Text("正在给照片打标签 \(tagger.processed)/\(tagger.total)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text("只用系统自带的本地模型，不联网")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var resultArea: some View {
        Group {
            if !results.isEmpty {
                VStack(spacing: 0) {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 3) {
                            ForEach(results) { item in
                                Button {
                                    viewerItem = item
                                } label: {
                                    ThumbCell(id: item.id)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .padding(.bottom, 76)
                    }
                    .safeAreaInset(edge: .bottom) {
                        HStack {
                            Text("\(results.count) 张")
                                .font(.subheadline)
                            Spacer()
                            Button {
                                deckItems = results
                                showDeck = true
                            } label: {
                                Text("滑动整理")
                                    .font(.headline)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 12)
                        .background(.regularMaterial)
                    }
                }
            } else if hasSearched {
                VStack(spacing: 10) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                    Text("没有找到相关照片")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if mode == .content && tagger.indexedCount == 0 {
                        Button("建立本地索引（最近 600 张）") { buildIndex() }
                            .font(.footnote.weight(.semibold))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "text.magnifyingglass")
                        .font(.system(size: 42))
                        .foregroundStyle(.secondary)
                    Text(mode == .content
                         ? "按画面内容搜索，需要先建一次本地索引"
                         : "点上面的分类，直接按类型筛")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)

                    if mode == .content {
                        Button {
                            buildIndex()
                        } label: {
                            Text(tagger.indexedCount == 0 ? "建立本地索引" : "重建索引（已验证 \(tagger.indexedCount) 张）")
                                .font(.footnote.weight(.semibold))
                        }
                        .padding(.top, 4)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    // MARK: - 行为

    private func runSearch() {
        guard !isWorking else { return }
        isWorking = true
        hasSearched = true

        Task {
            _ = await PhotoLibrary.ensureAuthorized()

            if mode == .content {
                let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    isWorking = false
                    results = []
                    return
                }
                if tagger.indexedCount == 0 {
                    isWorking = false
                    results = []
                    message = "先建立一次本地索引，才能按内容搜索"
                    return
                }
                let ids = tagger.match(keyword: trimmed)
                results = PhotoLibrary.items(for: ids)
                isWorking = false
                return
            }

            let assets = await PhotoLibrary.allAssets()
            let filtered: [PHAsset]

            switch mode {
            case .screenshot:
                filtered = assets.filter { $0.mediaSubtypes.contains(.photoScreenshot) }
            case .video:
                filtered = assets.filter { $0.mediaType == .video }
            case .live:
                filtered = assets.filter { $0.mediaSubtypes.contains(.photoLive) }
            case .gif:
                filtered = assets.filter { asset in
                    PHAssetResource.assetResources(for: asset)
                        .contains { $0.uniformTypeIdentifier == "com.compuserve.gif" }
                }
            case .favorite:
                filtered = assets.filter { $0.isFavorite }
            case .content:
                filtered = []
            }

            results = PhotoLibrary.items(from: Array(filtered.prefix(600)))
            isWorking = false
        }
    }

    private func buildIndex() {
        guard !tagger.isIndexing else { return }

        Task {
            _ = await PhotoLibrary.ensureAuthorized()
            let assets = await PhotoLibrary.allAssets()
            await tagger.buildIndex(assets: assets, limit: 600)
            message = "索引完成，共 \(tagger.indexedCount) 张可搜索"
        }
    }
}