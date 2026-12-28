import Foundation
import AppKit
import Combine
import AuraDeskCore

extension Notification.Name {
    static let auraDeskStateDidChange = Notification.Name("AuraDeskStateDidChange")
}

/// 应用状态的唯一数据源：负责持久化、增删收纳盒与项目引用，并通知界面刷新
@MainActor
final class AppStore: ObservableObject {

    @Published private(set) var state: AppState
    let isFirstLaunch: Bool
    let stateFileURL: URL

    private var saveTask: Task<Void, Never>?

    init() {
        let fm = FileManager.default
        let env = ProcessInfo.processInfo.environment
        let support: URL
        if let override = env["AURADESK_STATE_DIR"], !override.isEmpty {
            // 调试/测试时可用于隔离状态文件，不影响正式数据
            support = URL(fileURLWithPath: override, isDirectory: true)
        } else {
            support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)
                .first!
                .appendingPathComponent("AuraDesk", isDirectory: true)
        }
        try? fm.createDirectory(at: support, withIntermediateDirectories: true)
        let fileURL = support.appendingPathComponent("state.json")
        stateFileURL = fileURL

        do {
            let data = try Data(contentsOf: fileURL)
            var loaded = try JSONDecoder().decode(AppState.self, from: data)
            loaded.settings.sanitize()
            state = loaded
            isFirstLaunch = false
        } catch {
            if fm.fileExists(atPath: fileURL.path) {
                NSLog("AuraDesk: 读取状态文件失败，已使用默认状态：\(error)")
                let backup = support.appendingPathComponent("state.invalid.json")
                try? fm.removeItem(at: backup)
                try? fm.copyItem(at: fileURL, to: backup)
            }
            state = AppState()
            isFirstLaunch = true
        }

        // 开机自启开关以系统实际状态为准
        let systemEnabled = LoginItem.isEnabled
        if state.settings.launchAtLogin != systemEnabled {
            state.settings.launchAtLogin = systemEnabled
        }
    }

    // MARK: - 基础变更与通知

    @discardableResult
    private func mutateState(_ block: (inout AppState) -> Void) -> Bool {
        let old = state
        block(&state)
        guard state != old else { return false }
        notifyAndSave()
        return true
    }

    private func notifyAndSave() {
        NotificationCenter.default.post(name: .auraDeskStateDidChange, object: self)
        scheduleSave()
    }

    func updateSettings(_ block: (inout AppSettings) -> Void) {
        let old = state
        block(&state.settings)
        state.settings.sanitize()
        guard state != old else { return }
        notifyAndSave()
    }

    func setDesktopIconsOriginalValue(_ value: Bool?) {
        mutateState { $0.desktopIconsOriginalValue = value }
    }

    // MARK: - 收纳盒

    func box(with id: UUID) -> BoxModel? {
        state.boxes.first { $0.id == id }
    }

    func uniqueTitle(base: String) -> String {
        let existing = Set(state.boxes.map { $0.title })
        if !existing.contains(base) { return base }
        var n = 2
        while existing.contains("\(base) \(n)") { n += 1 }
        return "\(base) \(n)"
    }

    func nextBoxOrigin(size: CGSize) -> CGPoint {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let vf = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let baseX = vf.minX + 72
        let topY = vf.maxY - 72
        let step: CGFloat = 32
        for i in 0..<24 {
            let col = i % 6
            let row = i / 6
            let candidate = CGPoint(x: baseX + CGFloat(col) * step, y: topY - size.height - CGFloat(row) * step)
            let occupied = state.boxes.contains { b in
                abs(b.x - Double(candidate.x)) < 20 && abs(b.y - Double(candidate.y)) < 20
            }
            if !occupied { return candidate }
        }
        return CGPoint(x: baseX, y: topY - size.height)
    }

    @discardableResult
    func addBox(
        title: String? = nil,
        autoCategory: String? = nil,
        position: CGPoint? = nil,
        size: CGSize? = nil
    ) -> UUID {
        let boxSize = size ?? CGSize(width: BoxLayoutConstants.defaultBoxWidth, height: BoxLayoutConstants.defaultBoxHeight)
        let origin = position ?? nextBoxOrigin(size: boxSize)
        let finalTitle = uniqueTitle(base: title ?? "新建收纳盒")
        let box = BoxModel(
            title: finalTitle,
            x: Double(origin.x),
            y: Double(origin.y),
            width: Double(boxSize.width),
            height: Double(boxSize.height),
            autoCategory: autoCategory
        )
        mutateState { $0.boxes.append(box) }
        return box.id
    }

    func deleteBox(_ id: UUID) {
        mutateState { $0.boxes.removeAll { $0.id == id } }
    }

    func updateBox(_ id: UUID, _ block: (inout BoxModel) -> Void) {
        guard let index = state.boxes.firstIndex(where: { $0.id == id }) else { return }
        let old = state
        block(&state.boxes[index])
        guard state != old else { return }
        notifyAndSave()
    }

    /// 一次性修改所有收纳盒（统一尺寸、对齐排列等批量操作只触发一次保存与刷新）
    func updateAllBoxes(_ block: (inout [BoxModel]) -> Void) {
        mutateState { state in
            block(&state.boxes)
        }
    }

    func setBoxFrame(_ id: UUID, x: Double, y: Double, width: Double, height: Double) {
        guard let index = state.boxes.firstIndex(where: { $0.id == id }) else { return }
        let old = state
        state.boxes[index].x = x
        state.boxes[index].y = y
        state.boxes[index].width = width
        state.boxes[index].height = height
        guard state != old else { return }
        notifyAndSave()
    }

    // MARK: - 项目引用（只记录分组，不移动真实文件）

    func addItems(_ paths: [String], to boxID: UUID, at index: Int? = nil) {
        let normalized = Self.normalizedPaths(paths)
        guard !normalized.isEmpty else { return }
        let pathSet = Set(normalized)
        mutateState { s in
            // 同一个项目只保留在一个收纳盒里
            for bi in s.boxes.indices where s.boxes[bi].id != boxID {
                s.boxes[bi].items.removeAll { pathSet.contains($0.path) }
            }
            guard let ti = s.boxes.firstIndex(where: { $0.id == boxID }) else { return }
            var existing = Set(s.boxes[ti].items.map { $0.path })
            var toInsert: [BoxItem] = []
            for p in normalized where !existing.contains(p) {
                existing.insert(p)
                toInsert.append(BoxItem(path: p))
            }
            guard !toInsert.isEmpty else { return }
            if let idx = index {
                let pos = max(0, min(idx, s.boxes[ti].items.count))
                s.boxes[ti].items.insert(contentsOf: toInsert, at: pos)
            } else {
                s.boxes[ti].items.append(contentsOf: toInsert)
            }
        }
    }

    /// 将项目从一个收纳盒移动到另一个收纳盒，或在同一个收纳盒内重排
    func moveItems(from sourceBoxID: UUID, paths: [String], to targetBoxID: UUID, at index: Int) {
        let pathSet = Set(paths)
        guard !pathSet.isEmpty else { return }
        mutateState { s in
            guard let si = s.boxes.firstIndex(where: { $0.id == sourceBoxID }) else { return }
            var removedIndices: [Int] = []
            var moving: [BoxItem] = []
            for (i, item) in s.boxes[si].items.enumerated() where pathSet.contains(item.path) {
                removedIndices.append(i)
                moving.append(item)
            }
            guard !moving.isEmpty else { return }

            if sourceBoxID == targetBoxID {
                let countBefore = removedIndices.filter { $0 < index }.count
                s.boxes[si].items.removeAll { pathSet.contains($0.path) }
                let adjusted = max(0, min(index - countBefore, s.boxes[si].items.count))
                s.boxes[si].items.insert(contentsOf: moving, at: adjusted)
                return
            }

            guard let ti = s.boxes.firstIndex(where: { $0.id == targetBoxID }) else { return }
            // 从源收纳盒移除
            s.boxes[si].items.removeAll { pathSet.contains($0.path) }
            // 从其他收纳盒中清理重复引用
            for bi in s.boxes.indices where bi != ti && bi != si {
                s.boxes[bi].items.removeAll { pathSet.contains($0.path) }
            }
            let targetExisting = Set(s.boxes[ti].items.map { $0.path })
            let fresh = moving.filter { !targetExisting.contains($0.path) }
            guard !fresh.isEmpty else { return }
            let pos = max(0, min(index, s.boxes[ti].items.count))
            s.boxes[ti].items.insert(contentsOf: fresh, at: pos)
        }
    }

    func removeItems(_ paths: [String], from boxID: UUID) {
        let pathSet = Set(paths)
        mutateState { s in
            guard let i = s.boxes.firstIndex(where: { $0.id == boxID }) else { return }
            s.boxes[i].items.removeAll { pathSet.contains($0.path) }
        }
    }

    func removeItemsEverywhere(_ paths: [String]) {
        let pathSet = Set(paths)
        mutateState { s in
            for bi in s.boxes.indices {
                s.boxes[bi].items.removeAll { pathSet.contains($0.path) }
            }
        }
    }

    func replacePath(old: String, new: String) {
        mutateState { s in
            for bi in s.boxes.indices {
                for ii in s.boxes[bi].items.indices where s.boxes[bi].items[ii].path == old {
                    s.boxes[bi].items[ii].path = new
                }
            }
        }
    }

    /// 清理磁盘上已经不存在的引用。仅在能确认桌面目录可读时执行，避免权限不足时误删。
    func pruneMissingReferences(requireReadableDesktop: Bool = true) {
        let fm = FileManager.default
        if requireReadableDesktop {
            let desktopPath = fm.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true).path
            guard (try? fm.contentsOfDirectory(atPath: desktopPath)) != nil else { return }
        }
        mutateState { s in
            for bi in s.boxes.indices {
                s.boxes[bi].items.removeAll { item in
                    if fm.fileExists(atPath: item.path) { return false }
                    let parent = (item.path as NSString).deletingLastPathComponent
                    return fm.isReadableFile(atPath: parent)
                }
            }
        }
    }

    private static func normalizedPaths(_ paths: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for p in paths {
            let path = URL(fileURLWithPath: p).standardizedFileURL.path
            if !path.isEmpty && !seen.contains(path) {
                seen.insert(path)
                result.append(path)
            }
        }
        return result
    }

    // MARK: - 持久化

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: stateFileURL, options: .atomic)
    }
}