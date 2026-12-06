import Foundation

/// 待删篮：滑动时只做标记，真正删除要到这里统一确认。
@MainActor
final class DeletionBasket: ObservableObject {
    static let shared = DeletionBasket()

    @Published private(set) var ids: [String] = []

    private let storageKey = "cleanlite.pending.delete"

    private init() {
        ids = UserDefaults.standard.stringArray(forKey: storageKey) ?? []
    }

    var count: Int { ids.count }

    func add(_ id: String) {
        guard !ids.contains(id) else { return }
        ids.append(id)
        save()
    }

    func remove(_ id: String) {
        ids.removeAll { $0 == id }
        save()
    }

    func clear() {
        ids.removeAll()
        save()
    }

    private func save() {
        UserDefaults.standard.set(ids, forKey: storageKey)
    }
}