# 净空间（CleanLite）v2

一个个人自用的 iOS 照片整理工具，SwiftUI 编写，不联网、不上传、无埋点。
产出物是一个可以用 AltStore 侧载的 `.ipa`。

## 核心玩法：滑卡片

| 手势 | 含义 | 效果 |
| --- | --- | --- |
| 上滑 | 待删 | 记进「待删篮」，不立刻删 |
| 右滑 | 保留 | 跳过，什么也不做 |
| 下滑 | 收藏 | 打上系统星标，写入「个人收藏」 |

一轮结束后进「待删篮」统一确认，一次事务删除全部标记项。
删掉的会进系统「最近删除」，30 天内可恢复。

## 功能

- 按月整理：按月分组，挑一个月开始划
- 随机 50 张：全库随机抽，适合日常清理
- 排序：照片 / 视频 / 实况照片 / GIF 全支持，卡片上带类型角标
- 归类：这一轮收藏的，一键加进指定相册（不存在就新建）
- 本机搜索：Vision 设备端分类器给照片打标签，索引存在沙盒里；也支持按 截图 / 视频 / 实况 / GIF / 收藏 直接筛
- 待删篮：跨会话保存（UserDefaults），关掉 App 也还在

## 做不到的

iOS 沙盒决定了第三方 App 碰不到别的 App 的缓存和系统日志，所以「一键清理垃圾」在未越狱设备上不存在。
这个 App 的定位是把相册整理得足够快、删得足够稳——那才是真正能腾出空间的地方。

## 目录结构

```
CleanLite/
├── project.yml                        # XcodeGen 工程描述
├── .github/workflows/build-ipa.yml    # 云端打包成未签名 ipa
└── CleanLite/
    ├── Info.plist
    ├── App/           入口 + TabView
    ├── Models/        MediaItem / MonthBucket
    ├── Services/
    │   ├── PhotoLibrary.swift      读取、删除、收藏、加相册
    │   ├── SwipeSession.swift      滑卡状态机
    │   ├── DeletionBasket.swift    待删篮持久化
    │   ├── ThumbnailLoader.swift   缩略图
    │   └── VisionTagger.swift      设备端打标签 + 检索
    ├── Views/
    │   ├── HomeView.swift          入口
    │   ├── MonthListView.swift     按月列表
    │   ├── SwipeDeckView.swift     卡片堆 + 手势 + 结算
    │   ├── BasketView.swift        待删篮
    │   ├── SearchView.swift        搜索
    │   └── AboutView.swift
    └── Resources/     Assets.xcassets
```

## 构建

有 Mac：

```bash
brew install xcodegen
cd CleanLite && xcodegen generate && open CleanLite.xcodeproj
```

没 Mac：推到 GitHub，Actions 里跑 `Build unsigned IPA`，Artifacts 下载 ipa，用 AltStore 装。

打包脚本自己也能跑：

```bash
xcodebuild -project CleanLite.xcodeproj -scheme CleanLite \
  -configuration Release -sdk iphoneos \
  -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
mkdir -p Payload && cp -R build/Build/Products/Release-iphoneos/CleanLite.app Payload/
zip -r CleanLite.ipa Payload
```

## 已知边界

- GIF 在卡片上显示的是静帧（带 GIF 角标），不做逐帧播放
- 内容搜索的标签来自系统 Vision 分类器，主要覆盖物体/场景，识别不了「谁是谁」这类人物身份
- 索引默认只做最近 600 张，多了会慢；可以改 `VisionTagger.buildIndex(limit:)`
- 按内容搜索需要先手动建一次索引，之后索引存在沙盒里可复用