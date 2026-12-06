import Foundation
import Photos

/// 相册里的一个资源条目（照片或视频）。
struct AssetInfo: Identifiable, Hashable {
    let id: String            // PHAsset.localIdentifier
    let pixelWidth: Int
    let pixelHeight: Int
    let byteSize: Int64
    let creationDate: Date
    let isScreenshot: Bool
    let isVideo: Bool
    let duration: TimeInterval
    var fingerprint: UInt64 = 0   // 感知哈希，仅用于查重
}

/// 一次扫描的完整结果。
struct ScanSnapshot {
    var largeFiles: [AssetInfo]
    var screenshots: [AssetInfo]
    var duplicateGroups: [[AssetInfo]]
    var photoCount: Int
    var photoBytes: Int64
}

enum PhotoFilter: String, CaseIterable, Identifiable {
    case large = "大文件"
    case screenshot = "截图"
    case duplicate = "重复"

    var id: String { rawValue }
}