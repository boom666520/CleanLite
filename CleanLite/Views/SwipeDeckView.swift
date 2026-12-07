import SwiftUI
import UIKit

struct SwipeDeckView: View {
    let title: String
    let items: [MediaItem]

    @StateObject private var session = SwipeSession()
    @State private var drag: CGSize = .zero
    @State private var showAlbumPrompt = false
    @State private var albumName = "精选"
    @State private var albumStatus: String?
    @State private var viewerItem: MediaItem?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            if items.isEmpty {
                emptyView
            } else if session.isFinished {
                summaryView
            } else if session.current == nil {
                ProgressView()
                    .tint(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onAppear { session.load(items) }
            } else {
                deckView
                chrome
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(item: $viewerItem) { item in
            ViewerPage(item: item)
        }
        .onAppear { warmUpcoming() }
        .onChange(of: session.index) { _ in warmUpcoming() }
        .alert("加入相册", isPresented: $showAlbumPrompt) {
            TextField("相册名称", text: $albumName)
            Button("确定") { addFavoritesToAlbum() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会把这次收藏的 \(session.favoritedCount) 张加入指定相册，没有就自动新建。")
        }
    }

    private func warmUpcoming() {
        let assets = session.upcoming.compactMap { ThumbnailLoader.asset(id: $0.id) }
        ThumbnailLoader.warm(assets, target: ThumbnailLoader.cardSize())
    }

    // MARK: - 空状态

    private var emptyView: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("这里没有可整理的项目")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 顶部 / 底部固定层

    private var chrome: some View {
        VStack(spacing: 0) {
            topBar
            Spacer(minLength: 0)
            bottomBar
        }
    }

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }

                VStack(spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Text("\(session.position) / \(session.total)")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                Button {
                    session.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .disabled(!session.canUndo)
                .opacity(session.canUndo ? 1 : 0.3)
            }

            // 细进度条，学相册里那种不抢眼的样式
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.15))
                    Capsule()
                        .fill(Color.primary.opacity(0.75))
                        .frame(width: max(2, geo.size.width * session.progress))
                }
            }
            .frame(height: 3)
            .padding(.horizontal, 4)
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 12)
        .background(
            LinearGradient(colors: [Color(.systemBackground).opacity(0.96), Color(.systemBackground).opacity(0)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
        )
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 0) {
                barButton(title: "待删", symbol: "trash.fill", tint: .red) {
                    commit(.delete)
                }
                barDivider
                barButton(title: "保留", symbol: "eye.fill", tint: .green) {
                    commit(.keep)
                }
                barDivider
                barButton(title: "收藏", symbol: "heart.fill", tint: .yellow) {
                    commit(.favorite)
                }
            }
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1))

            Text("上滑待删 · 右滑保留 · 下滑收藏")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    private var barDivider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.12))
            .frame(width: 1, height: 28)
    }

    private func barButton(title: String, symbol: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 卡片堆

    private var deckView: some View {
        ZStack {
            ForEach(Array(session.upcoming.enumerated()), id: \.element.id) { offset, item in
                MediaCardView(item: item)
                    .scaleEffect(offset == 0 ? 1 : 1 - CGFloat(offset) * 0.04)
                    .offset(
                        x: offset == 0 ? drag.width : 0,
                        y: offset == 0 ? drag.height : CGFloat(offset) * 10
                    )
                    .rotationEffect(.degrees(offset == 0 ? Double(drag.width / 24) : 0))
                    .opacity(offset >= 2 ? 0.6 : 1)
                    .zIndex(Double(10 - offset))
                    .allowsHitTesting(offset == 0)
            }

            actionHint
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 10)
        .padding(.top, 92)
        .padding(.bottom, 132)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    drag = value.translation
                }
                .onEnded { value in
                    settle(value.translation)
                }
        )
        .onTapGesture {
            if let current = session.current {
                viewerItem = current
            }
        }
    }

    private var actionHint: some View {
        Group {
            if drag.height < -60 {
                hintLabel("待删", color: .red)
            } else if drag.height > 60 {
                hintLabel("收藏", color: .yellow)
            } else if drag.width > 60 {
                hintLabel("保留", color: .green)
            }
        }
    }

    private func hintLabel(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.title2.weight(.heavy))
            .foregroundStyle(color)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
    }

    // MARK: - 结算

    private func addFavoritesToAlbum() {
        let ids = session.favoritedIDs
        guard !ids.isEmpty else { return }
        let name = albumName.trimmingCharacters(in: .whitespacesAndNewlines)
        let albumTitle = name.isEmpty ? "精选" : name

        Task {
            do {
                try await PhotoLibrary.addToAlbum(ids: ids, title: albumTitle)
                albumStatus = "已加入相册「\(albumTitle)」"
            } catch {
                albumStatus = "加入失败：\(error.localizedDescription)"
            }
        }
    }

    private var summaryView: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(.green)

            Text("这一轮处理完了")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)

            HStack(spacing: 26) {
                stat(value: session.deletedCount, label: "待删", color: .red)
                stat(value: session.keptCount, label: "保留", color: .green)
                stat(value: session.favoritedCount, label: "收藏", color: .yellow)
            }

            VStack(spacing: 10) {
                NavigationLink {
                    BasketContent()
                } label: {
                    Text("去待删篮确认删除")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(session.deletedCount > 0 ? Color.accentColor : Color.primary.opacity(0.12))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(session.deletedCount == 0)

                Button {
                    showAlbumPrompt = true
                } label: {
                    Text("把收藏的 \(session.favoritedCount) 张加入相册")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.primary.opacity(0.07))
                        .foregroundStyle(session.favoritedCount > 0 ? Color.accentColor : Color.secondary)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(session.favoritedCount == 0)

                if let albumStatus {
                    Text(albumStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Button {
                    dismiss()
                } label: {
                    Text("返回")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 32)
        }
        .padding(.vertical, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func stat(value: Int, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 手势结算

    private func settle(_ translation: CGSize) {
        if translation.height < -120 {
            commit(.delete)
        } else if translation.height > 120 {
            commit(.favorite)
        } else if translation.width > 120 {
            commit(.keep)
        } else {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) {
                drag = .zero
            }
        }
    }

    private func commit(_ action: SwipeAction) {
        let target: CGSize
        switch action {
        case .delete: target = CGSize(width: 0, height: -900)
        case .keep: target = CGSize(width: 700, height: 0)
        case .favorite: target = CGSize(width: 0, height: 900)
        }

        withAnimation(.easeOut(duration: 0.2)) {
            drag = target
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            session.decide(action)
            drag = .zero
        }
    }
}

// MARK: - 单张卡片

struct MediaCardView: View {
    let item: MediaItem

    @State private var image: UIImage?

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color.primary.opacity(0.06)
                        ProgressView()
                            .tint(.white)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                if item.kind == .video {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 54))
                        .foregroundStyle(.white.opacity(0.85))
                        .shadow(radius: 6)
                }
            }
            .overlay(alignment: .topLeading) { kindBadge }
            .overlay(alignment: .bottomLeading) { bottomInfo }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .task(id: item.id) {
                guard let asset = ThumbnailLoader.asset(id: item.id) else { return }
                let loaded = await ThumbnailLoader.load(asset, target: ThumbnailLoader.cardSize())
                if let loaded { image = loaded }
            }
    }

    private var kindBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: item.kind.symbol)
                .font(.system(size: 10, weight: .bold))
            Text(item.kind.label)
                .font(.system(size: 10, weight: .semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.black.opacity(0.45))
        .foregroundStyle(.white)
        .clipShape(Capsule())
        .padding(12)
    }

    private var bottomInfo: some View {
        HStack(spacing: 6) {
            if item.isFavorite {
                Image(systemName: "star.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.yellow)
            }
            Text(dateText)
                .font(.system(size: 11, weight: .medium))
            if item.kind == .video && !item.durationText.isEmpty {
                Text(item.durationText)
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 5)
                    .background(.white.opacity(0.25))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(.black.opacity(0.42))
        .foregroundStyle(.white)
        .clipShape(Capsule())
        .padding(12)
    }

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: item.creationDate)
    }
}
