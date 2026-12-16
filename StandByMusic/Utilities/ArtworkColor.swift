import UIKit

enum ArtworkColor {
    static let fallbackDominant = UIColor(red: 0.25, green: 0.025, blue: 0.085, alpha: 1)

    static func dominantColor(from image: UIImage?) -> UIColor {
        guard let image, let source = image.cgImage else {
            return fallbackDominant
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        let didRender = pixel.withUnsafeMutableBytes { buffer -> Bool in
            guard let baseAddress = buffer.baseAddress else {
                return false
            }
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
            guard let context = CGContext(
                data: baseAddress,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) else {
                return false
            }
            context.interpolationQuality = .medium
            context.draw(source, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard didRender else {
            return fallbackDominant
        }
        return UIColor(
            red: CGFloat(pixel[0]) / 255,
            green: CGFloat(pixel[1]) / 255,
            blue: CGFloat(pixel[2]) / 255,
            alpha: 1
        )
    }

    static func brightness(_ color: UIColor, multipliedBy factor: CGFloat) -> UIColor {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 1
        guard color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else {
            return color.withAlphaComponent(1)
        }
        return UIColor(
            hue: hue,
            saturation: saturation,
            brightness: min(1, max(0, brightness * factor)),
            alpha: 1
        )
    }

    static func lightTint(from color: UIColor) -> UIColor {
        hsbColor(from: color, saturation: 0.25, brightness: 0.97, alpha: 1)
    }

    static func mutedTint(from color: UIColor) -> UIColor {
        hsbColor(from: color, saturation: 0.35, brightness: 0.80, alpha: 0.65)
    }

    static func rgbComponents(from color: UIColor) -> [Double] {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 1
        guard color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else {
            return [0.25, 0.025, 0.085]
        }
        return [Double(red), Double(green), Double(blue)]
    }

    static func color(fromRGB components: [Double]) -> UIColor? {
        guard components.count == 3 else {
            return nil
        }
        let values = components.map { min(1, max(0, $0)) }
        return UIColor(red: values[0], green: values[1], blue: values[2], alpha: 1)
    }

    private static func hsbColor(
        from color: UIColor,
        saturation targetSaturation: CGFloat,
        brightness targetBrightness: CGFloat,
        alpha targetAlpha: CGFloat
    ) -> UIColor {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 1
        guard color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else {
            return color.withAlphaComponent(targetAlpha)
        }
        return UIColor(
            hue: hue,
            saturation: targetSaturation,
            brightness: targetBrightness,
            alpha: targetAlpha
        )
    }
}
