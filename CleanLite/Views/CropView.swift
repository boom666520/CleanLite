import Photos
import UIKit
import SwiftUI

/// 裁剪：拖四个角缩放、拖框体移动，保存成一张新照片，原图不动。
struct CropView: View {
    let asset: PHAsset
    let source: UIImage?

    @State private var image: UIImage?
    @State private var display: CGRect = .zero
    @State private var crop: CGRect = .zero
    @State private var startCrop: CGRect = .zero
    @State private var mode: CropHandle = .none
    @State private var dragging = false
    @State private var saving = false
    @State private var tip: String?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                canvas
                bottomBar
            }
        }
        .preferredColorScheme(.dark)
        .task { await load() }
    }

    private var topBar: some View {
        HStack {
            Button("取消") { dismiss() }
                .foregroundStyle(.white)
            Spacer()
            Text("裁剪").font(.headline).foregroundStyle(.white)
            Spacer()
            Button(saving ? "保存中…" : "保存") { save() }
                .foregroundStyle(saving ? .white.opacity(0.4) : .white)
                .disabled(saving || image == nil)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var canvas: some View {
        if let image {
            GeometryReader { geo in
                let fitted = fitRect(image.size, in: geo.size)
                ZStack(alignment: .topLeading) {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: fitted.width, height: fitted.height)
                        .offset(x: fitted.minX, y: fitted.minY)

                    Canvas { ctx, size in
                        var overlay = Path(CGRect(origin: .zero, size: size))
                        overlay.addRect(crop)
                        ctx.fill(overlay,
                                 with: .color(.black.opacity(0.55)),
                                 style: FillStyle(eoFill: true))

                        var border = Path()
                        border.addRect(crop)
                        ctx.stroke(border, with: .color(.white), lineWidth: 1.2)

                        var thirds = Path()
                        for i in 1..<3 {
                            let x = crop.minX + crop.width * CGFloat(i) / 3
                            let y = crop.minY + crop.height * CGFloat(i) / 3
                            thirds.move(to: CGPoint(x: x, y: crop.minY))
                            thirds.addLine(to: CGPoint(x: x, y: crop.maxY))
                            thirds.move(to: CGPoint(x: crop.minX, y: y))
                            thirds.addLine(to: CGPoint(x: crop.maxX, y: y))
                        }
                        ctx.stroke(thirds,
                                   with: .color(.white.opacity(0.4)),
                                   lineWidth: 0.7)

                        var corners = Path()
                        let len: CGFloat = 18
                        for corner in [crop.origin,
                                       CGPoint(x: crop.maxX, y: crop.minY),
                                       CGPoint(x: crop.minX, y: crop.maxY),
                                       CGPoint(x: crop.maxX, y: crop.maxY)] {
                            let sx: CGFloat = corner.x == crop.minX ? 1 : -1
                            let sy: CGFloat = corner.y == crop.minY ? 1 : -1
                            corners.move(to: corner)
                            corners.addLine(to: CGPoint(x: corner.x + len * sx, y: corner.y))
                            corners.move(to: corner)
                            corners.addLine(to: CGPoint(x: corner.x, y: corner.y + len * sy))
                        }
                        ctx.stroke(corners,
                                   with: .color(.white),
                                   lineWidth: 3)
                    }
                    .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !dragging {
                                dragging = true
                                startCrop = crop
                                mode = hitTest(value.startLocation, crop: crop)
                            }
                            update(value.translation, display: fitted)
                        }
                        .onEnded { _ in
                            dragging = false
                            mode = .none
                        }
                )
                .onAppear {
                    display = fitted
                    if crop == .zero {
                        crop = fitted.insetBy(dx: fitted.width * 0.08,
                                              dy: fitted.height * 0.08)
                    }
                }
                .onChange(of: geo.size) { newSize in
                    display = fitRect(image.size, in: newSize)
                }
            }
            .padding(.horizontal, 8)
        } else {
            ProgressView().tint(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 6) {
            Text(tip ?? "拖四个角改框，拖框内移动")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.vertical, 12)
    }

    // MARK: - 手势

    private func hitTest(_ point: CGPoint, crop: CGRect) -> CropHandle {
        let touch: CGFloat = 38
        if hypot(point.x - crop.minX, point.y - crop.minY) < touch { return .topLeft }
        if hypot(point.x - crop.maxX, point.y - crop.minY) < touch { return .topRight }
        if hypot(point.x - crop.minX, point.y - crop.maxY) < touch { return .bottomLeft }
        if hypot(point.x - crop.maxX, point.y - crop.maxY) < touch { return .bottomRight }
        if crop.contains(point) { return .move }
        return .none
    }

    private func update(_ translation: CGSize, display: CGRect) {
        guard mode != .none else { return }
        let minSize: CGFloat = 60
        var c = startCrop

        switch mode {
        case .topLeft:
            let x = min(max(startCrop.minX + translation.width, display.minX), startCrop.maxX - minSize)
            let y = min(max(startCrop.minY + translation.height, display.minY), startCrop.maxY - minSize)
            c = CGRect(x: x, y: y, width: startCrop.maxX - x, height: startCrop.maxY - y)
        case .topRight:
            let y = min(max(startCrop.minY + translation.height, display.minY), startCrop.maxY - minSize)
            let x = min(max(startCrop.maxX + translation.width, startCrop.minX + minSize), display.maxX)
            c = CGRect(x: startCrop.minX, y: y, width: x - startCrop.minX, height: startCrop.maxY - y)
        case .bottomLeft:
            let x = min(max(startCrop.minX + translation.width, display.minX), startCrop.maxX - minSize)
            let y = min(max(startCrop.maxY + translation.height, startCrop.minY + minSize), display.maxY)
            c = CGRect(x: x, y: startCrop.minY, width: startCrop.maxX - x, height: y - startCrop.minY)
        case .bottomRight:
            let x = min(max(startCrop.maxX + translation.width, startCrop.minX + minSize), display.maxX)
            let y = min(max(startCrop.maxY + translation.height, startCrop.minY + minSize), display.maxY)
            c = CGRect(x: startCrop.minX, y: startCrop.minY, width: x - startCrop.minX, height: y - startCrop.minY)
        case .move:
            let dx = min(max(translation.width, display.minX - startCrop.minX), display.maxX - startCrop.maxX)
            let dy = min(max(translation.height, display.minY - startCrop.minY), display.maxY - startCrop.maxY)
            c = startCrop.offsetBy(dx: dx, dy: dy)
        case .none:
            break
        }

        crop = c
    }

    // MARK: - 数据

    private func load() async {
        if let source {
            image = source
            return
        }
        image = await MediaLoader.fullImage(asset)
    }

    private func save() {
        guard let image else { return }
        guard display != .zero else {
            tip = "找不到可裁剪的区域"
            return
        }

        saving = true
        let normalized = image.normalized()
        let factor = normalized.size.width / display.width
        let pixelRect = CGRect(
            x: (crop.minX - display.minX) * factor * normalized.scale,
            y: (crop.minY - display.minY) * factor * normalized.scale,
            width: crop.width * factor * normalized.scale,
            height: crop.height * factor * normalized.scale
        ).integral

        guard let cg = normalized.cgImage,
              let croppedCG = cg.cropping(to: pixelRect) else {
            saving = false
            tip = "裁剪失败，换个框试试"
            return
        }
        let cropped = UIImage(cgImage: croppedCG,
                              scale: normalized.scale,
                              orientation: .up)

        Task {
            do {
                try await MediaLoader.save(cropped)
                saving = false
                dismiss()
            } catch {
                saving = false
                tip = "保存失败：\(error.localizedDescription)"
            }
        }
    }

    private func fitRect(_ imageSize: CGSize, in bounds: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0,
              bounds.width > 0, bounds.height > 0 else { return .zero }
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

enum CropHandle {
    case none, topLeft, topRight, bottomLeft, bottomRight, move
}
