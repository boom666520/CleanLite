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

    /// 实况照片：走系统 requestLivePhoto，iCloud 上的原图也能取到；
    /// 读不出来就返回 nil，由界面退回静态大图，绝不让视图拿到半成品。
    static func livePhoto(_ asset: PHAsset) async -> PHLivePhoto? {
        let scale = UIScreen.main.scale
        let target = CGSize(width: UIScreen.main.bounds.width * scale,
                            height: UIScreen.main.bounds.height * scale)

        let once = ResumeOnce()
        return await withCheckedContinuation { (continuation: CheckedContinuation<PHLivePhoto?, Never>) in
            let options = PHLivePhotoRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.version = .current
            options.isNetworkAccessAllowed = true

            PHImageManager.default().requestLivePhoto(
                for: asset,
                targetSize: target,
                contentMode: .aspectFit,
                options: options
            ) { live, info in
                if let degraded = info?[PHImageResultIsDegradedKey] as? Bool, degraded, live == nil {
                    return
                }
                guard once.claim() else { return }
                if let live, live.size.width > 0, live.size.height > 0 {
                    continuation.resume(returning: live)
                } else {
                    continuation.resume(returning: nil)
                }
            }

            // 兜底：系统回调迟迟不来时按"读不出来"处理，避免界面一直转圈。
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                guard once.claim() else { return }
                continuation.resume(returning: nil)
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

/// 保证 continuation 只被 resume 一次（多 resume 会直接闪退）。
final class ResumeOnce {
    private var done = false
    private let lock = NSLock()

    func claim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if done { return false }
        done = true
        return true
    }
}
