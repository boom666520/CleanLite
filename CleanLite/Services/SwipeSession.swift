import Foundation

enum SwipeAction {
    case delete   // 上滑
    case keep     // 右滑
    case favorite // 下滑
}

@MainActor
final class SwipeSession: ObservableObject {
    @Published private(set) var items: [MediaItem] = []
    @Published private(set) var index = 0
    @Published private(set) var deletedCount = 0
    @Published private(set) var keptCount = 0
    @Published private(set) var favoritedCount = 0
    @Published private(set) var favoritedIDs: [String] = []

    private var history: [(id: String, action: SwipeAction)] = []
    private let basket = DeletionBasket.shared

    var total: Int { items.count }
    var position: Int { min(index + 1, items.count) }
    var current: MediaItem? { index < items.count ? items[index] : nil }
    var upcoming: [MediaItem] { Array(items.dropFirst(index).prefix(3)) }
    var canUndo: Bool { !history.isEmpty }
    var isFinished: Bool { !items.isEmpty && index >= items.count }
    var progress: Double { items.isEmpty ? 0 : Double(index) / Double(items.count) }

    func load(_ newItems: [MediaItem]) {
        items = newItems
        index = 0
        deletedCount = 0
        keptCount = 0
        favoritedCount = 0
        favoritedIDs.removeAll()
        history.removeAll()
    }

    func decide(_ action: SwipeAction) {
        guard let item = current else { return }

        history.append((item.id, action))

        switch action {
        case .delete:
            deletedCount += 1
            basket.add(item.id)
        case .keep:
            keptCount += 1
        case .favorite:
            favoritedCount += 1
            favoritedIDs.append(item.id)
            Task { await PhotoLibrary.setFavorite(item.id, value: true) }
        }

        index += 1
    }

    func undo() {
        guard let last = history.popLast() else { return }

        switch last.action {
        case .delete:
            deletedCount = max(0, deletedCount - 1)
            basket.remove(last.id)
        case .keep:
            keptCount = max(0, keptCount - 1)
        case .favorite:
            favoritedCount = max(0, favoritedCount - 1)
            favoritedIDs.removeAll { $0 == last.id }
        }

        index = max(0, index - 1)
    }
}