# 背书帮手 Apple 原生版（SwiftUI 多平台）

一套 SwiftUI 代码，同时产出 **iPhone / iPad / macOS** 三个平台的 App。

## 功能（与其他三端对齐）

- 导入：TXT / Markdown / Word(.docx) / PDF（PDFKit），自动按章节切分卡片；粘贴文本导入
- 课程库：卡片列表、收藏、全局搜索、卡片详情
- 复习：艾宾浩斯 7 轮复习计划（5min/30min/12h/1d/2d/4d/7d）、记住/忘了
- 首页：等级+XP 进度、今日目标圆环、7 天打卡、成就徽章 6 个
- 功能：番茄钟圆环计时、速记挑战（60 秒记忆→默写对比）、朗读背诵（系统 TTS）、全局搜索
- 特效：极光流动背景 + 沉浸光感粒子（点击迸发/光尘上浮/气态消散），可在设置关闭
- 数据：本地存储（UserDefaults）、备份导出/导入

## 构建方式（无需本地 Mac）

工程通过 **GitHub Actions** 在 macOS 构建机上编译：

1. 本仓库推送到 GitHub（main 分支）
2. Actions 自动触发 `build.yml`：
   - `xcodegen generate` 由 `project.yml` 生成 Xcode 工程
   - 编译 macOS App（免签名 ad-hoc）→ 产出 `beishu-macos-app.zip`（artifact）
   - 编译 iOS 模拟器包 → 产出 `beishu-ios-simulator-app.zip`（artifact）
3. 在 Actions 页面 Run 详情底部下载 artifact

macOS 包解压后直接把 `BeishuBangshou-macOS.app` 拖进「应用程序」即可运行（首次右键→打开绕过 Gatekeeper）。
iOS 真机安装需要苹果开发者签名（免费账号 7 天有效，付费账号可正式分发），此阶段仅验证模拟器构建。

## 目录结构

```
Sources/          Swift 源码（8 个文件，双平台共用）
  BeishuApp.swift   App 入口 + 根导航（iOS TabView / macOS 侧边栏）
  Models.swift      数据模型 + Store（等级/打卡/成就/备份）
  Parser.swift      文本解析 + 零依赖 DOCX 解析（zip+inflate+<w:t>）
  Effects.swift     极光背景、粒子系统、玻璃卡片、渐变按钮
  HomeView.swift    首页
  LibraryView.swift 课程库 + 文件导入 + 卡片详情
  Features.swift    复习/番茄钟/速记/朗读/搜索/TTS
  SettingsView.swift 设置
Assets.xcassets   图标（1024 单尺寸）+ AccentColor
project.yml       XcodeGen 工程定义（iOS 16 / macOS 13 两个 target）
.github/workflows/build.yml  云端构建流水线
```

Bundle ID：`cn.cjl.beishubangshou.ios` / `cn.cjl.beishubangshou.mac`（与安卓端 cn.cjl 前缀一致）
