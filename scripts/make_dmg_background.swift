#!/usr/bin/env swift
import AppKit
import CoreGraphics

// 生成 DMG 安装窗口背景图（660×420 pt，@2x 1320×840 px）
let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "background.png"
let W: CGFloat = 660
let H: CGFloat = 420

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: 1320, pixelsHigh: 840,
    bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0
)!
rep.size = NSSize(width: W, height: H)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

// 底色：深空黑曜渐变
let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: [color(247, 249, 254), color(228, 233, 251), color(214, 224, 248)] as CFArray,
                    locations: [0, 0.55, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: W / 2, y: H), end: CGPoint(x: W / 2, y: 0), options: [])

// 极光光晕：左上靛紫、右下青蓝
func glow(center: CGPoint, radius: CGFloat, c: CGColor, alpha: CGFloat) {
    let comps = c.components!
    let c0 = CGColor(red: comps[0], green: comps[1], blue: comps[2], alpha: alpha)
    let c1 = CGColor(red: comps[0], green: comps[1], blue: comps[2], alpha: 0)
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c0, c1] as CFArray, locations: [0, 1])!
    ctx.saveGState()
    ctx.setBlendMode(.normal)
    ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    ctx.restoreGState()
}
glow(center: CGPoint(x: 540, y: 330), radius: 300, c: color(139, 112, 255), alpha: 0.20)
glow(center: CGPoint(x: 110, y: 70), radius: 260, c: color(76, 178, 255), alpha: 0.20)
glow(center: CGPoint(x: 335, y: 205), radius: 200, c: color(255, 255, 255), alpha: 0.65)

// 细微星点
var seed: UInt64 = 20261228
func rand() -> CGFloat {
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return CGFloat((seed >> 33) & 0xFFFF) / 65535
}
ctx.saveGState()
for _ in 0..<90 {
    let x = rand() * W
    let y = rand() * H
    let r = 0.4 + rand() * 1.0
    ctx.setFillColor(color(92, 104, 194, 0.05 + rand() * 0.10))
    ctx.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
}
ctx.restoreGState()

// 顶部品牌
let titleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 34, weight: .semibold),
    .foregroundColor: NSColor(red: 0.055, green: 0.07, blue: 0.16, alpha: 1),
    .kern: 0.2
]
NSAttributedString(string: "AuraDesk", attributes: titleAttrs)
    .draw(at: NSPoint(x: 40, y: 352))

let subAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 13.5, weight: .medium),
    .foregroundColor: NSColor(red: 0.29, green: 0.32, blue: 0.45, alpha: 1)
]
NSAttributedString(string: "把桌面，收进一团光里", attributes: subAttrs)
    .draw(at: NSPoint(x: 42, y: 325))

let verAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .medium),
    .foregroundColor: NSColor(red: 0.42, green: 0.45, blue: 0.58, alpha: 1)
]
let ver = NSAttributedString(string: "v1.0.0  ·  macOS 13+", attributes: verAttrs)
ver.draw(at: NSPoint(x: W - ver.size().width - 40, y: H - 34))

// 中央引导箭头（位于左侧 App 与右侧 Applications 之间）
let arrowY: CGFloat = 196
let startX: CGFloat = 246
let endX: CGFloat = 414
ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 10, color: color(92, 92, 230, 0.35))
let arrowColor = color(76, 80, 205, 0.92)
ctx.setStrokeColor(arrowColor)
ctx.setFillColor(arrowColor)
ctx.setLineWidth(2.2)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.move(to: CGPoint(x: startX, y: arrowY))
ctx.addLine(to: CGPoint(x: endX - 16, y: arrowY))
ctx.strokePath()
ctx.move(to: CGPoint(x: endX - 20, y: arrowY + 10))
ctx.addLine(to: CGPoint(x: endX, y: arrowY))
ctx.addLine(to: CGPoint(x: endX - 20, y: arrowY - 10))
ctx.strokePath()
// 箭头上的流动光点
for (i, x) in [startX + 36, startX + 74, startX + 112].enumerated() {
    ctx.setFillColor(color(76, 80, 205, 0.35 + CGFloat(i) * 0.20))
    ctx.fillEllipse(in: CGRect(x: x, y: arrowY - 2.2, width: 4.4, height: 4.4))
}
ctx.restoreGState()

// 底部提示
let hint = "将 AuraDesk 拖入「应用程序」文件夹即可安装"
let hintAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 13, weight: .medium),
    .foregroundColor: NSColor(red: 0.17, green: 0.20, blue: 0.34, alpha: 0.92)
]
let hintStr = NSAttributedString(string: hint, attributes: hintAttrs)
hintStr.draw(at: NSPoint(x: (W - hintStr.size().width) / 2, y: 46))

// 细描边
ctx.setStrokeColor(color(70, 82, 150, 0.12))
ctx.setLineWidth(1)
let borderRect = CGRect(x: 1, y: 1, width: W - 2, height: H - 2)
ctx.stroke(borderRect)

NSGraphicsContext.restoreGraphicsState()

let pngData = rep.representation(using: .png, properties: [:])!
try pngData.write(to: URL(fileURLWithPath: outputPath))
print("wrote \(outputPath) (\(rep.pixelsWide)×\(rep.pixelsHigh))")