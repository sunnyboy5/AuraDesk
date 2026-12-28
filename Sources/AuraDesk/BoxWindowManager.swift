import AppKit
import AuraDeskCore

/// 负责把数据模型同步成桌面上的收纳盒窗口
@MainActor
final class BoxWindowManager {
    let store: AppStore
    private(set) var controllers: [UUID: BoxWindowController] = [:]
    var onRequestOpenSettings: (() -> Void)?
    var onRequestAutoOrganize: (() -> Void)?

    private var stateObserver: NSObjectProtocol?
    private var screenObserver: NSObjectProtocol?

    init(store: AppStore) {
        self.store = store
        stateObserver = NotificationCenter.default.addObserver(
            forName: .auraDeskStateDidChange, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.syncWindows() }
        }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.redrawAll() }
        }
        syncWindows()
    }

    deinit {
        if let stateObserver = stateObserver {
            NotificationCenter.default.removeObserver(stateObserver)
        }
        if let screenObserver = screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    func syncWindows() {
        let boxes = store.state.boxes
        let currentIDs = Set(boxes.map { $0.id })

        let removedIDs = controllers.keys.filter { !currentIDs.contains($0) }
        for id in removedIDs {
            if let controller = controllers.removeValue(forKey: id) {
                controller.teardown()
            }
        }

        for box in boxes {
            if let controller = controllers[box.id] {
                controller.applyModel(box: box, settings: store.state.settings)
            } else {
                let controller = BoxWindowController(store: store, box: box)
                controller.manager = self
                controllers[box.id] = controller
            }
        }
    }

    func panelFrames(excluding id: UUID) -> [CGRect] {
        controllers.values
            .filter { $0.boxID != id }
            .map { $0.panel.frame }
    }

    func redrawAll() {
        for controller in controllers.values {
            controller.content.needsDisplay = true
        }
    }

    // MARK: - 尺寸统一与对齐排列

    /// 把所有收纳盒统一为 300×300（referenceID 为 nil）或以某个收纳盒的尺寸为准。
    /// 缩放时保持各盒左上角位置不变。
    func unifyAllBoxSizes(toReference referenceID: UUID?) {
        let boxes = store.state.boxes
        guard !boxes.isEmpty else { return }
        var target = CGSize(
            width: BoxLayoutConstants.defaultBoxWidth,
            height: BoxLayoutConstants.defaultBoxHeight
        )
        if let referenceID = referenceID, let ref = boxes.first(where: { $0.id == referenceID }) {
            target = CGSize(width: CGFloat(ref.width), height: CGFloat(ref.height))
        }
        store.updateAllBoxes { list in
            for index in list.indices {
                let old = list[index]
                let newWidth = Double(target.width)
                let newHeight = Double(target.height)
                guard old.width != newWidth || old.height != newHeight else { continue }
                let top = old.y + old.height
                list[index].width = newWidth
                list[index].height = newHeight
                list[index].y = top - newHeight
            }
        }
    }

    /// 以某个收纳盒所在屏幕为范围，把所有收纳盒按当前大致阅读顺序排列成整齐网格。
    func arrangeAllBoxes(referenceID: UUID?) {
        let boxes = store.state.boxes
        guard !boxes.isEmpty else { return }
        let ref = boxes.first(where: { $0.id == referenceID }) ?? boxes[0]
        let refCenter = CGPoint(x: ref.x + ref.width / 2, y: ref.y + ref.height / 2)
        let screen = NSScreen.screens.first { $0.frame.contains(refCenter) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

        let inputs = boxes.map { BoxArrangementInput(id: $0.id, frame: $0.frame) }
        let frames = BoxArrangementEngine.arrange(boxes: inputs, visibleFrame: visible)
        store.updateAllBoxes { list in
            for index in list.indices {
                guard let frame = frames[list[index].id] else { continue }
                list[index].x = Double(frame.minX)
                list[index].y = Double(frame.minY)
            }
        }
    }
}