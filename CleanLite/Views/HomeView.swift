import SwiftUI

struct HomeView: View {
    @State private var storage = StorageProbe.current()
    @State private var toast: String?

    var body: some View {
        NavigationView {
            List {
                Section {
                    storageCard
                }

                Section("清理") {
                    NavigationLink {
                        PhotoCleanView()
                    } label: {
                        Label("照片与视频", systemImage: "photo.on.rectangle.angled")
                    }

                    NavigationLink {
                        ContactCleanView()
                    } label: {
                        Label("通讯录去重", systemImage: "person.2")
                    }

                    Button {
                        clearCache()
                    } label: {
                        Label("清理本应用缓存", systemImage: "trash")
                    }
                }

                Section("说明") {
                    Text("iOS 的沙盒机制决定了第三方 App 无法读取其他 App 的缓存和系统垃圾。这里做的是系统允许的三件事：相册去重、通讯录合并、清理自己的缓存。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("净空间")
            .onAppear { storage = StorageProbe.current() }
            .alert("完成", isPresented: Binding(
                get: { toast != nil },
                set: { if !$0 { toast = nil } }
            )) {
                Button("好") { toast = nil }
            } message: {
                Text(toast ?? "")
            }
        }
    }

    private var storageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("可用空间")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(Format.bytes(storage.free))
                    .font(.title2.weight(.semibold))
            }

            if storage.total > 0 {
                ProgressView(value: Double(storage.used), total: Double(storage.total))
                    .tint(Color.accentColor)
                HStack {
                    Text("已用 \(Format.bytes(storage.used))")
                    Spacer()
                    Text("总共 \(Format.bytes(storage.total))")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                Text("已用 \(Format.bytes(storage.used))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private func clearCache() {
        let freed = AppCache.clear()
        storage = StorageProbe.current()
        toast = freed > 0 ? "已释放 \(Format.bytes(freed))" : "缓存已经很干净了"
    }
}