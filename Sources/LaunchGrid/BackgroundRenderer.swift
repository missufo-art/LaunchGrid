import Foundation
import AppKit
import CoreImage

final class BackgroundRenderer: ObservableObject {
    static let shared = BackgroundRenderer()

    @Published var image: NSImage?
    @Published var isDark: Bool = true

    /// 由 OverlayController 设置：把渲染结果贴到窗口背景层。
    var onUpdate: ((NSImage?, Bool) -> Void)?

    private var lastKey = ""
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    func update(settings: Settings, screen: NSScreen?) {
        let screenID = screen?.displayID ?? 0
        let key = "\(settings.backgroundPath ?? "WALL")|\(Int(settings.blurRadius))|\(screenID)"
        guard key != lastKey else { return }
        lastKey = key

        let targetSize = screen?.frame.size ?? NSScreen.main?.frame.size ?? CGSize(width: 1600, height: 1000)
        let path = settings.backgroundPath
        let radius = settings.blurRadius

        DispatchQueue.global(qos: .userInitiated).async {
            let source = self.loadSource(path: path, screen: screen)
            let blurred = self.render(source, radius: CGFloat(radius), target: targetSize)
            let dark = self.luminance(of: blurred) < 0.52
            DispatchQueue.main.async {
                self.image = blurred
                self.isDark = dark
                self.onUpdate?(blurred, dark)
            }
        }
    }

    private func loadSource(path: String?, screen: NSScreen?) -> NSImage? {
        if let path = path, let img = NSImage(contentsOfFile: path) { return img }
        if let screen = screen ?? NSScreen.main,
           let url = NSWorkspace.shared.desktopImageURL(for: screen),
           let img = NSImage(contentsOf: url) { return img }
        return nil
    }

    private func render(_ source: NSImage?, radius: CGFloat, target: CGSize) -> NSImage? {
        guard let source = source else { return nil }
        // scale to cover the screen at point resolution (keeps blur fast)
        let scale = max(target.width / max(source.size.width, 1), target.height / max(source.size.height, 1))
        let drawSize = CGSize(width: source.size.width * scale, height: source.size.height * scale)
        let canvas = NSImage(size: target)
        canvas.lockFocus()
        NSColor.black.set()
        NSRect(origin: .zero, size: target).fill()
        source.draw(in: NSRect(x: (target.width - drawSize.width) / 2,
                               y: (target.height - drawSize.height) / 2,
                               width: drawSize.width, height: drawSize.height),
                    from: .zero, operation: .copy, fraction: 1.0, respectFlipped: true, hints: nil)
        canvas.unlockFocus()

        guard radius > 0.5,
              let tiff = canvas.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let cg = rep.cgImage else { return canvas }

        let ci = CIImage(cgImage: cg)
        guard let filter = CIFilter(name: "CIGaussianBlur") else { return canvas }
        filter.setValue(ci, forKey: kCIInputImageKey)
        filter.setValue(radius, forKey: kCIInputRadiusKey)
        guard let output = filter.outputImage?.cropped(to: ci.extent),
              let outCG = ciContext.createCGImage(output, from: ci.extent) else { return canvas }
        return NSImage(cgImage: outCG, size: target)
    }

    private func luminance(of image: NSImage?) -> Double {
        guard let image = image else { return 0.0 }
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let cg = rep.cgImage else { return 0.0 }
        let width = 8, height = 8
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let ctx = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0.0 }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        var total = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255.0
            let g = Double(pixels[i + 1]) / 255.0
            let b = Double(pixels[i + 2]) / 255.0
            total += 0.2126 * r + 0.7152 * g + 0.0722 * b
        }
        return total / Double(width * height)
    }
}
