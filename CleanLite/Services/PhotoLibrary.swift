import Foundation
import Photos
import UIKit

enum PhotoLibrary {

    // MARK: - 权限

    static func ensureAuthorized() async -> Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if status == .authorized || status == .limited { return true }
        if status == .denied || status == .restricted { return false }
        let result = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return result == .authorized || result == .limited
    }

    // MARK: - 读取

    static func fetchAll() -> PHFetchResult<PHAsset> {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.includeHiddenAssets = false
        return PHAsset.fetchAssets(with: options)
    }

    static func allAssets() async -> [PHAsset] {
        await withCheckedContinuation { (continuation: CheckedContinuation<[PHAsset], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = fetchAll()
                var list: [PHAsset] = []
                list.reserveCapacity(result.count)
                result.enumerateObjects { asset, _, _ in list.append(asset) }
                continuation.resume(returning: list)
            }
        }
    }

    /// 按月统计，一次遍历算完，避免每个月都全表扫。
    static func monthBuckets() async -> [MonthBucket] {
        await withCheckedContinuation { (continuation: CheckedContinuation<[MonthBucket], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = fetchAll()
                var counter: [String: Int] = [:]
                var yearMap: [String: (Int, Int)] = [:]
                let calendar = Calendar.current

                result.enumerateObjects { asset, _, _ in
                    guard let date = asset.creationDate else { return }
                    let comps = calendar.dateComponents([.year, .month], from: date)
                    guard let y = comps.year, let m = comps.month else { return }
                    let key = "\(y)-\(m)"
                    counter[key, default: 0] += 1
                    yearMap[key] = (y, m)
                }

                let buckets = counter.compactMap { key, count -> MonthBucket? in
                    guard let (y, m) = yearMap[key] else { return nil }
                    return MonthBucket(year: y, month: m, count: count)
                }
                .sorted { ($0.year, $0.month) > ($1.year, $1.month) }

                continuation.resume(returning: buckets)
            }
        }
    }

    static func assets(in bucket: MonthBucket) async -> [PHAsset] {
        await withCheckedContinuation { (continuation: CheckedContinuation<[PHAsset], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let calendar = Calendar.current
                var comps = DateComponents()
                comps.year = bucket.year
                comps.month = bucket.month
                comps.day = 1
                guard let start = calendar.date(from: comps),
                      let end = calendar.date(byAdding: .month, value: 1, to: start) else {
                    continuation.resume(returning: [])
                    return
                }

                let options = PHFetchOptions()
                options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
                options.predicate = NSPredicate(
                    format: "creationDate >= %@ AND creationDate < %@",
                    start as NSDate,
                    end as NSDate
                )
                let result = PHAsset.fetchAssets(with: options)
                var list: [PHAsset] = []
                list.reserveCapacity(result.count)
                result.enumerateObjects { asset, _, _ in list.append(asset) }
                continuation.resume(returning: list)
            }
        }
    }

    /// 从全库随机抽 limit 张，先取总数再随机取下标，不会把整库读进内存。
    static func randomAssets(limit: Int = 50) async -> [PHAsset] {
        await withCheckedContinuation { (continuation: CheckedContinuation<[PHAsset], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = fetchAll()
                let total = result.count
                guard total > 0 else {
                    continuation.resume(returning: [])
                    return
                }

                let target = min(limit, total)
                var picked = Set<Int>()
                while picked.count < target {
                    picked.insert(Int.random(in: 0..<total))
                }
                let list = picked.sorted().map { result.object(at: $0) }
                continuation.resume(returning: list)
            }
        }
    }

    // MARK: - 转换

    static func makeItem(_ asset: PHAsset) -> MediaItem {
        let resources = PHAssetResource.assetResources(for: asset)
        let isGIF = resources.contains { $0.uniformTypeIdentifier == "com.compuserve.gif" }

        let kind: MediaKind
        if asset.mediaType == .video {
            kind = .video
        } else if asset.mediaSubtypes.contains(.photoLive) {
            kind = .livePhoto
        } else if isGIF {
            kind = .gif
        } else {
            kind = .photo
        }

        return MediaItem(
            id: asset.localIdentifier,
            kind: kind,
            creationDate: asset.creationDate ?? .distantPast,
            duration: asset.duration,
            isFavorite: asset.isFavorite,
            pixelWidth: asset.pixelWidth,
            pixelHeight: asset.pixelHeight
        )
    }

    /// 收藏的全库照片/视频，按时间倒序。
    static func favoriteAssets() -> [PHAsset] {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(
            format: "isFavorite == YES AND (mediaType == %d OR mediaType == %d)",
            PHAssetMediaType.image.rawValue,
            PHAssetMediaType.video.rawValue
        )
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let fetch = PHAsset.fetchAssets(with: options)
        var list: [PHAsset] = []
        list.reserveCapacity(fetch.count)
        fetch.enumerateObjects { asset, _, _ in list.append(asset) }
        return list
    }

    /// 收藏的条目，fetch 放到后台队列，别把主线程堵住。
    static func favoriteItems() async -> [MediaItem] {
        await withCheckedContinuation { (continuation: CheckedContinuation<[MediaItem], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = items(from: favoriteAssets())
                continuation.resume(returning: result)
            }
        }
    }

    static func items(for ids: [String]) -> [MediaItem] {
        guard !ids.isEmpty else { return [] }
        let fetch = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        var list: [MediaItem] = []
        fetch.enumerateObjects { asset, _, _ in list.append(makeItem(asset)) }
        return list
    }

    static func items(from assets: [PHAsset]) -> [MediaItem] {
        assets.map { makeItem($0) }
    }

    /// 大列表转换放后台，别在主线程逐个读 PHAsset 属性。
    static func itemsAsync(from assets: [PHAsset]) async -> [MediaItem] {
        await withCheckedContinuation { (continuation: CheckedContinuation<[MediaItem], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: items(from: assets))
            }
        }
    }

    // MARK: - 写入

    private static func performChange(_ block: @escaping () -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges(block) { success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: error ?? NSError(
                        domain: "CleanLite",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "操作失败，请重试"]
                    ))
                }
            }
        }
    }

    /// 批量删除。photos 会统一走一次事务，只在用户确认后调用。
    static func delete(ids: [String]) async throws {
        guard !ids.isEmpty else { return }
        try await performChange {
            let fetch = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
            let list = NSMutableArray(capacity: fetch.count)
            fetch.enumerateObjects { asset, _, _ in list.add(asset) }
            PHAssetChangeRequest.deleteAssets(list)
        }
    }

    static func setFavorite(_ id: String, value: Bool) async {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else {
            return
        }
        try? await performChange {
            PHAssetChangeRequest(for: asset).isFavorite = value
        }
    }

    /// 加入相册，不存在就按标题新建。
    static func addToAlbum(ids: [String], title: String) async throws {
        guard !ids.isEmpty else { return }

        var collection = findAlbum(title: title)

        if collection == nil {
            var placeholderID: String?
            try await performChange {
                let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: title)
                placeholderID = request.placeholderForCreatedAssetCollection.localIdentifier
            }
            if let placeholderID = placeholderID {
                collection = PHAssetCollection
                    .fetchAssetCollections(withLocalIdentifiers: [placeholderID], options: nil)
                    .firstObject
            }
        }

        guard let target = collection else {
            throw NSError(domain: "CleanLite", code: -2,
                          userInfo: [NSLocalizedDescriptionKey: "相册创建失败"])
        }

        try await performChange {
            let request = PHAssetCollectionChangeRequest(for: target)
            let fetch = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
            let list = NSMutableArray(capacity: fetch.count)
            fetch.enumerateObjects { asset, _, _ in list.add(asset) }
            request?.addAssets(list)
        }
    }

    private static func findAlbum(title: String) -> PHAssetCollection? {
        let collections = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
        var found: PHAssetCollection?
        collections.enumerateObjects { collection, _, stop in
            if collection.localizedTitle == title {
                found = collection
                stop.pointee = true
            }
        }
        return found
    }
}