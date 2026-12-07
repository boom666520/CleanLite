import AVFoundation
import Foundation
import Photos
import UIKit

/// 大图 / 实况 / 视频的统一读取入口。
enum MediaLoader {

    /// 预览用的大图：按屏幕像素的 2 倍取，放大到 5 倍也不至于糊成马赛克。
    static func fullImage(_ asset: PHAsset) async -> UIImage? {
        await withCheckedContinuation { (continuation: CheckedContinuation<UIImage?, Never>) in
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .exact
            options.isNetworkAccessAllowed = true

            let scale = UIScreen.main.scale
            let target = CGSize(width: UIScreen.main.bounds.width * scale * 2,
                                height: UIScreen.main.bounds.height * scale * 2)

            var finished = false
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: target,
                contentMode: .aspectFit,
                options: options
            ) { image, info in
                if finished { return }
                if let degraded = info?[PHImageResultIsDegradedKey] as? Bool, degraded { return }
                finished = true
                continuation.resume(returning: image)
            }
        }
    }

    /// 实况照片：把原图和配对的视频各写一份到临时目录，再合成 PHLivePhoto。
    static func livePhoto(_ asset: PHAsset) async -> PHLivePhoto? {
        let resources = PHAssetResource.assetResources(for: asset)
        guard let photoRes = resources.first(where: { $0.type == .photo }),
              let videoRes = resources.first(where: { $0.type == .pairedVideo }) else {
            return nil
        }

        let dir = FileManager.default.temporaryDirectory
        let base = "\(asset.localIdentifier.hashValue)"
        let photoURL = dir.appendingPathComponent("live_\(base).jpg")
        let videoURL = dir.appendingPathComponent("live_\(base).mov")
        try? FileManager.default.removeItem(at: photoURL)
        try? FileManager.default.removeItem(at: videoURL)

        let options = PHAssetResourceRequestOptions()
        options.isNetworkAccessAllowed = true

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            PHAssetResourceManager.default().writeData(for: photoRes, toFile: photoURL, options: options) { _ in
                continuation.resume(returning: ())
            }
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            PHAssetResourceManager.default().writeData(for: videoRes, toFile: videoURL, options: options) { _ in
                continuation.resume(returning: ())
            }
        }

        guard FileManager.default.fileExists(atPath: photoURL.path),
              FileManager.default.fileExists(atPath: videoURL.path) else { return nil }

        return await withCheckedContinuation { (continuation: CheckedContinuation<PHLivePhoto?, Never>) in
            PHLivePhoto.request(
                withResourceFileURLs: [photoURL, videoURL],
                placeholderImage: nil,
                targetSize: .zero,
                contentMode: .aspectFit
            ) { live, _ in
                continuation.resume(returning: live)
            }
        }
    }

    static func player(_ asset: PHAsset) async -> AVPlayer? {
        await withCheckedContinuation { (continuation: CheckedContinuation<AVPlayer?, Never>) in
            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .automatic

            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                guard let avAsset else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: AVPlayer(playerItem: AVPlayerItem(asset: avAsset)))
            }
        }
    }

    /// 裁剪结果另存为新照片，原图不动。
    static func save(_ image: UIImage) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { success, error in
                if success {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: error ?? NSError(
                        domain: "CleanLite",
                        code: -3,
                        userInfo: [NSLocalizedDescriptionKey: "保存失败，请重试"]
                    ))
                }
            }
        }
    }
}

extension UIImage {
    /// 把带方向的图转正，裁剪时按像素算才不会错位。
    func normalized() -> UIImage {
        if imageOrientation == .up { return self }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
