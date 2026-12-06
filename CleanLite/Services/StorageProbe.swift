import Foundation

struct StorageInfo {
    var total: Int64
    var free: Int64
    var used: Int64 { max(0, total - free) }
}

enum StorageProbe {
    /// 读取设备容量。iOS 沙盒下 total 偶尔拿不到，此时回退为 0，界面自动只显示剩余空间。
    static func current() -> StorageInfo {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        var total: Int64 = 0
        var free: Int64 = 0

        if let values = try? url.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]) {
            if let t = values.volumeTotalCapacity {
                total = Int64(t)
            }
            if let f = values.volumeAvailableCapacityForImportantUsage {
                free = f
            }
        }

        return StorageInfo(total: total, free: free)
    }
}

enum AppCache {
    /// 清理本 App 自己的缓存（URLCache + temp 目录）。不会碰其他 App 的数据。
    @discardableResult
    static func clear() -> Int64 {
        let before = directorySize(FileManager.default.temporaryDirectory)

        URLCache.shared.removeAllCachedResponses()

        let tmp = FileManager.default.temporaryDirectory
        if let items = try? FileManager.default.contentsOfDirectory(
            at: tmp,
            includingPropertiesForKeys: nil
        ) {
            for item in items {
                try? FileManager.default.removeItem(at: item)
            }
        }

        let after = directorySize(tmp)
        return max(0, before - after)
    }

    private static func directorySize(_ url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey]
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }
}

enum Format {
    static func bytes(_ value: Int64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .file
        f.allowedUnits = [.useKB, .useMB, .useGB]
        return f.string(fromByteCount: max(0, value))
    }
}