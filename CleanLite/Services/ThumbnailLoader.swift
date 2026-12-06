import Foundation
import Photos
import UIKit

enum ThumbnailLoader {
    /// 同步请求 + 后台队列，行为确定，不会出现回调不触发导致挂住的情况。
    static func load(_ asset: PHAsset, target: CGSize = CGSize(width: 240, height: 240)) async -> UIImage? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let options = PHImageRequestOptions()
                options.deliveryMode = .fast
                options.resizeMode = .fast
                options.isNetworkAccessAllowed = true
                options.isSynchronous = true

                var result: UIImage?
                PHImageManager.default().requestImage(
                    for: asset,
                    targetSize: target,
                    contentMode: .aspectFill,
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
}

enum PhotoDeleter {
    static func delete(ids: [String]) async throws {
        guard !ids.isEmpty else { return }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                let assets = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }, completionHandler: { success, error in
                if success {
                    continuation.resume()
                } else {
                    let fallback = NSError(
                        domain: "CleanLite",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "删除失败，请重试"]
                    )
                    continuation.resume(throwing: error ?? fallback)
                }
            })
        }
    }
}