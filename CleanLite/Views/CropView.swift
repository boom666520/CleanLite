import Photos
import SwiftUI
import UIKit

/// 裁剪：拖四个角缩放、拖框体移动，保存成一张新照片，原图不动。
/// 裁剪框统一用归一化坐标（0~1）存，缩放、旋转、尺寸变化都不会错位。
struct CropView: View {
    let asset: PHAsset
    let source: UIImage?

    @State private var image: UIImage?
    @State private var failed = false
    @State private var frame = CropFrame.initial
    @State private var startFrame = CropFrame.initial
    @State private var handle: CropHandle = .none
    @State private var dragging = false
    @State private var saving = false
    @State private var tip: String?
    @AppStorage("cropKeepOriginal") private var keepOriginal = true

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            topBar
            content
            bottomBar
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task { await load() }
    }

    // MARK: - 顶栏 / 底栏

    private var topBar: some View {
        HStack {
            Button("取消") { dismiss() }
                .foregroundStyle(.white)
            Spacer()
            Text("裁剪").font(.headline).foregroundStyle(.white)
            Spacer()
            Button(saving ? "保存中…" : "保存") { save() }
                .foregroundStyle(image == nil || saving ? Color.white.opacity(0.35) : Color.white)
                .disabled(image == nil || saving)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("保留原照片")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.85))
                Toggle("", isOn: $keepOriginal)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .scaleEffect(0.85)
                    .disabled(saving)
            }

            Text(keepOriginal ? "存成新的一张，原图不动" : "存成新的一张，存完删掉原图")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.45))

            if let tip {
                Text(tip)
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else {
                Text("拖四个角改框，拖框内移动")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
            }

            Button {
                withAnimation(.easeOut(duration: 0.15)) {
                    frame = .initial
                }
            } label: {
                Text("重置")
                    .font(.footnote.weight(.medium))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 7)
                    .background(.white.opacity(0.12), in: Capsule())
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: - 画面

    @ViewBuilder
    private var content: some View {
        if let image {
            GeometryReader { geo in
                let box = fit(image.size, in: geo.size)
                let rect = frame.rect(in: box)

                ZStack(alignment: .topLeading) {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: box.width, height: box.height)
                        .position(x: box.midX, y: box.midY)

                    Canvas { ctx, _ in
                        var outside = Path(CGRect(origin: .zero, size: geo.size))
                        outside.addRect(rect)
                        ctx.fill(outside,
                                 with: .color(.black.opacity(0.6)),
                                 style: FillStyle(eoFill: true))

                        var border = Path()
                        border.addRect(rect)
                        ctx.stroke(border, with: .color(.white), lineWidth: 1)

                        var thirds = Path()
                        for i in 1..<3 {
                            let x = rect.minX + rect.width * CGFloat(i) / 3
                            let y = rect.minY + rect.height * CGFloat(i) / 3
                            thirds.move(to: CGPoint(x: x, y: rect.minY))
                            thirds.addLine(to: CGPoint(x: x, y: rect.maxY))
                            thirds.move(to: CGPoint(x: rect.minX, y: y))
                            thirds.addLine(to: CGPoint(x: rect.maxX, y: y))
                        }
                        ctx.stroke(thirds, with: .color(.white.opacity(0.35)), lineWidth: 0.6)

                        let corners = [rect.origin,
                                       CGPoint(x: rect.maxX, y: rect.minY),
                                       CGPoint(x: rect.minX, y: rect.maxY),
                                       CGPoint(x: rect.maxX, y: rect.maxY)]
                        for idx in 0..<corners.count {
                            let corner = corners[idx]
                            let sx: CGFloat = (idx == 0 || idx == 2) ? 1 : -1
                            let sy: CGFloat = (idx == 0 || idx == 1) ? 1 : -1
                            let path = Path { p in
                                p.move(to: CGPoint(x: corner.x + 20 * sx, y: corner.y))
                                p.addLine(to: CGPoint(x: corner.x + 20 * sx, y: corner.y + 6 * sy))
                                p.addLine(to: CGPoint(x: corner.x + 6 * sx, y: corner.y + 6 * sy))
                                p.addLine(to: CGPoint(x: corner.x, y: corner.y + 20 * sy))
                            }
                            ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .allowsHitTesting(false)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .local)
                        .onChanged { value in
                            if !dragging {
                                dragging = true
                                begin(at: value.startLocation, box: box)
                            }
                            update(value.translation, box: box)
                        }
                        .onEnded { _ in
                            dragging = false
                            handle = .none
                            tip = nil
                        }
                )
            }
        } else if failed {
            VStack(spacing: 10) {
                Text("这张读不出来，没法裁剪")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.7))
                Button("返回") { dismiss() }
                    .font(.footnote)
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - 手势

    private func begin(at point: CGPoint, box: CGRect) {
        startFrame = frame
        handle = hitTest(point, box: box)
        if handle == .none {
            tip = "点住框内或四个角再拖"
        }
    }

    private func hitTest(_ point: CGPoint, box: CGRect) -> CropHandle {
        let rect = frame.rect(in: box)
        let touch: CGFloat = 46
        if hypot(point.x - rect.minX, point.y - rect.minY) < touch { return .topLeft }
        if hypot(point.x - rect.maxX, point.y - rect.minY) < touch { return .topRight }
        if hypot(point.x - rect.minX, point.y - rect.maxY) < touch { return .bottomLeft }
        if hypot(point.x - rect.maxX, point.y - rect.maxY) < touch { return .bottomRight }
        if rect.insetBy(dx: -8, dy: -8).contains(point) { return .move }
        return .none
    }

    private func update(_ translation: CGSize, box: CGRect) {
        guard handle != .none, box.width > 1, box.height > 1 else { return }
        let dx = translation.width / box.width
        let dy = translation.height / box.height
        func clamp(_ v: CGFloat) -> CGFloat { min(max(v, 0), 1) }

        let minSide: CGFloat = 0.1
        var f = startFrame

        switch handle {
        case .topLeft:
            let x = min(max(f.x + dx, 0), f.x + f.w - minSide)
            let y = min(max(f.y + dy, 0), f.y + f.h - minSide)
            f = CropFrame(x: x, y: y, w: f.x + f.w - x, h: f.y + f.h - y)
        case .topRight:
            let y = min(max(f.y + dy, 0), f.y + f.h - minSide)
            let x = min(max(f.x + f.w + dx, f.x + minSide), 1)
            f = CropFrame(x: f.x, y: y, w: x - f.x, h: f.y + f.h - y)
        case .bottomLeft:
            let x = min(max(f.x + dx, 0), f.x + f.w - minSide)
            let y = min(max(f.y + f.h + dy, f.y + minSide), 1)
            f = CropFrame(x: x, y: f.y, w: f.x + f.w - x, h: y - f.y)
        case .bottomRight:
            let x = min(max(f.x + f.w + dx, f.x + minSide), 1)
            let y = min(max(f.y + f.h + dy, f.y + minSide), 1)
            f = CropFrame(x: f.x, y: f.y, w: x - f.x, h: y - f.y)
        case .move:
            let x = clamp(f.x + dx)
            let y = clamp(f.y + dy)
            f = CropFrame(x: min(x, 1 - f.w), y: min(y, 1 - f.h), w: f.w, h: f.h)
        case .none:
            return
        }

        frame = f
    }

    // MARK: - 数据

    private func load() async {
        if let source {
            image = source
            return
        }
        let loaded = await MediaLoader.fullImage(asset)
        image = loaded
        failed = (loaded == nil)
    }

    private func save() {
        guard let image else { return }
        saving = true
        tip = nil

        let flat = image.normalized()
        let pixelW = flat.size.width * flat.scale
        let pixelH = flat.size.height * flat.scale
        let rect = CGRect(x: frame.x * pixelW,
                          y: frame.y * pixelH,
                          width: frame.w * pixelW,
                          height: frame.h * pixelH).integral

        guard rect.width >= 2, rect.height >= 2,
              let cg = flat.cgImage,
              let cut = cg.cropping(to: rect) else {
            saving = false
            tip = "这块太小了，把框拉大一点"
            return
        }

        let result = UIImage(cgImage: cut, scale: flat.scale, orientation: .up)

        Task {
            do {
                try await MediaLoader.save(result)

                var doneTip = "已存为新照片"
                if !keepOriginal {
                    do {
                        try await PhotoLibrary.delete(ids: [asset.localIdentifier])
                        doneTip = "已存为新照片，原图已删"
                    } catch {
                        doneTip = "新图已存，原图没删掉（可能取消了确认）"
                    }
                }

                tip = doneTip
                try? await Task.sleep(nanoseconds: 800_000_000)
                dismiss()
            } catch {
                saving = false
                tip = "保存失败：\(error.localizedDescription)"
            }
        }
    }

    private func fit(_ imageSize: CGSize, in bounds: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0,
              bounds.width > 1, bounds.height > 1 else { return .zero }
        let scale = min(bounds.width / imageSize.width,
                        bounds.height / imageSize.height)
        let width = imageSize.width * scale
        let height = imageSize.height * scale
        return CGRect(x: (bounds.width - width) / 2,
                      y: (bounds.height - height) / 2,
                      width: width,
                      height: height)
    }
}

/// 归一化裁剪框（单位：整张图的比例 0~1）。
struct CropFrame: Equatable {
    var x: CGFloat
    var y: CGFloat
    var w: CGFloat
    var h: CGFloat

    static let initial = CropFrame(x: 0.06, y: 0.06, w: 0.88, h: 0.88)

    func rect(in box: CGRect) -> CGRect {
        CGRect(x: box.minX + x * box.width,
               y: box.minY + y * box.height,
               width: w * box.width,
               height: h * box.height)
    }
}

enum CropHandle {
    case none, topLeft, topRight, bottomLeft, bottomRight, move
}
