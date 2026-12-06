import Foundation
import Photos
import UIKit

enum ThumbnailLoader {
    /// 小缓存：同一张图在撤销、前后翻动时不再重复解码，出图更快也不闪。
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 60
        return cache
    }()

    static func load(_ asset: PHAsset, target: CGSize) async -> UIImage? {
        let key = "\(asset.localIdentifier)@\(Int(target.width))x\(Int(target.height))" as NSString
        if let hit = cache.object(forKey: key) { return hit }

        let image: UIImage? = await withCheckedContinuation { (continuation: CheckedContinuation<UIImage?, Never>) in
            let options = PHImageRequestOptions()
            // 关键：高清格式 + 精确尺寸。之前用 fastFormat 会先给一张极小的模糊图，
            // 而回调只取第一次，于是满屏都是糊的。
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .exact
            options.isNetworkAccessAllowed = true
            options.isSynchronous = false

            var finished = false
            var degraded: UIImage?

            PHImageManager.default().requestImage(
                for: asset,
                targetSize: target,
                contentMode: .aspectFill,
                options: options
            ) { img, info in
                if finished { return }

                if let cancelled = info?[PHImageCancelledKey] as? Bool, cancelled {
                    finished = true
                    continuation.resume(returning: degraded)
                    return
                }
                if info?[PHImageErrorKey] != nil {
                    finished = true
                    continuation.resume(returning: degraded)
                    return
                }
                if let isDegraded = info?[PHImageResultIsDegradedKey] as? Bool, isDegraded {
                    // 先到的低清预览先留着，等高清覆盖
                    if let img { degraded = img }
                    return
                }
                finished = true
                continuation.resume(returning: img ?? degraded)
            }
        }

        if let image { cache.setObject(image, forKey: key) }
        return image
    }

    static func asset(id: String) -> PHAsset? {
        PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    }

    /// 卡片按整屏比例取像素尺寸，保证放大到全屏也清晰。
    static func cardSize() -> CGSize {
        let scale = UIScreen.main.scale
        let width = max(UIScreen.main.bounds.width - 20, 320)
        let height = max(UIScreen.main.bounds.height - 210, 420)
        return CGSize(width: min(width * scale, 1600),
                      height: min(height * scale, 2800))
    }
}
