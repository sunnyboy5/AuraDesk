import SwiftUI
import AppKit
import AuraDeskCore

struct SettingsActions {
    var setHideDesktopIcons: (Bool) -> Bool
    var setLaunchAtLogin: (Bool) -> Bool
    var runAutoOrganize: () -> Void
    var addBox: () -> Void
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case boxes
    case appearance
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .boxes: return "收纳盒"
        case .appearance: return "外观"
        case .about: return "关于"
        }
    }

    var icon: String {
        switch self {
        case .boxes: return "square.grid.2x2"
        case .appearance: return "paintbrush"
        case .about: return "info.circle"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var store: AppStore
    let actions: SettingsActions

    @State private var tab: SettingsTab = .boxes
    @State private var errorMessage: String?

    private var appIcon: NSImage {
        NSApp.applicationIconImage
            ?? NSImage(systemSymbolName: "shippingbox", accessibilityDescription: nil)
            ?? NSImage()
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            content
        }
        .frame(width: 660, height: 620)
        .background(Color(nsColor: .windowBackgroundColor))
        .alert("提示", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("好", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - 侧边栏

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: appIcon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("AuraDesk")
                        .font(.system(size: 14, weight: .semibold))
                    Text("把桌面，收进一团光里")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 42)
            .padding(.horizontal, 16)

            VStack(spacing: 4) {
                ForEach(SettingsTab.allCases) { item in
                    sidebarButton(item)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 24)

            Spacer()

            VStack(alignment: .leading, spacing: 2) {
                Text("v1.0.2")
                Text("原生 Swift · AppKit")
            }
            .font(.system(size: 10))
            .foregroundStyle(.tertiary)
            .padding(16)
        }
        .frame(width: 176)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.6))
    }

    private func sidebarButton(_ item: SettingsTab) -> some View {
        Button {
            tab = item
        } label: {
            HStack(spacing: 8) {
                Image(systemName: item.icon)
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 16)
                Text(item.title)
                    .font(.system(size: 13, weight: .medium))
                Spacer()
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 10)
            .foregroundStyle(tab == item ? Color.accentColor : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(tab == item ? Color.accentColor.opacity(0.15) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 右侧内容

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch tab {
                case .boxes:
                    boxesTab
                case .appearance:
                    appearanceTab
                case .about:
                    aboutTab
                }
            }
            .padding(EdgeInsets(top: 40, leading: 24, bottom: 28, trailing: 24))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func pageHeader(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 21, weight: .bold))
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 收纳盒页

    private var boxesTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            pageHeader("收纳盒", "调整收纳盒内项目的显示、布局吸附与桌面集成")

            if store.isFirstLaunch {
                welcomeCard
            }

            SettingsSection(title: "项目显示") {
                ToggleRow(
                    title: "显示项目名称",
                    subtitle: "在图标下方显示文件名标签",
                    isOn: bind(\.showItemLabels)
                )
                SettingsDivider()
                ToggleRow(
                    title: "双击打开项目",
                    subtitle: "关闭后单击图标即可用默认应用打开",
                    isOn: bind(\.doubleClickOpenItems)
                )
                SettingsDivider()
                SegmentedRow(
                    title: "文件名样式",
                    subtitle: "只影响收纳盒里的标签显示，不会修改真实文件名",
                    selection: bind(\.nameDisplayMode),
                    options: [(.full, "完整名称"), (.hideExtension, "隐藏扩展名")]
                )
            }

            SettingsSection(title: "布局与吸附") {
                ToggleRow(
                    title: "按网格调整大小",
                    subtitle: "拖动收纳盒右下角时按完整图标行列吸附",
                    isOn: bind(\.boxResizeGridEnabled)
                )
                SettingsDivider()
                ToggleRow(
                    title: "边缘吸附",
                    subtitle: "靠近屏幕边缘或其他收纳盒时自动贴齐",
                    isOn: bind(\.snapToEdges)
                )
                SettingsDivider()
                SliderRow(
                    title: "吸附距离",
                    subtitle: "数值越大，拖动时越容易吸附边缘",
                    value: bind(\.snapThreshold),
                    range: SettingLimits.snapThreshold,
                    format: { "\(Int($0.rounded())) px" }
                )
                .disabled(!store.state.settings.snapToEdges)
                .opacity(store.state.settings.snapToEdges ? 1 : 0.45)
            }

            SettingsSection(title: "桌面集成") {
                ToggleRow(
                    title: "隐藏系统桌面图标",
                    subtitle: "只保留 AuraDesk 的整理视图；退出应用时自动恢复系统桌面图标",
                    isOn: hideIconsBinding
                )
                SettingsDivider()
                ToggleRow(
                    title: "开机自启",
                    subtitle: "登录 macOS 后自动启动，并恢复上次整理好的收纳盒布局",
                    isOn: loginBinding
                )
                SettingsDivider()
                ActionRow(
                    title: "自动整理桌面",
                    subtitle: "按文件类型创建收纳盒并归类尚未分组的桌面项目，只建立分组引用，不移动文件",
                    buttonTitle: "立即整理"
                ) {
                    actions.runAutoOrganize()
                }
                SettingsDivider()
                ActionRow(
                    title: "新建收纳盒",
                    subtitle: "在桌面新建一个空的收纳盒，可随时拖动摆放",
                    buttonTitle: "新建"
                ) {
                    actions.addBox()
                }
            }

            Text("收纳盒只记录文件分组关系，不会移动、重命名或删除桌面上的文件。删除收纳盒也不会删除真实文件。")
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var welcomeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(Color.accentColor)
                Text("欢迎使用 AuraDesk")
                    .font(.system(size: 13, weight: .semibold))
            }
            Text("AuraDesk 已在菜单栏运行。把桌面文件拖进桌面上的收纳盒就能归类；拖动标题栏移动盒子，拖动右下角调整大小，点击右上角 ⋯ 可重命名、自动收起或删除。文件会留在原来的位置。")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.accentColor.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.25), lineWidth: 1)
        )
    }

    // MARK: - 外观页

    private var appearanceTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            pageHeader("外观", "调整收纳盒的主题、尺寸与间距，修改即时生效")

            SettingsSection(title: "主题") {
                SegmentedRow(
                    title: "收纳盒主题",
                    subtitle: "只影响桌面上的收纳盒窗口",
                    selection: bind(\.boxTheme),
                    options: [(.light, "浅色"), (.system, "跟随系统"), (.dark, "深色")]
                )
                SettingsDivider()
                SegmentedRow(
                    title: "设置窗口主题",
                    subtitle: "只影响当前设置窗口",
                    selection: bind(\.settingsTheme),
                    options: [(.light, "浅色"), (.system, "跟随系统"), (.dark, "深色")]
                )
            }

            SettingsSection(title: "外观参数") {
                SliderRow(
                    title: "背景透明度",
                    subtitle: "数值越大越透明，100% 时仅保留图标与文字",
                    value: bind(\.boxBackgroundOpacity),
                    range: SettingLimits.boxBackgroundOpacity,
                    format: { "\(Int($0.rounded()))%" }
                )
                SettingsDivider()
                SliderRow(
                    title: "圆角大小",
                    subtitle: "收纳盒面板与背景的圆角半径",
                    value: bind(\.boxCornerRadius),
                    range: SettingLimits.boxCornerRadius,
                    format: { "\(Int($0.rounded())) px" }
                )
                SettingsDivider()
                SliderRow(
                    title: "图标大小",
                    subtitle: "收纳盒内项目图标的显示尺寸",
                    value: bind(\.boxIconSize),
                    range: SettingLimits.boxIconSize,
                    format: { "\(Int($0.rounded())) px" }
                )
                SettingsDivider()
                SliderRow(
                    title: "文字大小",
                    subtitle: "文件名标签的字号",
                    value: bind(\.boxLabelTextSize),
                    range: SettingLimits.boxLabelTextSize,
                    format: { formatPoint($0) }
                )
                SettingsDivider()
                SliderRow(
                    title: "横向间距",
                    subtitle: "图标列之间的水平距离",
                    value: bind(\.boxIconGapX),
                    range: SettingLimits.boxIconGapX,
                    format: { "\(Int($0.rounded())) px" }
                )
                SettingsDivider()
                SliderRow(
                    title: "纵向间距",
                    subtitle: "图标行之间的垂直距离",
                    value: bind(\.boxIconGapY),
                    range: SettingLimits.boxIconGapY,
                    format: { "\(Int($0.rounded())) px" }
                )
                SettingsDivider()
                SliderRow(
                    title: "文件名宽度",
                    subtitle: "控制标签可显示的最大宽度，超长名称会中间截断",
                    value: bind(\.boxFilenameWidth),
                    range: SettingLimits.boxFilenameWidth,
                    format: { "\(Int($0.rounded())) px" }
                )
            }

            HStack {
                Spacer()
                Button("恢复默认外观") {
                    store.updateSettings { $0.resetAppearance() }
                }
            }
            .padding(.top, 2)
        }
    }

    // MARK: - 关于页

    private var aboutTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            pageHeader("关于", "AuraDesk 桌面收纳盒")

            VStack(spacing: 10) {
                Image(nsImage: appIcon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 76, height: 76)
                Text("AuraDesk")
                    .font(.system(size: 22, weight: .bold))
                Text("把桌面，收进一团光里")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Text("版本 1.0.2 · 原生 Swift / AppKit")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)

            SettingsSection(title: "核心能力") {
                AboutBulletRow(title: "桌面分组", text: "可移动、可缩放的收纳盒，把桌面项目按用途归类")
                SettingsDivider()
                AboutBulletRow(title: "快速收纳", text: "从访达拖入即可归类；也可以把一个盒子里的项目拖到另一个盒子")
                SettingsDivider()
                AboutBulletRow(title: "原生体验", text: "双击用默认应用打开，右键菜单可在访达中显示、重命名或移到废纸篓")
                SettingsDivider()
                AboutBulletRow(title: "桌面更清爽", text: "可隐藏系统桌面图标，关闭或退出时自动恢复；不影响任何文件")
                SettingsDivider()
                AboutBulletRow(title: "外观可调", text: "浅色 / 深色主题、透明度、圆角、图标与文字大小、间距自由调整")
                SettingsDivider()
                AboutBulletRow(title: "开机恢复", text: "登录后自动还原上次整理好的收纳盒位置和大小")
            }

            SettingsSection(title: "隐私与数据") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("AuraDesk 完全在本机运行，不联网、不上传任何数据。")
                    Text("布局与设置仅保存在 ~/Library/Application Support/AuraDesk/state.json。")
                    Text("收纳盒只保存桌面项目的引用：移除项目、删除收纳盒都不会移动或删除真实文件。")
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - 绑定

    private func bind<T>(_ keyPath: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(
            get: { self.store.state.settings[keyPath: keyPath] },
            set: { newValue in
                self.store.updateSettings { $0[keyPath: keyPath] = newValue }
            }
        )
    }

    private var hideIconsBinding: Binding<Bool> {
        Binding(
            get: { store.state.settings.hideDesktopIcons },
            set: { newValue in
                if !actions.setHideDesktopIcons(newValue) {
                    errorMessage = "无法修改系统桌面图标显示。请确认系统允许 AuraDesk 修改 Finder 设置后重试。"
                }
            }
        )
    }

    private var loginBinding: Binding<Bool> {
        Binding(
            get: { store.state.settings.launchAtLogin },
            set: { newValue in
                if !actions.setLaunchAtLogin(newValue) {
                    errorMessage = newValue
                        ? "开启开机自启失败。请先把 AuraDesk.app 拖到「应用程序」文件夹后再试。"
                        : "关闭开机自启失败，请稍后重试。"
                }
            }
        )
    }

    private func formatPoint(_ value: Double) -> String {
        if value.rounded() == value {
            return "\(Int(value)) pt"
        }
        return String(format: "%.1f pt", value)
    }
}

// MARK: - 通用设置组件

struct SettingsSection<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            VStack(spacing: 0) {
                content
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
            )
        }
    }
}

struct SettingsDivider: View {
    var body: some View {
        Divider().padding(.leading, 14)
    }
}

struct ToggleRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}

struct SliderRow: View {
    let title: String
    let subtitle: String
    @Binding var value: Double
    let range: SliderRange
    let format: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13))
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Text(format(value))
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range.min...range.max, step: range.step)
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

struct SegmentedRow<Value: Hashable>: View {
    let title: String
    let subtitle: String
    @Binding var selection: Value
    let options: [(value: Value, label: String)]

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Picker("", selection: $selection) {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    Text(option.label).tag(option.value)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 222)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}

struct ActionRow: View {
    let title: String
    let subtitle: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13))
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button(buttonTitle, action: action)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}

struct AboutBulletRow: View {
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Circle()
                .fill(Color.accentColor)
                .frame(width: 5, height: 5)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 12.5, weight: .medium))
                Text(text)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}