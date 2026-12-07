import SwiftUI
import UIKit

struct MonthListView: View {
    @State private var buckets: [MonthBucket] = []
    @State private var isLoading = true
    @State private var deckItems: [MediaItem] = []
    @State private var deckTitle = ""
    @State private var showDeck = false
    @State private var loadingMonth: MonthBucket?

    var body: some View {
        List {
            if isLoading {
                HStack {
                    ProgressView()
                    Text("正在统计…").font(.footnote).foregroundStyle(.secondary)
                }
            } else if buckets.isEmpty {
                Text("相册里还没有照片").font(.footnote).foregroundStyle(.secondary)
            } else {
                ForEach(buckets) { bucket in
                    Button {
                        open(bucket)
                    } label: {
                        HStack {
                            Text(bucket.title)
                            Spacer()
                            Text("\(bucket.count)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            if loadingMonth?.id == bucket.id {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle("按月整理")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showDeck) {
            SwipeDeckView(title: deckTitle, items: deckItems)
        }
        .task {
            _ = await PhotoLibrary.ensureAuthorized()
            buckets = await PhotoLibrary.monthBuckets()
            isLoading = false
        }
    }

    private func open(_ bucket: MonthBucket) {
        guard loadingMonth == nil else { return }
        loadingMonth = bucket

        Task {
            let assets = await PhotoLibrary.assets(in: bucket)
            guard !assets.isEmpty else {
                loadingMonth = nil
                return
            }

            let items = await PhotoLibrary.itemsAsync(from: assets)
            deckItems = items
            deckTitle = bucket.title
            loadingMonth = nil

            // 先把最上面几张解码好，翻卡时才不会白一下
            ThumbnailLoader.warm(Array(assets.prefix(4)), target: ThumbnailLoader.cardSize())
            showDeck = true
        }
    }
}