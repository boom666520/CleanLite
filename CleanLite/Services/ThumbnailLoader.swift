import Foundation
import Photos
import UIKit

enum ThumbnailLoader {
    /// 同步请求 + 后台队列，行为确定，不会出现回调不触发导致挂住的情况。
    static func load(_ asset: PHAsset, target: CGSize) async -> UIImage? {
        await withCheckedContinuation { (continuation: CheckedContinuation<UIImage?, Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let options = PHImageRequestOptions()
                options.deliveryMode = .fastFormat
                options.resizeMode = .fast
                options.isNetworkAccessAllowed = true
                options.isSynchronous = true

                var result: UIImage?
                PHImageManager.default().requestImage(
                    for: asset,
                    targetSize: target,
                    contentMode: .aspectFit,
                    options: options
                ) { image, _ in
                    result = image
                }
                continuation.resume(returning: result)
            }
        }
    }

    static func asset(id: String) -> PHAsset? {
        PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    }

    /// 卡片用的中等尺寸，按屏幕宽度取，避免加载原图。
    static func cardSize() -> CGSize {
        let width = UIScreen.main.bounds.width
        return CGSize(width: width * 2, height: width * 2)
    }
}