# 净空间（CleanLite）

一个个人自用的 iOS 清理小工具，SwiftUI 编写，不联网、不上传、无埋点。
产出物是一个可以用 AltStore 侧载的 `.ipa`。

## 它能做和不能做的事

| 能做 | 做不到 |
| --- | --- |
| 按大小列出相册大文件、一键删除 | 清理其他 App 的缓存 |
| 筛选截图 | 清理系统日志、系统垃圾 |
| 感知哈希查重复照片 | 后台常驻自动清理 |
| 按手机号合并重复联系人 | 任何越权访问系统目录 |
| 清理本 App 自己的缓存 | — |

原因很简单：iOS 沙盒。第三方 App 只能碰自己的容器和自己的相册/通讯录授权数据。
所谓「一键清理」在未越狱设备上不存在，所有正规清理类 App 做的都是上表左边这几件事。

## 目录结构

```
CleanLite/
├── project.yml                    # XcodeGen 工程描述
├── .github/workflows/build-ipa.yml # 云端打包成未签名 ipa
└── CleanLite/
    ├── Info.plist
    ├── App/           入口 + TabView
    ├── Models/        AssetInfo / ScanSnapshot
    ├── Services/      存储探测、相册扫描、缩略图、删除、通讯录
    ├── Views/         首页 / 照片清理 / 通讯录 / 关于
    └── Resources/     Assets.xcassets
```

## 路线 A：有 Mac（最快）

```bash
brew install xcodegen
cd CleanLite
xcodegen generate
open CleanLite.xcodeproj
```

Xcode 里选你的 iPhone，Signing 填自己的 Apple ID，直接 Run 就能装到手机，不需要 ipa。

要出 ipa 给 AltStore：

```bash
xcodebuild -project CleanLite.xcodeproj -scheme CleanLite \
  -configuration Release -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build

mkdir -p Payload
cp -R build/Build/Products/Release-iphoneos/CleanLite.app Payload/
zip -r CleanLite.ipa Payload
```

## 路线 B：没有 Mac，用 GitHub Actions

1. 把整个 `CleanLite` 目录推到自己的 GitHub 仓库（public 或 private 都行）。
2. 仓库 → Actions → `Build unsigned IPA` → Run workflow。
3. 跑完在 Artifacts 里下载 `CleanLite-ipa`，解压得到 `CleanLite.ipa`。
4. 每次 push 到 main 也会自动构建。

免费账号每月有 2000 分钟额度，iOS 构建一次约 5–8 分钟。

## 路线 C：AltStore 侧载

前置：Windows 上装 **AltServer**（依赖 iTunes 和 iCloud 桌面版）+ 手机装 **AltStore**。

1. 电脑跑 AltServer，托盘图标 → Install AltStore → 选你的设备，输入 Apple ID。
2. 手机上信任描述文件：设置 → 通用 → VPN与设备管理。
3. 打开开发者模式：设置 → 隐私与安全性 → 开发者模式 → 打开 → 重启 → 确认。
   （这个开关要先被 AltStore 装过一次 App 才会出现）
4. 把 `CleanLite.ipa` 传到手机（AirDrop / 文件 App / 微信文件传输）。
5. AltStore → My Apps → 左上角 **+** → 选 ipa，AltStore 会用自己的证书重新签名后安装。
6. 之后每 7 天在 AltStore 里点 Refresh 续签（免费账号限制），或让 AltServer 在同一 Wi-Fi 下自动续。

免费 Apple ID 的限制：同时最多 3 个自签 App、单个证书 7 天、App 数量受设备限制。
付费开发者账号（$99/年）可延长到 1 年。

## 已知注意点

- `PHAssetResource` 没有公开的 `fileSize`，代码里用 KVC 读取原始文件大小。个人自用没问题，但这条属于私有接口，上架 App Store 会被拒。若要上架，把 `PhotoScanner.byteSize(of:)` 换成用 `PHAssetResourceManager` 累加字节数。
- 删除照片会弹系统确认框，这是系统的强制流程，绕不过去。
- 删除的照片进「最近删除」，30 天内可恢复；通讯录合并不进回收站，先备份。
- App 图标位留空了，塞一张 1024×1024 PNG 到 `Resources/Assets.xcassets/AppIcon.appiconset/` 即可。
- 代码是我按 iOS 16 SDK 手写的，没有在真机编译过。第一次 Xcode 打开如果报错，八成是小的类型推断问题，把报错发我，我直接改。