import SwiftUI
import Photos
import UIKit

struct PhotoCleanView: View {
    @StateObject private var scanner = PhotoScanner()
    @State private var filter: PhotoFilter = .large
    @State private var selection = Set<String>()
    @State private var isDeleting = false
    @State private var errorText: String?
    @State private var showConfirm = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

    var body: some View {
        NavigationView {
            Group {
                if scanner.isScanning {
                    scanningView
                } else if let snapshot = scanner.snapshot {
                    content(snapshot)
                } else {
                    emptyView
                }
            }
            .navigationTitle("照片清理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(scanner.snapshot == nil ? "扫描" : "重扫") {
                        Task { await rescan() }
                    }
                    .disabled(scanner.isScanning)
                }
            }
            .onChange(of: filter) { newValue in
                selection = defaultSelection(for: newValue)
            }
            .alert("出错了", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("好") { errorText = nil }
            } message: {
                Text(errorText ?? "")
            }
            .confirmationDialog(
                "删除所选 \(selection.count) 项？",
                isPresented: $showConfirm,
                titleVisibility: .visible
            ) {
                Button("删除", role: .destructive) {
                    Task { await deleteSelected() }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("照片会进入系统「最近删除」，30 天内可恢复。")
            }
        }
    }

    // MARK: - 子视图

    private var scanningView: some View {
        VStack(spacing: 18) {
            ProgressView(value: scanner.progress)
                .progressViewStyle(.linear)
                .padding(.horizontal, 48)
            Text(scanner.statusText)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyView: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.stack")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("扫描相册，找出重复照片、截图和大文件")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Button {
                Task { await rescan() }
            } label: {
                Text("开始扫描")
                    .font(.headline)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 12)
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func content(_ snapshot: ScanSnapshot) -> some View {
        VStack(spacing: 0) {
            Picker("模式", selection: $filter) {
                ForEach(PhotoFilter.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.top, 8)

            summaryBar(snapshot)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(items(snapshot)) { info in
                        cell(info)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 90)
            }
        }
        .safeAreaInset(edge: .bottom) {
            bottomBar
        }
    }

    private func summaryBar(_ snapshot: ScanSnapshot) -> some View {
        HStack {
            Text(summaryText(snapshot))
            Spacer()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private var bottomBar: some View {
        HStack {
            Text(selection.isEmpty ? "未选择" : "已选 \(selection.count) 项 · \(selectionSizeText)")
                .font(.subheadline)
            Spacer()
            Button {
                showConfirm = true
            } label: {
                if isDeleting {
                    ProgressView()
                } else {
                    Text("删除").bold()
                }
            }
            .disabled(selection.isEmpty || isDeleting)
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(.regularMaterial)
    }

    private func cell(_ info: AssetInfo) -> some View {
        let selected = selection.contains(info.id)

        return Button {
            if selected {
                selection.remove(info.id)
            } else {
                selection.insert(info.id)
            }
        } label: {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    AssetThumbnail(assetID: info.id)
                }
                .overlay(alignment: .topTrailing) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(selected ? Color.accentColor : .white)
                        .shadow(radius: 2)
                        .padding(5)
                }
                .overlay(alignment: .bottomLeading) {
                    Text(badgeText(info))
                        .font(.system(size: 9, weight: .medium))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(.black.opacity(0.45))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                        .padding(4)
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 逻辑

    private func items(_ snapshot: ScanSnapshot) -> [AssetInfo] {
        switch filter {
        case .large:
            return snapshot.largeFiles
        case .screenshot:
            return snapshot.screenshots
        case .duplicate:
            return snapshot.duplicateGroups.flatMap { $0 }
        }
    }

    private func summaryText(_ snapshot: ScanSnapshot) -> String {
        switch filter {
        case .large:
            return "共 \(snapshot.largeFiles.count) 个大文件（≥1MB）"
        case .screenshot:
            return "共 \(snapshot.screenshots.count) 张截图"
        case .duplicate:
            let count = snapshot.duplicateGroups.flatMap { $0 }.count
            return "\(snapshot.duplicateGroups.count) 组疑似重复，共 \(count) 张，已默认勾选多余项"
        }
    }

    private func badgeText(_ info: AssetInfo) -> String {
        if info.isVideo && info.byteSize == 0 {
            return durationText(info.duration)
        }
        if info.byteSize > 0 {
            return Format.bytes(info.byteSize)
        }
        return info.isVideo ? durationText(info.duration) : "\(info.pixelWidth)×\(info.pixelHeight)"
    }

    private func durationText(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let m = total / 60
        let s = total % 60
        return String(format: "%d:%02d", m, s)
    }

    private var selectionSizeText: String {
        guard let snapshot = scanner.snapshot else { return "0 KB" }
        let total = items(snapshot)
            .filter { selection.contains($0.id) }
            .reduce(Int64(0)) { $0 + $1.byteSize }
        return Format.bytes(total)
    }

    private func defaultSelection(for mode: PhotoFilter) -> Set<String> {
        guard mode == .duplicate, let snapshot = scanner.snapshot else { return [] }
        var result = Set<String>()
        for group in snapshot.duplicateGroups {
            for info in group.dropFirst() {
                result.insert(info.id)
            }
        }
        return result
    }

    private func rescan() async {
        await scanner.scan()
        selection = defaultSelection(for: filter)
    }

    private func deleteSelected() async {
        guard !selection.isEmpty else { return }
        isDeleting = true
        defer { isDeleting = false }

        do {
            try await PhotoDeleter.delete(ids: Array(selection))
            await scanner.scan()
            selection = defaultSelection(for: filter)
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct AssetThumbnail: View {
    let assetID: String
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.secondary.opacity(0.12)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .contentShape(Rectangle())
        .task(id: assetID) {
            guard let asset = ThumbnailLoader.asset(id: assetID) else { return }
            image = await ThumbnailLoader.load(asset)
        }
    }
}