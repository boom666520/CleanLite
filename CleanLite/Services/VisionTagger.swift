import Foundation
import Photos
import UIKit
import Vision

/// 本机图像检索：用 Vision 的设备端分类器给照片打标签，索引存在沙盒里。
/// 全程不联网，分类模型随系统内置。
@MainActor
final class VisionTagger: ObservableObject {
    @Published private(set) var isIndexing = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var processed = 0
    @Published private(set) var total = 0

    /// assetID -> 英文标签数组
    @Published private(set) var labels: [String: [String]] = [:]

    private var indexURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("vision-index.json")
    }

    init() {
        loadIndex()
    }

    var indexedCount: Int { labels.count }

    // MARK: - 建索引

    func buildIndex(assets: [PHAsset], limit: Int = 600) async {
        guard !isIndexing else { return }

        let targets = Array(assets.filter { $0.mediaType == .image }.prefix(limit))
        guard !targets.isEmpty else { return }

        isIndexing = true
        processed = 0
        total = targets.count
        progress = 0

        for (offset, asset) in targets.enumerated() {
            if labels[asset.localIdentifier] == nil {
                if let tags = await Self.classify(asset) {
                    labels[asset.localIdentifier] = tags
                }
            }
            processed = offset + 1
            progress = Double(offset + 1) / Double(targets.count)
            if offset % 5 == 0 { await Task.yield() }
        }

        saveIndex()
        isIndexing = false
    }

    // MARK: - 检索

    func match(keyword: String) -> [String] {
        let key = keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return [] }

        let english = Self.chineseMap[key] ?? key

        return labels
            .filter { _, tags in
                tags.contains { $0.lowercased().contains(english) }
            }
            .map { $0.key }
    }

    // MARK: - 分类

    /// 缩到 224 再送进分类器，单张约几十毫秒。
    nonisolated static func classify(_ asset: PHAsset) async -> [String]? {
        let image = await ThumbnailLoader.load(asset, target: CGSize(width: 224, height: 224))
        guard let cgImage = image?.cgImage else { return nil }

        let request = VNClassifyImageRequest()
        do {
            try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
        } catch {
            return nil
        }

        let observations = (request.results ?? [])
            .filter { $0.confidence > 0.12 }
            .prefix(6)

        guard !observations.isEmpty else { return nil }
        return observations.map { $0.identifier }
    }

    // MARK: - 持久化

    private func loadIndex() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([String: [String]].self, from: data) else {
            return
        }
        labels = decoded
    }

    private func saveIndex() {
        guard let data = try? JSONEncoder().encode(labels) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }

    // MARK: - 常见中文词 -> Vision 英文标签

    static let chineseMap: [String: String] = [
        "人": "person", "狗": "dog", "猫": "cat", "鸟": "bird", "鱼": "fish",
        "花": "flower", "树": "tree", "草": "grass", "山": "mountain", "海": "ocean",
        "沙滩": "beach", "天空": "sky", "云": "cloud", "雪": "snow", "雨": "rain",
        "日落": "sunset", "夜景": "night", "车": "car", "汽车": "car", "自行车": "bicycle",
        "飞机": "airplane", "船": "boat", "火车": "train", "建筑": "building", "桥": "bridge",
        "房子": "house", "室内": "room", "街道": "street", "城市": "city", "公园": "park",
        "食物": "food", "水果": "fruit", "咖啡": "coffee", "蛋糕": "cake", "面包": "bread",
        "饮料": "drink", "酒": "wine", "书": "book", "电脑": "computer", "手机": "phone",
        "屏幕": "screen", "宠物": "pet", "衣服": "clothing", "鞋": "shoe", "包": "bag",
        "钱": "money", "文字": "text", "文档": "document", "图表": "chart", "人脸": "face"
    ]
}