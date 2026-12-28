import AppKit

/// 文件图标缓存：按路径与显示尺寸缓存 NSImage
@MainActor
final class IconProvider {
    static let shared = IconProvider()

    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 600
    }

    func icon(forPath path: String, pointSize: CGFloat) -> NSImage {
        let size = max(16, pointSize)
        let key = "\(path)|\(Int(size.rounded()))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let base = NSWorkspace.shared.icon(forFile: path)
        let image = (base.copy() as? NSImage) ?? base
        image.size = NSSize(width: size, height: size)
        cache.setObject(image, forKey: key)
        return image
    }

    func clearCache() {
        cache.removeAllObjects()
    }
}