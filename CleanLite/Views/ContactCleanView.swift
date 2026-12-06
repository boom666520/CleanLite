import SwiftUI
import Contacts

struct ContactCleanView: View {
    @StateObject private var scanner = ContactScanner()
    @State private var pending: ContactGroup?

    var body: some View {
        NavigationView {
            Group {
                if scanner.isScanning {
                    ProgressView("正在读取通讯录…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if scanner.groups.isEmpty {
                    emptyView
                } else {
                    list
                }
            }
            .navigationTitle("通讯录去重")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(scanner.hasScanned ? "重扫" : "扫描") {
                        Task { await scanner.scan() }
                    }
                    .disabled(scanner.isScanning)
                }
            }
            .alert("出错了", isPresented: Binding(
                get: { scanner.errorText != nil },
                set: { if !$0 { scanner.errorText = nil } }
            )) {
                Button("好") { scanner.errorText = nil }
            } message: {
                Text(scanner.errorText ?? "")
            }
            .confirmationDialog(
                "合并「\(pending?.displayName ?? "")」？",
                isPresented: Binding(
                    get: { pending != nil },
                    set: { if !$0 { pending = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("保留第一条，删除其余", role: .destructive) {
                    if let group = pending { merge(group) }
                }
                Button("取消", role: .cancel) { pending = nil }
            } message: {
                Text("只会删除本机通讯录里的重复条目。")
            }
        }
    }

    private var emptyView: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2.badge.gearshape")
                .font(.system(size: 46))
                .foregroundStyle(.secondary)
            Text(scanner.hasScanned ? "没有发现重复联系人" : "按手机号查找重复的联系人")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button {
                Task { await scanner.scan() }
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

    private var list: some View {
        List {
            Section {
                ForEach(scanner.groups) { group in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(group.displayName)
                                .font(.body)
                            Text("\(group.contacts.count) 条 · \(group.phonePreview)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("合并") { pending = group }
                            .buttonStyle(.bordered)
                    }
                }
            } footer: {
                Text("合并会保留第一条，删除同号码的其他条目。")
            }
        }
        .listStyle(.insetGrouped)
    }

    private func merge(_ group: ContactGroup) {
        guard let first = group.contacts.first else { return }
        let others = Array(group.contacts.dropFirst())
        do {
            try ContactCleaner.delete(keeping: first, removing: others)
        } catch {
            scanner.errorText = "合并失败：\(error.localizedDescription)"
        }
        pending = nil
        Task { await scanner.scan() }
    }
}