import Foundation

/// 监听桌面目录变化（文件新增、删除、重命名等）
final class DesktopWatcher {
    private let path: String
    private let onChange: () -> Void
    private let queue = DispatchQueue(label: "com.sunnyboy5.auradesk.desktop-watcher")
    private var source: DispatchSourceFileSystemObject?
    private var debounceWork: DispatchWorkItem?

    init(path: String, onChange: @escaping () -> Void) {
        self.path = path
        self.onChange = onChange
    }

    func start() {
        guard source == nil else { return }
        let descriptor = open(path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .delete, .rename, .attrib, .extend],
            queue: queue
        )
        src.setEventHandler { [weak self] in
            self?.scheduleNotify()
        }
        src.setCancelHandler {
            close(descriptor)
        }
        source = src
        src.resume()
    }

    private func scheduleNotify() {
        debounceWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            DispatchQueue.main.async { self.onChange() }
        }
        debounceWork = work
        queue.asyncAfter(deadline: .now() + 0.45, execute: work)
    }

    func stop() {
        debounceWork?.cancel()
        debounceWork = nil
        source?.cancel()
        source = nil
    }

    deinit {
        debounceWork?.cancel()
        source?.cancel()
    }
}