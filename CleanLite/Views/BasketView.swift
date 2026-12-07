import SwiftUI
import UIKit

struct BasketView: View {
    var body: some View {
        NavigationStack {
            BasketContent()
        }
    }
}

struct BasketContent: View {
    @EnvironmentObject private var basket: DeletionBasket

    @State private var items: [MediaItem] = []
    @State private var isDeleting = false
    @State private var showConfirm = false
    @State private var message: String?
    @State private var viewerItem: MediaItem?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 3)

    var body: some View {
        Group {
            if basket.count == 0 {
                emptyView
            } else {
                gridView
            }
        }
        .navigationTitle("待删篮")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if basket.count > 0 {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("清空") { basket.clear() }
                        .disabled(isDeleting)
                }
            }
        }
        .task(id: basket.count) {
            items = PhotoLibrary.items(for: basket.ids)
        }
        .fullScreenCover(item: $viewerItem) { item in
            ViewerPage(item: item)
        }
        .confirmationDialog(
            "删除这 \(basket.count) 项？",
            isPresented: $showConfirm,
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) { deleteAll() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会进入系统「最近删除」，30 天内可以恢复。")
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
            Image(systemName: "trash.slash")
                .font(.system(size: 46))
                .foregroundStyle(.secondary)
            Text("还没有标记要删的")
                .font(.headline)
            Text("去「整理」里上滑标记，回来这里统一删除")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var gridView: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 3) {
                    ForEach(items) { item in
                        ZStack(alignment: .topTrailing) {
                            Button {
                                viewerItem = item
                            } label: {
                                ThumbCell(id: item.id)
                            }
                            .buttonStyle(.plain)

                            Button {
                                basket.remove(item.id)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundStyle(.white, .black.opacity(0.5))
                            }
                            .padding(4)
                        }
                    }
                }
                .padding(3)
                .padding(.bottom, 80)
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack {
                Text("共 \(basket.count) 项")
                    .font(.subheadline)
                Spacer()
                Button {
                    showConfirm = true
                } label: {
                    if isDeleting {
                        ProgressView()
                    } else {
                        Text("删除这些")
                            .font(.headline)
                    }
                }
                .disabled(isDeleting || basket.count == 0)
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(.regularMaterial)
        }
    }

    private func deleteAll() {
        guard !basket.ids.isEmpty else { return }
        isDeleting = true

        Task {
            do {
                try await PhotoLibrary.delete(ids: basket.ids)
                basket.clear()
                items = []
                message = "已删除，可在系统「最近删除」里恢复"
            } catch {
                message = error.localizedDescription
            }
            isDeleting = false
        }
    }
}

struct ThumbCell: View {
    let id: String
    @State private var image: UIImage?

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color(UIColor.secondarySystemBackground)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .task(id: id) {
                guard let asset = ThumbnailLoader.asset(id: id) else { return }
                image = await ThumbnailLoader.load(asset, target: CGSize(width: 260, height: 260))
            }
    }
}