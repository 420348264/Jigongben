# 记工本 · Jigongben

给工地班组用的每日工时记录 App。一台手机、点几下，就能记清楚谁哪天上了班、谁休息、各干了几个小时，月底直接看工日汇总。

同一套数据，四种形态：

| 形态 | 说明 | 最低系统 | 目录 |
|---|---|---|---|
| **网页版** | 单个 HTML 文件，手机浏览器打开即用，可「添加到主屏幕」 | 任意现代浏览器 | `web/` |
| **SwiftUI 版** | 全新 Liquid Glass 界面，完整玻璃材质与形变动效 | iOS 26 | `swiftui/` |
| **原生版** | Objective-C + UIKit，无 WebView，老机型友好 | iOS 15 | `native/` |
| **壳版** | WKWebView 套同一个网页，拿到原生导出/分享能力 | iOS 15 | `hybrid/` |

---

## 功能

- **记工**：每天每人可记「半天 / 一天 / 休息 / 自定义小时数」，默认一天算 9 小时；姓名后可写**备注**（在哪干活、上午下午分别在哪），卡片下方直接显示
- **备注**：存在 `notes` 字段（`{"日期":{"工人id":"文本"}}`），独立于工时值，不破坏四端工时编码；有备注的日历格右上角有蓝点，日历底部按日期列出本月备注，点格子看当天工时 + 备注全文
- **自动锁定**：当天记录默认锁定，需手动解锁才能改；锁定按钮为胶囊，锁定态中性灰、解锁态品牌蓝（不用红绿，来回切换太扎眼）；全部工人记完、切到其他页、切换日期、切后台、闲置 90 秒都会自动上锁
- **汇总**：标题后可切换月份，一次只汇一个月；按人统计当月工日，可设日薪自动算工资；点某人一行展开该月日历；右上角胶囊按钮可导出当月汇总图片（长图，自动适配人数）或复制为文字
- **日历**：整月网格，上班格标「一天」或小时数，休息格标「休息」，今天有描边
- **明细 / 设置**：标题后可切换月份，只列出该月记录；设置页可导出到 iCloud / 文件、从文件恢复、从剪贴板恢复

## 视觉设计（SwiftUI 版）

按要求完全采用 iOS 26/27 的 **Liquid Glass** 材质，不使用任何 `.ultraThinMaterial` 手搓毛玻璃——那在 26+ 上会和系统材质打架。

| 位置 | 用的 API |
|---|---|
| 所有卡片 | `.glassEffect(.regular, in: .rect(cornerRadius:))` |
| 多个卡片分组 | `GlassEffectContainer(spacing:)`，保证玻璃之间能互相采样 |
| 圆形按钮 | `.buttonStyle(.glass)` |
| 选中态 | `.glassEffect(.regular.tint(color), ...)` 染色 |
| 标签栏 | 系统 `TabView`，配 `.tabBarMinimizeBehavior(.onScrollDown)` 随滚动收起 |
| 自定义小时 | 系统 alert（iOS 26 起自带玻璃材质）+ 数字输入框 |

关键一点：**玻璃必须有东西可以折射**。所以每页底层铺了 `AuroraBackground`——四团大半径模糊光斑（蓝、浅蓝、绿、橙），玻璃层浮在上面才有厚度和色彩流动感。纯白底上放玻璃只会得到一片灰。

配色沿用 App 图标：蓝色主调 `#2664EB`，绿色表示上班/完成，橙色表示休息。

## 目录结构

```
.
├── web/index.html              网页版（单文件，无依赖）
├── swiftui/                    SwiftUI 版（Liquid Glass）
│   ├── Sources/
│   │   ├── JigongbenApp.swift  @main + TabView
│   │   ├── Store.swift         数据层（与网页版同一套 JSON）
│   │   ├── Theme.swift         配色、光斑背景、玻璃卡片修饰器
│   │   ├── EntryView.swift     记工页（每行四个胶囊，点一下即记）
│   │   ├── SummaryView.swift   汇总页 + 出勤日历
│   │   ├── ListView.swift      明细页
│   │   └── SettingsView.swift  设置 / 备份恢复
│   ├── Resources/Info.plist
│   └── build.sh
├── native/                     Obj-C + UIKit 版
│   ├── src/
│   │   ├── JGStore.h/m         数据层
│   │   ├── JGUI.h/m            配色与控件工厂
│   │   ├── JGEntryVC.h/m       记工页
│   │   ├── JGSummaryVC.h/m     汇总页 + 日历网格
│   │   ├── JGListVC.h/m        明细页
│   │   ├── JGSettingsVC.h/m    设置页 + 备份恢复
│   │   └── JGTabBarController
│   ├── Resources/{Info.plist, AppIcon/}
│   └── build.sh
├── hybrid/                     WKWebView 壳版
│   ├── src/  www/  Resources/  build.sh
└── .github/workflows/build.yml 两个 macOS runner 分别编译
```

## 构建

### GitHub Actions（推荐，不用 Mac）

推到 `main` 或手动触发 `Build IPA`：

单个 `构建三个版本` job 跑在 `macos-26`（Xcode 26，iOS 26 SDK），51 秒一次编完三个包：

| 产物 | 版本 | 最低系统 |
|---|---|---|
| `Jigongben-unsigned.ipa` | Obj-C + UIKit 原生版 | iOS 15 |
| `Gongji-unsigned.ipa` | WKWebView 壳版 | iOS 15 |
| `JigongbenSwift-unsigned.ipa` | SwiftUI + Liquid Glass 版 | iOS 26 |

> 早先拆成 `macos-15` / `macos-26` 两个 job，结果 `macos-15` 排队 15 分钟拿不到 runner，
> 被 GitHub 直接 cancel。三个版本编译总耗时不到 1 分钟，合并成一个 job 只需排队一次。

产物在 Actions 运行页的 Artifacts 里。打 `v*` tag 会自动发 Release，三个 IPA 直接可下载。

### 本地 macOS

```bash
bash native/build.sh     # Obj-C + UIKit
bash hybrid/build.sh     # WKWebView 壳版
bash swiftui/build.sh    # SwiftUI + Liquid Glass（需 Xcode 26+）
```

### 本地 Linux 交叉编译

只有 Obj-C 能走这条路，Swift 不行（Linux 没有 iOS 的 Swift 工具链）：

```bash
SDK=/path/to/iPhoneOS16.5.sdk bash native/build.sh
```

需要 clang 18 + `ld64.lld`，target `arm64-apple-ios16.0`，`-Wl,-platform_version -Wl,ios,16.0,16.5`。

## 数据格式

四个版本共用同一份结构，备份文件可以任意互导：

```jsonc
{
  "workers": [{ "id": "w1", "name": "王辰光", "rate": 300 }],
  "days": {
    "2026-12-03": { "w1": 1 },          // 一天
    "2026-12-02": { "w1": 0.5 },        // 半天
    "2026-12-01": { "w1": { "r": 1 } }, // 休息
    "2026-11-30": { "w1": { "h": 6 } }  // 6 小时
  },
  "hpd": 9                              // 一天算几小时
}
```

记录按「日期 → 工人」两级存放，查某人某天是 `days[日][人]`。
工日 = `小时数 ÷ hpd`。

## 备份机制

| 版本 | 数据主存储 | 自动备份 | 手动导出 |
|---|---|---|---|
| SwiftUI | `UserDefaults["gongshi_v1"]` | 每次改动写 `Documents/记工本备份.json` | 分享备份文件到 iCloud / 文件 |
| UIKit | `Documents/jigongben.json` | 每次改动写 `Documents/记工本备份.json` | 分享备份文件到 iCloud / AirDrop |
| 壳版 | WKWebView `localStorage` | 每次改动经 JS 桥写同一个备份文件 | 分享备份文件 |
| 网页版 | 浏览器 `localStorage` | 无 | 复制一串文字存备忘录 |

三个 App 版都开了 `UIFileSharingEnabled`，「文件」App → 我的 iPhone → 记工本 里能直接看到 `记工本备份.json`，iCloud 备份会一并带上。启动顺序是：先读主存储，读不到再读备份文件 —— 所以哪怕主数据被清掉，备份文件也能把记录捞回来。

## 踩坑：自签名 App 里的文件选择器

SwiftUI 的 `.fileImporter` 在自签名安装的 App 里**点了文件没有反应**。原因是它底层调用
`UIDocumentPickerViewController(forOpeningContentTypes:asCopy:)` 时 `asCopy` 传的是 `false`
（open 模式），而自签名环境只认 import（拷贝）模式。

所以本项目的「从文件恢复」直接用 UIKit 的 picker：

```swift
UIDocumentPickerViewController(forOpeningContentTypes: [.json, .plainText], asCopy: true)
```

同样受影响的还有「别的 App 分享文件进来」（`onOpenURL` / `application:openURL:options:`）：
文件不在自己沙盒内、又没拿到安全域授权，读出来是空的。要解决得先
`startAccessingSecurityScopedResource` 再拷到 `tmp/`。本项目不接收外部分享，没做这块。

参考 [huami1314/FileImportFix](https://github.com/huami1314/FileImportFix) —— 它用 Theos 插件
从系统层 hook 掉 `asCopy`，让一行代码都不用改的 App 也能正常选文件。

## 许可

MIT
