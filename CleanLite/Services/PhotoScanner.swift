import Foundation
import Photos
import UIKit
import CoreGraphics

@MainActor
final class PhotoScanner: ObservableObject {
    @Published var isScanning = false
    @Published var progress: Double = 0
    @Published var statusText = ""
    @Published var snapshot: ScanSnapshot?

    // MARK: - 权限

    func requestPermission() async -> Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if status == .authorized || status == .limited { return true }
        if status == .denied || status == .restricted { return false }
        let new = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return new == .authorized || new == .limited
    }

    // MARK: - 扫描主流程

    func scan() async {
        guard await requestPermission() else {
            statusText = "没有相册权限，请到设置里开启"
            return
        }

        isScanning = true
        progress = 0
        snapshot = nil
        defer { isScanning = false }

        let assets = Self.fetchAllAssets()

        // 1. 元数据
        var infos: [AssetInfo] = []
        infos.reserveCapacity(assets.count)
        for (index, asset) in assets.enumerated() {
            infos.append(Self.makeInfo(asset))
            if index % 50 == 0 {
                statusText = "读取资源 \(index)/\(assets.count)"
                progress = assets.isEmpty ? 0 : Double(index) / Double(assets.count) * 0.5
            }
            if index % 200 == 0 { await Task.yield() }
        }

        // 2. 重复照片：先按像素尺寸分桶，再在桶内做感知哈希聚类
        statusText = "查找重复照片"
        var buckets: [String: [Int]] = [:]
        for (i, info) in infos.enumerated() where !info.isVideo && info.pixelWidth >= 64 {
            let key = "\(info.pixelWidth)x\(info.pixelHeight)"
            buckets[key, default: []].append(i)
        }

        let candidateBuckets = buckets.values.filter { $0.count > 1 }.prefix(60)
        let hashTotal = max(candidateBuckets.reduce(0) { $0 + $1.count }, 1)

        var groups: [[AssetInfo]] = []
        var handled = 0
        var budget = 900

        for bucket in candidateBuckets {
            var hashed: [Int] = []
            for i in bucket where budget > 0 {
                infos[i].fingerprint = await Self.hash(asset: assets[i]) ?? 0
                hashed.append(i)
                budget -= 1
                handled += 1
                if handled % 10 == 0 {
                    statusText = "比对照片 \(handled)/\(hashTotal)"
                    progress = 0.5 + 0.45 * Double(handled) / Double(hashTotal)
                    await Task.yield()
                }
            }

            let valid = hashed.filter { infos[$0].fingerprint != 0 }
            var rest = valid
            while let first = rest.first {
                var group = [first]
                var remain: [Int] = []
                for other in rest.dropFirst() {
                    if Self.hamming(infos[first].fingerprint, infos[other].fingerprint) <= 8 {
                        group.append(other)
                    } else {
                        remain.append(other)
                    }
                }
                rest = remain
                if group.count > 1 {
                    let members = group
                        .map { infos[$0] }
                        .sorted { $0.creationDate < $1.creationDate }
                    groups.append(members)
                }
            }
        }

        // 3. 汇总
        let photoBytes = infos.reduce(Int64(0)) { $0 + $1.byteSize }
        let large = infos
            .filter { $0.byteSize >= 1_000_000 }
            .sorted { $0.byteSize > $1.byteSize }
        let screenshots = infos
            .filter { $0.isScreenshot }
            .sorted { $0.creationDate > $1.creationDate }

        snapshot = ScanSnapshot(
            largeFiles: Array(large.prefix(300)),
            screenshots: Array(screenshots.prefix(600)),
            duplicateGroups: groups,
            photoCount: infos.count,
            photoBytes: photoBytes
        )

        progress = 1
        statusText = "完成，共 \(infos.count) 项"
    }

    // MARK: - 底层工具

    nonisolated static func fetchAllAssets() -> [PHAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.includeHiddenAssets = false
        let result = PHAsset.fetchAssets(with: options)

        var assets: [PHAsset] = []
        assets.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            assets.append(asset)
        }
        return assets
    }

    nonisolated static func makeInfo(_ asset: PHAsset) -> AssetInfo {
        AssetInfo(
            id: asset.localIdentifier,
            pixelWidth: asset.pixelWidth,
            pixelHeight: asset.pixelHeight,
            byteSize: byteSize(of: asset),
            creationDate: asset.creationDate ?? .distantPast,
            isScreenshot: asset.mediaSubtypes.contains(.photoScreenshot),
            isVideo: asset.mediaType == .video,
            duration: asset.duration
        )
    }

    /// PHAssetResource 没有公开的 fileSize 属性，这里走 KVC 读取。
    /// 仅用于个人自用 App；若要上架 App Store，需要用 requestData 累加字节数来替代。
    nonisolated static func byteSize(of asset: PHAsset) -> Int64 {
        let resources = PHAssetResource.assetResources(for: asset)
        var total: Int64 = 0
        for resource in resources {
            if let value = resource.value(forKey: "fileSize") as? Int64 {
                total += value
            } else if let value = resource.value(forKey: "fileSize") as? Int {
                total += Int64(value)
            }
        }
        return total
    }

    nonisolated static func hash(asset: PHAsset) async -> UInt64? {
        await withCheckedContinuation { (continuation: CheckedContinuation<UInt64?, Never>) in
            DispatchQueue.global(qos: .utility).async {
                let options = PHImageRequestOptions()
                options.deliveryMode = .fastFormat
                options.resizeMode = .fast
                options.isNetworkAccessAllowed = true
                options.isSynchronous = true

                var result: UInt64?
                PHImageManager.default().requestImage(
                    for: asset,
                    targetSize: CGSize(width: 16, height: 16),
                    contentMode: .aspectFill,
                    options: options
                ) { image, _ in
                    if let image {
                        result = averageHash(image)
                    }
                }
                continuation.resume(returning: result)
            }
        }
    }

    /// 8x8 均值哈希，缩放后逐像素与均值比较，得到 64 位指纹。
    nonisolated static func averageHash(_ image: UIImage, side: Int = 8) -> UInt64 {
        guard let cgImage = image.cgImage else { return 0 }

        var pixels = [UInt8](repeating: 0, count: side * side)
        let colorSpace = CGColorSpaceCreateDeviceGray()

        let ok = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: side,
                height: side,
                bitsPerComponent: 8,
                bytesPerRow: side,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }

            context.interpolationQuality = .low
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard ok else { return 0 }

        let sum = pixels.reduce(0) { $0 + Int($1) }
        let average = sum / (side * side)

        var hash: UInt64 = 0
        for (index, value) in pixels.enumerated() where Int(value) >= average {
            hash |= (UInt64(1) << UInt64(index))
        }
        return hash
    }

    nonisolated static func hamming(_ a: UInt64, _ b: UInt64) -> Int {
        (a ^ b).nonzeroBitCount
    }
}