import AppKit
import QuartzCore
import AuraDeskCore

/// 收纳盒窗口的根视图：底层是毛玻璃，上层是负责绘制与交互的画布
@MainActor
final class BoxRootView: NSView {
    let blurView = NSVisualEffectView()
    let content: BoxContentView

    init(store: AppStore, box: BoxModel, settings: AppSettings) {
        content = BoxContentView(store: store, box: box, settings: settings)
        super.init(frame: .zero)
        wantsLayer = true
        blurView.blendingMode = .behindWindow
        blurView.state = .active
        blurView.material = .popover
        blurView.wantsLayer = true
        blurView.layer?.masksToBounds = true
        blurView.layer?.cornerCurve = .continuous
        addSubview(blurView)
        addSubview(content)
        content.autoresizingMask = [.width, .height]
        blurView.autoresizingMask = [.width, .height]
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        blurView.frame = bounds
        content.frame = bounds
    }

    func updateBlur(isDark: Bool, radius: CGFloat, opacity: CGFloat) {
        let material: NSVisualEffectView.Material = isDark ? .hudWindow : .popover
        if blurView.material != material {
            blurView.material = material
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if abs(blurView.alphaValue - opacity) > 0.001 {
            blurView.alphaValue = opacity
        }
        if let layer = blurView.layer, abs(layer.cornerRadius - radius) > 0.01 {
            layer.cornerRadius = radius
        }
        CATransaction.commit()
    }
}