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
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if items.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 44))
                        .foregroundStyle(.secondary)
                    Text("这里没有可整理的项目")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if session.isFinished {
                summaryView
            } else if session.current == nil {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onAppear { session.load(items) }
            } else {
                deckView
            }
        }
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    session.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .disabled(!session.canUndo)
            }
        }
        .alert("加入相册", isPresented: $showAlbumPrompt) {
            TextField("相册名称", text: $albumName)
            Button("确定") { addFavoritesToAlbum() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会把这次收藏的 \(session.favoritedCount) 张加入指定相册，没有就自动新建。")
        }
    }

    private func addFavoritesToAlbum() {
        let ids = session.favoritedIDs
        guard !ids.isEmpty else { return }
        let name = albumName.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = name.isEmpty ? "精选" : name

        Task {
            do {
                try await PhotoLibrary.addToAlbum(ids: ids, title: title)
                albumStatus = "已加入相册「\(title)」"
            } catch {
                albumStatus = "加入失败：\(error.localizedDescription)"
            }
        }
    }

    // MARK: - 卡片堆

    private var deckView: some View {
        VStack(spacing: 12) {
            HStack {
                Text("\(session.position) / \(session.total)")
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                Spacer()
                Text("上滑待删 · 右滑保留 · 下滑收藏")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)

            ProgressView(value: session.progress)
                .padding(.horizontal, 20)

            ZStack {
                ForEach(Array(session.upcoming.enumerated()), id: \.element.id) { offset, item in
                    MediaCardView(item: item)
                        .scaleEffect(offset == 0 ? 1 : 1 - CGFloat(offset) * 0.05)
                        .offset(
                            x: offset == 0 ? drag.width : 0,
                            y: offset == 0 ? drag.height : CGFloat(offset) * 14
                        )
                        .rotationEffect(.degrees(offset == 0 ? Double(drag.width / 22) : 0))
                        .opacity(offset >= 2 ? 0.55 : 1)
                        .zIndex(Double(10 - offset))
                        .allowsHitTesting(offset == 0)
                }

                actionHint
                    .allowsHitTesting(false)
            }
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20)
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

            HStack(spacing: 28) {
                roundButton(title: "待删", symbol: "arrow.up", tint: .red) {
                    commit(.delete)
                }
                roundButton(title: "保留", symbol: "arrow.right", tint: .green) {
                    commit(.keep)
                }
                roundButton(title: "收藏", symbol: "arrow.down", tint: .yellow) {
                    commit(.favorite)
                }
            }
            .padding(.top, 4)
        }
        .padding(.bottom, 12)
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

    private func roundButton(title: String, symbol: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 54, height: 54)
                    .background(tint.opacity(0.14))
                    .clipShape(Circle())
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - 结算

    private var summaryView: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(.green)

            Text("这一轮处理完了")
                .font(.title3.weight(.semibold))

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
                        .background(session.deletedCount > 0 ? Color.accentColor : Color.gray.opacity(0.3))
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
                        .background(Color(UIColor.secondarySystemGroupedBackground))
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

struct MediaCardView: View {
    let item: MediaItem

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(UIColor.secondarySystemBackground))

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(alignment: .topLeading) { kindBadge }
        .overlay(alignment: .bottomLeading) { bottomInfo }
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 12, y: 8)
        .task(id: item.id) {
            guard let asset = ThumbnailLoader.asset(id: item.id) else { return }
            image = await ThumbnailLoader.load(asset, target: ThumbnailLoader.cardSize())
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
        .padding(10)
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
        .padding(10)
    }

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: item.creationDate)
    }
}