<div align="center">

<img src="docs/screenshots/app-icon.png" width="128" alt="AuraDesk 图标">

# AuraDesk

**把桌面，收进一团光里**

原生 macOS 桌面收纳工具 · Swift 5.9 · AppKit + SwiftUI · macOS 13+ · 零第三方依赖 · 全本地运行

[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-111111?logo=apple)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.9-F05138?logo=swift&logoColor=white)](https://swift.org)
[![License](https://img.shields.io/badge/license-MIT-5B5BD6)](LICENSE)
[![Release](https://img.shields.io/badge/release-v1.0.2-7C5CFF)](dist/AuraDesk-1.0.2-macOS-arm64.dmg)

</div>

AuraDesk 参考 Windows 项目 [sunnyboy5/Dasktop](https://github.com/sunnyboy5/Dasktop) 的桌面整理思路，用原生 Swift / AppKit 从零实现。它在桌面上放置可自由移动、缩放、吸附的收纳盒，把散落的文件、文件夹和应用按用途收进盒子里，让桌面重新变得清爽、安静、有秩序。

> **与 Dasktop 的核心区别**：AuraDesk 采用「引用分组」——收纳盒只保存指向桌面项目的路径引用，**不会移动真实文件**。拖入、拖出、删除收纳盒都不会改变文件位置；只有明确点击右键菜单里的「重命名…」或「移到废纸篓」时，才会改动真实文件。详见[与 Dasktop 的差异](#与-dasktop-的差异)。

![AuraDesk 浅色主题：设置窗口](docs/screenshots/settings-light.png)

## 功能特性

- **桌面收纳盒**：无边框毛玻璃面板，层级位于 Finder 桌面图标之上、普通窗口之下；支持拖动、缩放、屏幕边缘吸附与其他收纳盒边缘吸附。
- **拖入归类**：从访达把桌面文件 / 文件夹直接拖进收纳盒；图标可在盒内排序、跨盒拖动；拖出所有收纳盒只取消引用，不删除文件。
- **引用分组，文件不动**：移除项目、删除收纳盒不会动真实文件；右键菜单提供「在访达中显示」「重命名…」（同步真实文件名）「移到废纸篓」（进系统废纸篓）「从收纳盒中移除」。
- **自动整理桌面**：扫描桌面，按文件类型自动归类为 **文档 / 图片 / 视频 / 音频 / 工程 / 压缩包 / 安装包 / 应用 / 文件夹 / 其他**；Finder 替身（`.app` 别名文件）也会正确归入「应用」；已归类的项目不会重复添加；同分类的新项目会追加进已有的分类盒，新盒自动按网格排布并避开已有收纳盒。
- **外观自定义**：收纳盒与设置窗口可分别设置浅色 / 深色 / 跟随系统；可调背景透明度、圆角、图标大小、文字大小、横向 / 纵向间距、文件名宽度；可隐藏文件名标签，可选完整名称或隐藏扩展名。
- **盒子级选项**：标题在上 / 在下、锁定布局（禁止拖动与缩放）、闲置可见度（100% / 80% / 60% / 40% / 20% / 完全透明）、自动收起（空闲时收成标题条，鼠标悬停展开）。
- **尺寸统一与一键对齐**：右键菜单提供「统一尺寸为 300×300」「以本盒尺寸统一其他盒」「对齐排列所有收纳盒」；拖动右下角缩放时，宽或高接近其他收纳盒会自动吸附到相同尺寸，方便把多个盒子调成统一大小并排齐。
- **桌面集成**：一键隐藏系统桌面图标——不改 Finder 配置、不重启 Finder，而是用可点击穿透的壁纸遮罩盖住桌面图标；桌面左键、右键及右键菜单完全由系统 Finder 原生处理（新建文件夹、显示简介、更改墙纸…、编辑小组件…、使用叠放、排序方式、整理、查看显示选项等），与系统桌面完全一致；退出 AuraDesk 时自动恢复图标。另支持开机自启（SMAppService）、菜单栏常驻入口、首次启动设置引导。
- **原生体验**：双击用默认应用打开项目；右键快捷菜单；「在访达中显示」；从访达拖入时显示插入线并支持拖动自动滚动；桌面文件变化自动刷新图标并清理失效引用。
- **隐私优先**：不联网、不上传任何数据；所有布局与设置仅保存在本机 `~/Library/Application Support/AuraDesk/state.json`。

## 界面预览

| 浅色收纳盒 | 深色收纳盒 |
| --- | --- |
| ![浅色收纳盒](docs/screenshots/boxes-light.png) | ![深色收纳盒](docs/screenshots/boxes-dark.png) |

| 设置窗口 · 浅色 | 设置窗口 · 深色 |
| --- | --- |
| ![浅色设置](docs/screenshots/settings-light.png) | ![深色设置](docs/screenshots/settings-dark.png) |

自动收起后只留一条标题栏：

![自动收起状态](docs/screenshots/box-collapsed.png)

隐藏系统桌面图标后，桌面空白处右键弹出的是 **Finder 原生菜单**（非自定义菜单），左键、右键与系统桌面完全一致：

![隐藏桌面图标后的原生右键菜单](docs/screenshots/desktop-native-menu.jpg)

DMG 安装窗口：打开后将 AuraDesk 拖入「应用程序」即可。

![DMG 安装窗口](docs/screenshots/dmg-install.png)

## 下载安装

### 安装包（Apple Silicon，macOS 13 及以上）

**[下载 AuraDesk-1.0.2-macOS-arm64.dmg](dist/AuraDesk-1.0.2-macOS-arm64.dmg)**（约 2.5 MB）

1. 双击打开 `AuraDesk-1.0.2-macOS-arm64.dmg`。
2. 在安装窗口里把 **AuraDesk** 拖到「应用程序」文件夹。
3. 在「应用程序」中双击打开 AuraDesk。它是菜单栏应用，不会出现在 Dock；启动后菜单栏会出现一个小盒子图标，首次启动会自动创建「我的收纳盒」并打开设置引导。
4. 首次把桌面文件拖进收纳盒或点击「自动整理桌面」时，macOS 会请求访问「桌面文件夹」，请选择允许。如果之前拒绝过，请到 **系统设置 → 隐私与安全性 → 文件与文件夹** 打开 AuraDesk 的开关。
5. 本应用使用 ad-hoc 签名（非 App Store / Developer ID 分发）。从网络下载后如果系统提示无法验证开发者，请在 **系统设置 → 隐私与安全性** 点击「仍要打开」，或右键 `AuraDesk.app` 选择「打开」；也可以在终端执行：

   ```bash
   xattr -dr com.apple.quarantine /Applications/AuraDesk.app
   ```

6. 如需「开机自启」，请先把 `AuraDesk.app` 放进「应用程序」文件夹，再到设置中开启。

> 当前发布包只包含 arm64（Apple Silicon）构建。Intel Mac 可按下方步骤从源码编译。

### 从源码构建

环境要求：macOS 13+、Xcode Command Line Tools（Swift 5.9+）。无需 Xcode 工程，纯 Swift Package Manager。

```bash
cd AuraDesk
swift test                 # 23 项核心逻辑单元测试
./scripts/build_app.sh     # 构建 release 并组装、ad-hoc 签名 dist/AuraDesk.app
./scripts/build_dmg.sh     # 生成带安装窗口布局的 dist/AuraDesk-1.0.2-macOS-arm64.dmg
open dist/AuraDesk.app
```

构建产物位于 `dist/`。如需 Intel 版本，在 Intel Mac 上执行同样命令即可。

## 使用指南

### 收纳盒基础操作

| 操作 | 方式 |
| --- | --- |
| 移动收纳盒 | 拖动标题栏区域；靠近屏幕边缘或其他收纳盒时自动吸附（可在设置关闭或调整阈值） |
| 调整大小 | 拖动右下角斜纹手柄；开启「按网格调整大小」时按完整图标行列吸附，关闭后自由缩放（最小 2 列）；宽或高接近其他收纳盒时自动吸附成相同尺寸 |
| 打开项目 | 默认双击图标；关闭「双击打开项目」后单击图标即用默认应用打开 |
| 拖入项目 | 从访达把文件或文件夹拖进盒子，松开即可归类（盒内显示插入位置） |
| 调整分组 | 盒内拖动可排序；拖到另一个盒子即可跨盒移动；拖到所有盒子之外则取消引用 |
| 打开盒子菜单 | 点击盒子右上角「⋯」；或右键盒子空白处 |
| 管理单个项目 | 右键项目：打开 / 在访达中显示 / 重命名… / 移到废纸篓 / 从收纳盒中移除 |
| 刷新 | 盒子菜单「刷新」：重新读取图标并清理已不存在的引用 |

> 一个项目同时只属于一个收纳盒：把已在其他盒子里的项目拖进新盒子时，会自动从原盒子移走引用。

### 盒子菜单（⋯ 或右键空白处）

- **新建收纳盒**：在主屏左上角附近新建一个 300×300 的收纳盒。
- **自动整理桌面…**：扫描桌面并按类型生成 / 追加分组，确认弹窗会列出各分类数量；只建立引用，不移动文件。
- **刷新**：重新读取图标并清理失效引用。
- **重命名…**：修改收纳盒标题。
- **标题位置**：上方 / 下方。
- **自动收起**：开启后空闲时收成标题条，鼠标悬停时展开；移开后自动收起。
- **锁定布局**：锁定后不能拖动或缩放，防止误操作。
- **闲置可见度**：100% / 80% / 60% / 40% / 20% / 完全透明；鼠标进入时恢复 100%，离开后回到设定值。
- **统一尺寸为 300×300**：所有收纳盒恢复默认尺寸 300×300，保持各自左上角位置不变。
- **以本盒尺寸统一其他盒**：把其他所有收纳盒的宽高改成与当前盒子一致。
- **对齐排列所有收纳盒**：以当前盒所在屏幕为范围，按现有阅读顺序把全部收纳盒排成整齐网格（同一行顶边对齐、同一列左边对齐）。
- **打开设置…**、**删除收纳盒…**（删除只移除引用，不删除真实文件）。

### 菜单栏菜单

点击菜单栏收纳盒图标：

- 新建收纳盒
- 自动整理桌面…
- 显示系统桌面图标（勾选表示当前桌面图标可见；取消勾选会隐藏系统桌面图标）
- 打开设置…（⌘,）
- 退出 AuraDesk（⌘Q）

### 设置窗口

**收纳盒**

- 欢迎引导卡片（首次启动显示）。
- 项目显示：显示项目名称、双击打开项目、文件名样式（完整名称 / 隐藏扩展名）。
- 布局与吸附：按网格调整大小、边缘吸附、吸附距离（8–64 px，默认 16 px）。
- 桌面集成：隐藏系统桌面图标（退出应用自动恢复）、开机自启、自动整理桌面、新建收纳盒。

**外观**

- 主题：设置窗口主题、收纳盒主题（浅色 / 深色 / 跟随系统）。
- 外观参数与默认值：

| 参数 | 范围 | 默认 |
| --- | --- | --- |
| 背景透明度（0% 不透明，100% 完全透明） | 0% – 100% | 70% |
| 圆角 | 0 – 24 px | 14 px |
| 图标大小 | 28 – 96 px | 52 px |
| 文字大小 | 9 – 16 pt | 12 pt |
| 横向间距 | 0 – 32 px | 6 px |
| 纵向间距 | 0 – 32 px | 8 px |
| 文件名宽度 | 56 – 180 px | 84 px |

- 「恢复默认外观」重置以上外观参数（主题与桌面集成设置保持不变）。

**关于**

- 版本信息、核心能力说明与隐私数据说明。

### 自动整理规则

- 扫描 `~/Desktop`，跳过隐藏文件（`.` 开头）；分类时先看扩展名，未命中再按系统 UTI 类型兜底判断。
- 分类顺序与扩展名映射见 `Sources/AuraDeskCore/AutoOrganizer.swift`：
  - **文档**：pdf、doc/docx、xls/xlsx、ppt/pptx、txt、md、rtf、pages/numbers/key、csv/tsv、epub、tex、log、json/xml、yaml/yml
  - **图片**：png、jpg/jpeg、heic/heif、gif、tiff/tif、bmp、webp、svg、psd、ai、sketch、fig、raw/cr2/nef/dng、icns、avif
  - **视频**：mp4、mov、m4v、avi、mkv、webm、flv、wmv、mpg/mpeg、ts
  - **音频**：mp3、wav、m4a、aac、flac、ogg、aiff/aif、wma、mid/midi
  - **工程**：epro/epro2/eprj（嘉立创 EDA）、kicad_pro/kicad_pcb/kicad_sch、schdoc/pcbdoc/prjpcb、f3d/f3z（Fusion 360）、step/stp/iges/igs/stl/3mf/obj/dxf/dwg、gbr/gerber、sldprt/sldasm/ipt/iam/fcstd 等 CAD / 3D / PCB 工程文件
  - **压缩包**：zip、rar、7z、tar、gz、tgz、bz2、xz、zst
  - **安装包**：dmg、pkg、mpkg、iso、img、msi、exe
  - **应用**：`.app` 目录，以及扩展名为 `.app` 的 Finder 替身 / 别名文件
  - **文件夹**：其他目录
  - **其他**：无扩展名或未匹配的文件
- 已被任何收纳盒引用的项目不会重复添加。
- 已有同 `autoCategory` 分类盒时，新项目会追加进去；否则新建以分类命名的盒子，并在主屏按网格排布、避开已有收纳盒。

### 隐藏系统桌面图标

开启后 AuraDesk 会通过 Finder 的 `CreateDesktop` 偏好隐藏系统桌面图标（Finder 会重启一次，属正常现象），此时桌面只显示 AuraDesk 的收纳盒。由于 Finder 隐藏图标后不再接收桌面点击，AuraDesk 会在桌面层放置一个透明交互层：左键点击桌面空白处可激活访达，右键会弹出桌面快捷菜单（新建文件夹、自动整理桌面…、打开「桌面」文件夹、显示系统桌面图标）。关闭该开关或退出 AuraDesk 时会恢复系统桌面图标并自动交还 Finder 桌面。

如果应用异常退出导致桌面图标未恢复，可以：

1. 重新打开 AuraDesk，在设置或菜单栏菜单中关闭「隐藏系统桌面图标」；或
2. 在终端执行：

```bash
defaults write com.apple.finder CreateDesktop -bool true && killall Finder
```

### 数据存储

- 状态文件：`~/Library/Application Support/AuraDesk/state.json`
- 内容：所有设置、收纳盒位置 / 尺寸 / 选项、项目路径引用、隐藏桌面图标前的原始值等。
- 如果状态文件损坏，AuraDesk 会把它备份为同目录下的 `state.invalid.json` 并以默认状态启动，同时写入系统日志，不会静默丢弃原文件。
- 卸载：退出 AuraDesk，将 `AuraDesk.app` 移到废纸篓，并可按需删除 `~/Library/Application Support/AuraDesk` 目录。

## 与 Dasktop 的差异

| 维度 | Dasktop（Windows） | AuraDesk（macOS） |
| --- | --- | --- |
| 技术栈 | Tauri + Vue | 原生 Swift 5.9，AppKit 窗口 / 绘制 + SwiftUI 设置页，零第三方依赖 |
| 文件组织方式 | 桌面 Box 与真实文件夹联动 | **引用分组**：只保存路径引用，不移动、不重命名、不删除真实文件 |
| 跨盘符 / 移动磁盘 | 依赖文件夹 | 仅引用桌面项目；文件被移出桌面后引用失效并自动清理 |
| 收纳盒形态 | 桌面悬浮 Box 容器 | 桌面层悬浮 NSPanel（Finder 桌面图标之上、普通窗口之下），可移动 / 缩放 / 吸附 / 置顶标题 / 自动收起 / 锁定 / 闲置可见度 |
| 桌面图标隐藏 | 系统级隐藏 | Finder `CreateDesktop` 偏好 + 重启 Finder；退出时恢复 |
| 开机恢复 | 支持 | 支持（SMAppService 登录项） |
| 托盘入口 | 系统托盘 | 菜单栏状态项（NSStatusItem） |
| 主题与外观 | 浅色 / 深色 / 跟随系统等 | 收纳盒与设置窗口可分别设置主题；透明度、圆角、图标 / 文字大小、间距、文件名宽度可调 |
| 删除行为 | 可配置 | 删除收纳盒 / 移除项目默认只取消引用；只有「移到废纸篓」和「重命名…」会改动真实文件 |

采用引用分组的原因：macOS 的「桌面」受 TCC 隐私权限与 Finder 管理，直接移动桌面文件容易造成文件丢失、路径失效或权限中断；引用分组既能获得同样的「桌面清爽」体验，又不会破坏用户原有的文件组织。如果你更喜欢 Dasktop 那样的真实文件夹模式，可以在此基础上自行扩展。

## 项目结构

```
AuraDesk/
├── Package.swift                          # Swift Package 配置（macOS 13+，两个 target + 测试）
├── Sources/
│   ├── AuraDeskCore/                      # 纯逻辑库，可单独测试
│   │   ├── Models.swift                   # AppState / BoxModel / BoxItem / AppSettings 与取值范围
│   │   ├── LayoutEngine.swift             # 图标网格布局、网格吸附尺寸、插入位置计算
│   │   ├── ArrangementEngine.swift        # 所有收纳盒一键对齐排列、缩放时的尺寸吸附
│   │   ├── SnapEngine.swift               # 窗口吸附（屏幕边缘与其他收纳盒边缘）
│   │   └── AutoOrganizer.swift            # 桌面扫描与文件类型分类
│   └── AuraDesk/                          # AppKit 应用层
│       ├── AppMain.swift                  # @main 入口
│       ├── AppDelegate.swift              # 生命周期、单实例、自动整理、桌面图标、登录项
│       ├── AppStore.swift                 # 状态持久化与所有数据变更操作
│       ├── BoxPanel.swift                 # 桌面层无边框面板（NSPanel）
│       ├── BoxWindowController.swift      # 单盒窗口控制：位置、主题、收起 / 闲置、弹窗
│       ├── BoxWindowManager.swift         # 多盒窗口生命周期与屏幕变化同步
│       ├── BoxContentView.swift           # 自定义绘制、鼠标交互、拖放、右键菜单
│       ├── BoxRootView.swift              # 毛玻璃底板 + 内容视图
│       ├── SettingsWindowController.swift / SettingsView.swift  # 设置窗口（SwiftUI）
│       ├── StatusBarController.swift      # 菜单栏入口
│       ├── AppActivation.swift            # 菜单栏应用的前台激活辅助
│       ├── DesktopWatcher.swift           # kqueue 监听桌面目录变化（防抖）
│       ├── DesktopWallpaperCoverController.swift # 壁纸遮罩层（点击穿透，保留 Finder 原生桌面交互）与壁纸读取
│       ├── DesktopIconsController.swift   # 旧版 Finder CreateDesktop 偏好的升级迁移
│       ├── LoginItem.swift                # SMAppService 开机自启
│       ├── IconProvider.swift             # 图标缓存
│       └── DragPayload.swift              # 收纳盒内部拖拽载荷
├── Tests/AuraDeskCoreTests/               # 23 项单元测试（布局 / 吸附 / 对齐排列 / 自动整理 / 模型）
├── Resources/                             # Info.plist、AppIcon.icns、图标原图
├── scripts/
│   ├── build_app.sh                       # 一键构建、组装 .app、ad-hoc 签名
│   ├── build_dmg.sh                       # 生成带窗口布局与背景的 DMG
│   └── make_dmg_background.swift          # 绘制 DMG 安装窗口背景
├── docs/screenshots/                      # README 截图与图标
├── dist/                                  # 构建产物（仓库跟踪 DMG 安装包）
├── README.md
├── LICENSE
└── .gitignore
```

核心设计：

- **逻辑与界面分离**：`AuraDeskCore` 不依赖 AppKit 窗口，纯 Swift + CoreGraphics 类型，便于单元测试。
- **单一数据源**：所有变更通过 `AppStore` 的 `@Published state`，落盘做 250ms 防抖，通知 `.auraDeskStateDidChange` 驱动窗口同步。
- **桌面层窗口**：层级从低到高依次为 Finder 桌面图标（`desktopIconWindow`）→ 壁纸遮罩（`+1`，`ignoresMouseEvents = true`，鼠标事件穿透到 Finder 桌面）→ 桌面小组件（`+2`）→ 收纳盒（`+3`）→ 普通应用窗口（`0`）。所有桌面面板使用 `collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]`，不抢占 Dock / 普通窗口层级。
- **坐标系**：模型存储 Cocoa 坐标（左下角原点），适配多分辨率与 Retina。
- **安装镜像**：`scripts/build_dmg.sh` 用 `hdiutil` 生成压缩 DMG，自动写入 Finder 窗口布局、背景图与卷图标。

## 开发与测试

```bash
swift test                                  # 运行 23 项单元测试
swift build -c release                      # 仅编译可执行文件
./scripts/build_app.sh                      # 生成 dist/AuraDesk.app（含签名校验）
./scripts/build_dmg.sh                      # 生成 dist/AuraDesk-1.0.2-macOS-arm64.dmg
```

调试辅助环境变量（仅用于本地测试）：

| 变量 | 作用 |
| --- | --- |
| `AURADESK_STATE_DIR=/tmp/state` | 使用独立的状态目录，不影响正式数据 |
| `AURADESK_SHOW_SETTINGS=1` | 非首次启动时也自动打开设置窗口 |

## 已知限制

- 发布包为 arm64（Apple Silicon）构建，最低 macOS 13；Intel 需要自行从源码编译。
- ad-hoc 签名，非 App Store / Developer ID 分发；跨机器分发时首次打开可能需要在「隐私与安全性」中放行。
- 收纳盒固定在桌面层，不会显示在全屏应用的窗口之上；切换桌面空间（Spaces）时保持可见。
- 「自动整理桌面」的新盒排布基于主屏可见区域，多显示器场景下新盒会出现在主屏。
- 桌面文件被移到其他目录或被删除后，收纳盒中的对应引用会在下次桌面变化时自动清理。
- 隐藏系统桌面图标不会修改 Finder 设置、也不会重启 Finder；桌面左键与右键菜单均由系统 Finder 原生处理。遮罩会读取当前静态图片壁纸；若使用动态 / 航拍壁纸或原壁纸文件已被删除，隐藏期间背景回退显示系统默认桌面画面。
- 隐藏期间系统桌面图标仍保留在壁纸遮罩下方（因此原生右键菜单与点击位置完全对应）；极少数情况下双击空白处若恰好落在隐藏图标的位置，可能触发该图标，建议通过收纳盒访问桌面项目。

## 更新日志

### v1.0.2

- 重做「隐藏系统桌面图标」：移除 Finder `CreateDesktop=false` 与自定义透明交互层 / 自定义 4 项菜单，改为**点击穿透的壁纸遮罩**——系统 Finder 桌面图标窗口保持原生存在，鼠标事件穿透遮罩直接交给 Finder。
- 右键点击桌面空白处现在弹出 **与系统完全一致的原生桌面菜单**（新建文件夹、显示简介、更改墙纸…、编辑小组件…、使用叠放、排序方式、整理、整理方式、查看显示选项、从 iPhone 或 iPad 导入等）；左键点击桌面行为也与系统原生一致。
- 隐藏图标不再重启 Finder；旧版本升级启动时会自动把被改写的 `com.apple.finder CreateDesktop` 恢复为可见。
- 收纳盒层级上移到桌面小组件之上，保持收纳盒与小组件的正常显示和交互。
- 安装包更新至 v1.0.2。

### v1.0.1

- 修复开启「隐藏系统桌面图标」后桌面左键 / 右键失效的问题：新增桌面透明交互层，左键点击桌面空白处会激活访达，右键弹出桌面快捷菜单（新建文件夹 / 自动整理桌面… / 打开「桌面」文件夹 / 显示系统桌面图标），恢复图标后自动交还 Finder。
- 安装包更新至 v1.0.1。

### v1.0.0

- 首个公开版本：桌面收纳盒、拖入归类、自动整理、引用分组。
- 分类识别升级：新增「工程」分类，`.app` 替身 / 别名文件正确归入「应用」，扩展名未命中时用系统 UTI 兜底。
- 新增尺寸统一与一键对齐排列，支持缩放时自动吸附到其他盒子的相同尺寸。
- 背景透明度改为「数值越大越透明」的直观语义，70% 时约 42% 背景不透明度。
- 全新 AuraDesk 品牌、黑曜光环图标与图文安装镜像。

## 致谢与许可

- 灵感来源：[sunnyboy5/Dasktop](https://github.com/sunnyboy5/Dasktop)（Windows 桌面收纳工具）。
- 本项目为独立的原生 Swift 实现，未复用其代码。
- 应用图标由 AI 生成。
- 许可证：[MIT](LICENSE)。