import SwiftUI

struct AboutView: View {
    var body: some View {
        NavigationView {
            List {
                Section {
                    row("版本", "1.0.0")
                    row("包名", "com.cleanlite.app")
                    row("网络", "不联网，全程本地处理")
                }

                Section("能做什么") {
                    bullet("按大小找出相册里的大文件")
                    bullet("筛选截图")
                    bullet("按感知哈希查找重复照片")
                    bullet("按手机号合并重复联系人")
                    bullet("清理本应用的缓存目录")
                }

                Section("为什么清不了「系统垃圾」") {
                    Text("iOS 给每个 App 划了独立沙盒，第三方程序拿不到其他 App 的缓存、日志和系统临时文件。所以真正的「一键清理」在未越狱的 iPhone 上不存在，市面上的清理类 App 做的也是相册、通讯录和自身缓存这几件事。")
                        .font(.footnote)
                        .lineSpacing(3)
                }

                Section("免责") {
                    Text("个人自用工具，无任何联网与埋点。删除操作会走系统相册的「最近删除」，30 天内可恢复；通讯录合并不可撤销，请先备份。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("关于")
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
        .font(.subheadline)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.accentColor)
                .font(.footnote)
                .padding(.top, 2)
            Text(text).font(.subheadline)
        }
    }
}