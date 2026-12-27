// LaunchGrid 图标生成器
// 用法:
//   makeicon <输出.png> [--variant a|b] [--preview <预览.png>]
//
// 设计要点:
//   - 1024 画布，主体 824 的超椭圆（近似 macOS 连续圆角），下方带柔和投影
//   - 3×3 网格圆角方块 = 启动台
//   - 中心方块略微放大并抬起，作为视觉焦点

import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let S: CGFloat = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: a)
}

func white(_ a: CGFloat) -> CGColor { CGColor(srgbRed: 1, green: 1, blue: 1, alpha: a) }
func black(_ a: CGFloat) -> CGColor { CGColor(srgbRed: 0, green: 0, blue: 0, alpha: a) }

/// 连续圆角矩形：直边 + 超椭圆圆角（n>2 时圆角两端曲率为 0，与直边平滑衔接）。
/// macOS 图标的圆角观感就来自这种"曲率连续"，普通圆角矩形会显得生硬。
func continuousRect(_ rect: CGRect, radius: CGFloat, n: CGFloat = 2.7, steps: Int = 40) -> CGPath {
    let p = CGMutablePath()
    let x0 = rect.minX, x1 = rect.maxX, y0 = rect.minY, y1 = rect.maxY
    let e = 2 / n

    func corner(_ cx: CGFloat, _ cy: CGFloat, _ startAngle: CGFloat) {
        for i in 1...steps {
            let t = startAngle + CGFloat(i) / CGFloat(steps) * (.pi / 2)
            let ct = cos(t), st = sin(t)
            p.addLine(to: CGPoint(x: cx + radius * copysign(pow(abs(ct), e), ct),
                                  y: cy + radius * copysign(pow(abs(st), e), st)))
        }
    }

    p.move(to: CGPoint(x: x0 + radius, y: y0))
    p.addLine(to: CGPoint(x: x1 - radius, y: y0))
    corner(x1 - radius, y0 + radius, -.pi / 2)
    p.addLine(to: CGPoint(x: x1, y: y1 - radius))
    corner(x1 - radius, y1 - radius, 0)
    p.addLine(to: CGPoint(x: x0 + radius, y: y1))
    corner(x0 + radius, y1 - radius, .pi / 2)
    p.addLine(to: CGPoint(x: x0, y: y0 + radius))
    corner(x0 + radius, y0 + radius, .pi)
    p.closeSubpath()
    return p
}

let extend: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

func linear(_ ctx: CGContext, _ colors: [CGColor], _ locations: [CGFloat], from: CGPoint, to: CGPoint) {
    guard let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locations) else { return }
    ctx.drawLinearGradient(g, start: from, end: to, options: extend)
}

func radial(_ ctx: CGContext, _ colors: [CGColor], _ locations: [CGFloat], center: CGPoint, radius: CGFloat) {
    guard let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locations) else { return }
    ctx.drawRadialGradient(g, startCenter: center, startRadius: 0,
                           endCenter: center, endRadius: radius, options: extend)
}

/// 画一个带投影、渐变、顶部高光、底部暗部和玻璃描边的圆角方块。
func tile(_ ctx: CGContext, rect: CGRect, top: CGColor, bottom: CGColor,
          radiusRatio: CGFloat = 0.27, shadowAlpha: CGFloat = 0.30, lift: CGFloat = 10,
          rimAlpha: CGFloat = 0.55, sheen: CGFloat = 0.28, shade: CGFloat = 0.12) {
    let r = rect.width * radiusRatio
    let path = continuousRect(rect, radius: r, n: 2.6)

    // 投影 + 主体渐变
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -lift), blur: lift * 1.9,
                  color: black(shadowAlpha))
    ctx.addPath(path)
    ctx.clip()
    linear(ctx, [top, bottom], [0, 1],
           from: CGPoint(x: rect.midX, y: rect.maxY),
           to: CGPoint(x: rect.midX, y: rect.minY))
    ctx.restoreGState()

    // 内部光影
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    linear(ctx, [white(sheen), white(0)], [0, 1],
           from: CGPoint(x: rect.midX, y: rect.maxY),
           to: CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.05))
    linear(ctx, [black(0), black(shade)], [0, 1],
           from: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.45),
           to: CGPoint(x: rect.midX, y: rect.minY))
    if rimAlpha > 0 {
        ctx.setLineWidth(max(3, rect.width * 0.022))
        ctx.addPath(path)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        linear(ctx, [white(rimAlpha), white(rimAlpha * 0.15)], [0, 1],
               from: CGPoint(x: rect.midX, y: rect.maxY),
               to: CGPoint(x: rect.midX, y: rect.minY))
    }
    ctx.restoreGState()
}

func renderIcon(variant: String) -> CGImage {
    let ctx = CGContext(data: nil, width: Int(S), height: Int(S),
                        bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)

    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = continuousRect(body, radius: 824 * 0.232, n: 2.8)

    // 投影
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: black(0.42))
    ctx.addPath(bodyPath)
    ctx.setFillColor(black(1))
    ctx.fillPath()
    ctx.restoreGState()

    // 背景
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    if variant == "b" {
        linear(ctx, [c(0x2B3366), c(0x171B3C), c(0x0A0C20)], [0, 0.55, 1],
               from: CGPoint(x: body.minX, y: body.maxY),
               to: CGPoint(x: body.maxX, y: body.minY))
        radial(ctx, [c(0x4C6FFF, 0.46), c(0x4C6FFF, 0)], [0, 1],
               center: CGPoint(x: body.minX + 180, y: body.maxY - 150), radius: 640)
        radial(ctx, [c(0xB14DFF, 0.32), c(0xB14DFF, 0)], [0, 1],
               center: CGPoint(x: body.maxX - 150, y: body.minY + 160), radius: 560)
    } else {
        linear(ctx, [c(0x4C86FF), c(0x6A48FF), c(0x29196E)], [0, 0.52, 1],
               from: CGPoint(x: body.minX, y: body.maxY),
               to: CGPoint(x: body.maxX, y: body.minY))
        radial(ctx, [white(0.26), white(0)], [0, 1],
               center: CGPoint(x: body.minX + 170, y: body.maxY - 130), radius: 640)
        radial(ctx, [c(0xFF4FD8, 0.34), c(0xFF4FD8, 0)], [0, 1],
               center: CGPoint(x: body.maxX - 140, y: body.minY + 150), radius: 600)
    }
    // 暗角
    radial(ctx, [black(0), black(0.24)], [0.55, 1],
           center: CGPoint(x: body.midX, y: body.midY), radius: 620)
    // 顶部整体光泽
    linear(ctx, [white(0.14), white(0)], [0, 1],
           from: CGPoint(x: body.midX, y: body.maxY),
           to: CGPoint(x: body.midX, y: body.midY + 60))
    ctx.restoreGState()

    // 主体边缘高光
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    ctx.setLineWidth(8)
    ctx.addPath(bodyPath)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    linear(ctx, [white(0.55), white(0.06)], [0, 1],
           from: CGPoint(x: body.midX, y: body.maxY),
           to: CGPoint(x: body.midX, y: body.minY))
    ctx.restoreGState()

    // 3×3 网格
    let span: CGFloat = 548
    let size: CGFloat = 152
    let gap = (span - size * 3) / 2
    let x0 = S / 2 - span / 2
    let yTop = S / 2 + span / 2

    // 彩色方块：(上, 下) 双色渐变
    let palette: [[(UInt32, UInt32)]] = [
        [(0xFF7B7B, 0xEF4139), (0xFFB340, 0xFF8A00), (0xFFE24D, 0xFFC200)],
        [(0x4FE58C, 0x15B256), (0xFFFFFF, 0xD9E2FF), (0x5CCBFF, 0x1B8DFF)],
        [(0x9C9EFF, 0x5B5CF6), (0xDD8CFF, 0xA947F8), (0xFF7CB2, 0xFF3A7C)]
    ]

    let colorful = (variant == "b" || variant == "c")

    for row in 0..<3 {
        for col in 0..<3 {
            var rect = CGRect(x: x0 + CGFloat(col) * (size + gap),
                              y: yTop - size - CGFloat(row) * (size + gap),
                              width: size, height: size)
            let isCenter = (row == 1 && col == 1)

            if isCenter {
                rect = rect.insetBy(dx: -size * 0.045, dy: -size * 0.045)
                if colorful {
                    tile(ctx, rect: rect, top: white(1.0), bottom: c(0xDDE6FF, 0.95),
                         shadowAlpha: 0.46, lift: 16, rimAlpha: 0.8, sheen: 0.55, shade: 0.06)
                } else {
                    tile(ctx, rect: rect, top: c(0xFFEA7A), bottom: c(0xFF970A),
                         shadowAlpha: 0.46, lift: 16, sheen: 0.42, shade: 0.08)
                }
            } else if colorful {
                let (t, b) = palette[row][col]
                tile(ctx, rect: rect, top: c(t), bottom: c(b),
                     shadowAlpha: variant == "b" ? 0.40 : 0.30,
                     lift: 10, rimAlpha: 0.45, sheen: 0.30, shade: 0.10)
            } else {
                let a = 0.98 - 0.09 * CGFloat(row + col) / 4
                tile(ctx, rect: rect, top: white(a), bottom: white(a * 0.86),
                     shadowAlpha: 0.26, lift: 10, rimAlpha: 0.7, sheen: 0.22, shade: 0.05)
            }
        }
    }

    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, _ path: String) {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil) else {
        FileHandle.standardError.write("cannot create \(path)\n".data(using: .utf8)!)
        exit(1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

/// 多尺寸预览图：左浅色背景、右深色背景，检查小尺寸下的辨识度。
func renderPreview(icon: CGImage, path: String) {
    let w: CGFloat = 1500, h: CGFloat = 760
    let ctx = CGContext(data: nil, width: Int(w), height: Int(h), bitsPerComponent: 8, bytesPerRow: 0,
                        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(c(0xE9E9EE))
    ctx.fill(CGRect(x: 0, y: 0, width: w / 2, height: h))
    ctx.setFillColor(c(0x1B1B1F))
    ctx.fill(CGRect(x: w / 2, y: 0, width: w / 2, height: h))
    ctx.interpolationQuality = .high

    let sizes: [CGFloat] = [512, 256, 128, 64, 32, 16]
    var x: CGFloat = 40
    for s in sizes {
        ctx.draw(icon, in: CGRect(x: x, y: h - s - 60, width: s, height: s))
        ctx.draw(icon, in: CGRect(x: x + w / 2, y: h - s - 60, width: s, height: s))
        x += s + 34
    }
    // 小尺寸第二排，放大 4 倍观察
    x = 40
    let smallSizes: [CGFloat] = [64, 32, 16]
    for s in smallSizes {
        let big = s * 4
        ctx.draw(icon, in: CGRect(x: x, y: 40, width: big, height: big))
        ctx.draw(icon, in: CGRect(x: x + w / 2, y: 40, width: big, height: big))
        x += big + 30
    }
    writePNG(ctx.makeImage()!, path)
}

var args = CommandLine.arguments
let out = args.count > 1 ? args[1] : "icon.png"
var variant = "b"
if let i = args.firstIndex(of: "--variant"), i + 1 < args.count { variant = args[i + 1] }

let icon = renderIcon(variant: variant)
writePNG(icon, out)
print("wrote \(out) (variant \(variant))")

if let i = args.firstIndex(of: "--preview"), i + 1 < args.count {
    renderPreview(icon: icon, path: args[i + 1])
    print("wrote \(args[i + 1])")
}
