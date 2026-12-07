import SwiftUI

struct AboutView: View {
    @AppStorage("showFavoritesTab") private var showFavoritesTab = true

    var body: some View {
        List {
            Section("设置") {
                Toggle(isOn: $showFavoritesTab) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("底部显示「收藏」")
                        Text(showFavoritesTab
                             ? "关掉后收藏移到「整理」首页，底栏只留三个"
                             : "已隐藏，收藏从「整理」首页进")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Text("一个只在自己手机上用的照片整理工具。所有处理都在本机完成，不联网、不上传、没有埋点。")
                    .font(.footnote)
                    .lineSpacing(3)
            }

            Section("怎么用") {
                bullet("上滑：标记待删，但不会立刻删除")
                bullet("右滑：保留，跳过")
                bullet("下滑：收藏，同时写入系统「个人收藏」")
                bullet("一轮结束去「待删篮」统一确认，一步到位删除")
            }

            Section("支持的类型") {
                bullet("照片、视频、实况照片、GIF")
                bullet("按月整理、随机抽 50 张")
                bullet("按内容搜索（设备端模型打标签）、按截图/视频/实况/GIF/收藏筛选")
            }

            Section("关于「清理垃圾」") {
                Text("iOS 沙盒决定了第三方 App 碰不到别的 App 的缓存和系统日志，所以真正的「一键清理」在未越狱设备上不存在。这里做的是把相册整理快、删得稳——这才是能省出空间的地方。")
                    .font(.footnote)
                    .lineSpacing(3)
            }

            Section("安全") {
                Text("删除走一次系统事务，删掉的会进「最近删除」，30 天内可恢复。收藏是给系统加星标，不改原图。相册归类只做「加入」，不移动、不删除。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Text("版本")
                    Spacer()
                    Text("2.4.1").foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
        }
        .navigationTitle("说明")
        .navigationBarTitleDisplayMode(.inline)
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