import AppKit
import SwiftUI

/// Planet imagery downsampled so shaders sample roughly one texel per pixel at any display size.
enum PlanetTextures {
    private static let widths = [256, 512, 1024, 2048]
    private static var cache: [String: Image] = [:]

    static func image(_ name: String, minimumWidth: CGFloat) -> Image? {
        let width = widths.first { CGFloat($0) >= minimumWidth } ?? widths[widths.count - 1]
        let key = "\(name)@\(width)"
        if let image = cache[key] { return image }
        guard let source = NSImage(named: name)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        let image = Image(decorative: downsample(source, toWidth: width) ?? source, scale: 1)
        cache[key] = image
        return image
    }

    private static func downsample(_ image: CGImage, toWidth width: Int) -> CGImage? {
        guard width < image.width, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let height = max(1, Int((Double(image.height) * Double(width) / Double(image.width)).rounded()))
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }
}
