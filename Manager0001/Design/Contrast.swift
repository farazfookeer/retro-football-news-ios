import Foundation

/// A plain sRGB colour used for contrast maths. Kept free of SwiftUI so it can be unit tested.
struct RGB: Equatable {
    var r: Double
    var g: Double
    var b: Double

    static let white = RGB(r: 1, g: 1, b: 1)
    static let black = RGB(r: 0, g: 0, b: 0)

    init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    /// Parses "C8102E", "#C8102E" or the short form "FFF".
    init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        if text.count == 3 {
            text = text.map { "\($0)\($0)" }.joined()
        }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        r = Double((value >> 16) & 0xFF) / 255.0
        g = Double((value >> 8) & 0xFF) / 255.0
        b = Double(value & 0xFF) / 255.0
    }

    var hexString: String {
        func part(_ v: Double) -> String {
            String(format: "%02X", Int((min(max(v, 0), 1) * 255).rounded()))
        }
        return part(r) + part(g) + part(b)
    }

    /// Darkens towards black by the given fraction (0.3 = 30% darker).
    func darkened(by fraction: Double) -> RGB {
        let k = 1 - min(max(fraction, 0), 1)
        return RGB(r: r * k, g: g * k, b: b * k)
    }
}

/// WCAG 2.1 contrast helpers.
enum Contrast {
    static func relativeLuminance(_ c: RGB) -> Double {
        func channel(_ v: Double) -> Double {
            v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b)
    }

    static func ratio(_ a: RGB, _ b: RGB) -> Double {
        let la = relativeLuminance(a)
        let lb = relativeLuminance(b)
        let lighter = max(la, lb)
        let darker = min(la, lb)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// White or black, whichever reads better on every one of the given backgrounds.
    /// White is preferred when it passes 4.5:1 on all of them, to match the game look.
    static func readableText(on backgrounds: [RGB]) -> RGB {
        guard !backgrounds.isEmpty else { return .white }
        let whiteWorst = backgrounds.map { ratio(.white, $0) }.min() ?? 1
        let blackWorst = backgrounds.map { ratio(.black, $0) }.min() ?? 1
        if whiteWorst >= 4.5 { return .white }
        if blackWorst >= 4.5 { return .black }
        return whiteWorst >= blackWorst ? .white : .black
    }

    static func readableText(onHex hex: String) -> RGB {
        guard let rgb = RGB(hex: hex) else { return .white }
        return readableText(on: [rgb])
    }

    /// Colours for a club header band: the primary colour running to a 30% darker primary, with
    /// white or black text, whichever passes 4.5:1 on both ends. A few mid-tone colours pass with
    /// neither, so those are darkened a little at a time until white text passes.
    static func headerPalette(primaryHex: String) -> HeaderPalette {
        var top = RGB(hex: primaryHex) ?? RGB(r: 0.11, g: 0.18, b: 0.47)
        for _ in 0..<12 {
            let bottom = top.darkened(by: 0.3)
            if min(ratio(.white, top), ratio(.white, bottom)) >= 4.5 {
                return HeaderPalette(top: top, bottom: bottom, text: .white)
            }
            if min(ratio(.black, top), ratio(.black, bottom)) >= 4.5 {
                return HeaderPalette(top: top, bottom: bottom, text: .black)
            }
            top = top.darkened(by: 0.06)
        }
        return HeaderPalette(top: top, bottom: top.darkened(by: 0.3), text: .white)
    }

    static func headerText(primaryHex: String) -> RGB {
        headerPalette(primaryHex: primaryHex).text
    }
}

struct HeaderPalette: Equatable {
    var top: RGB
    var bottom: RGB
    var text: RGB
}
