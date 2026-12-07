import AVKit
import PhotosUI
import SwiftUI
import UIKit

/// 全屏预览：双指放大、双击缩放、裁剪；视频直接播，实况直接放。
struct ViewerPage: View {
    let item: MediaItem

    @State private var image: UIImage?
    @State private var livePhoto: PHLivePhoto?
    @State private var player: AVPlayer?
    @State private var loading = true
    @State private var showCrop = false
    @State private var savedTip: String?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            content

            VStack {
                topBar
                Spacer()
            }

            if let savedTip {
                VStack {
                    Spacer()
                    Text(savedTip)
                        .font(.footnote)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(.bottom, 40)
                }
            }
        }
        .preferredColorScheme(.dark)
        .task { await load() }
        .fullScreenCover(isPresented: $showCrop) {
            if let asset = ThumbnailLoader.asset(id: item.id) {
                CropView(asset: asset, source: image)
            }
        }
        .onDisappear { player?.pause() }
    }

    @ViewBuilder
    private var content: some View {
        switch item.kind {
        case .video:
            if let player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
                    .onAppear { player.play() }
            } else {
                placeholder
            }
        case .livePhoto:
            if let livePhoto {
                LivePhotoRepresentable(livePhoto: livePhoto)
                    .ignoresSafeArea()
            } else {
                ZStack {
                    zoomable
                    if !loading {
                        VStack {
                            Spacer()
                            Text("这张实况读不出来，先按静态图看")
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.6))
                                .padding(.bottom, 40)
                        }
                    }
                }
            }
        default:
            zoomable
        }
    }

    private var zoomable: some View {
        Group {
            if let image {
                ZoomableImage(image: image)
                    .ignoresSafeArea()
            } else {
                placeholder
            }
        }
    }

    private var placeholder: some View {
        Group {
            if loading {
                ProgressView().tint(.white)
            } else {
                Text("这张暂时读不出来")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
            }

            Spacer()

            if item.kind == .livePhoto, livePhoto != nil {
                Label("长按播实况", systemImage: "livephoto")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
            }

            if item.kind != .video {
                Button {
                    showCrop = true
                } label: {
                    Image(systemName: "crop")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [.black.opacity(0.6), .clear],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
        )
    }

    private func load() async {
        guard let asset = ThumbnailLoader.asset(id: item.id) else {
            loading = false
            return
        }

        switch item.kind {
        case .video:
            player = await MediaLoader.player(asset)
        case .livePhoto:
            livePhoto = await MediaLoader.livePhoto(asset)
            if livePhoto == nil {
                image = await MediaLoader.fullImage(asset)
            }
        default:
            image = await MediaLoader.fullImage(asset)
        }

        loading = false
    }
}

// MARK: - 缩放

struct ZoomableImage: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.delegate = context.coordinator
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 5
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.bouncesZoom = true
        scroll.backgroundColor = .clear

        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.frame = scroll.bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.addSubview(imageView)
        context.coordinator.imageView = imageView

        let doubleTap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleDoubleTap(_:))
        )
        doubleTap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(doubleTap)

        return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) {
        context.coordinator.imageView?.frame = scroll.bounds
        if context.coordinator.imageView?.image !== image {
            context.coordinator.imageView?.image = image
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var imageView: UIImageView?

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let scroll = gesture.view as? UIScrollView else { return }
            if scroll.zoomScale > 1.01 {
                scroll.setZoomScale(1, animated: true)
                return
            }
            let point = gesture.location(in: scroll)
            let size = CGSize(width: scroll.bounds.width / 2.6,
                              height: scroll.bounds.height / 2.6)
            let rect = CGRect(x: point.x - size.width / 2,
                              y: point.y - size.height / 2,
                              width: size.width,
                              height: size.height)
            scroll.zoom(to: rect, animated: true)
        }
    }
}

// MARK: - 实况

struct LivePhotoRepresentable: UIViewRepresentable {
    let livePhoto: PHLivePhoto

    func makeUIView(context: Context) -> LivePhotoHostView {
        let view = LivePhotoHostView()
        view.contentMode = .scaleAspectFit
        view.clipsToBounds = true
        view.livePhoto = livePhoto
        return view
    }

    func updateUIView(_ view: LivePhotoHostView, context: Context) {
        if view.livePhoto !== livePhoto {
            view.livePhoto = livePhoto
        }
        view.startHintWhenReady()
    }
}

/// 关键点：PVLivePhotoView 在拿到真实尺寸之前不能启动播放，
/// 否则会在内部布局里算出非法数值直接崩。这里等 window 和 bounds 都就绪再动手。
final class LivePhotoHostView: PHLivePhotoView {
    private var hinted = false

    override func didMoveToWindow() {
        super.didMoveToWindow()
        startHintWhenReady()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        startHintWhenReady()
    }

    func startHintWhenReady() {
        guard !hinted, window != nil, bounds.width > 2, bounds.height > 2, livePhoto != nil else {
            return
        }
        hinted = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, self.window != nil, self.livePhoto != nil,
                  self.bounds.width > 2, self.bounds.height > 2 else { return }
            self.startPlayback(with: .hint)
        }
    }
}
