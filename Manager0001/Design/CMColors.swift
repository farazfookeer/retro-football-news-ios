import SwiftUI

extension Color {
    /// Builds a colour from a 24-bit RGB integer such as 0x1A2A6C.
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1
        )
    }

    /// Builds a colour from a hex string such as "C8102E" or "#C8102E". Falls back to the panel navy.
    init(hexString: String) {
        if let rgb = RGB(hex: hexString) {
            self.init(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1)
        } else {
            self.init(hex: 0x1D2F78)
        }
    }
}

extension Color {
    init(rgb: RGB) {
        self.init(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1)
    }
}

extension HeaderPalette {
    var colours: [Color] { [Color(rgb: top), Color(rgb: bottom)] }
    var ink: Color { text == .white ? .white : .black }
}

/// Base palette for the game-style UI. Always dark.
enum CM {
    static let bgTop = Color(hex: 0x1A2A6C)
    static let bgBottom = Color(hex: 0x0B1440)
    static let panel = Color(hex: 0x1D2F78)
    static let row = Color(hex: 0x243A8C)
    static let rowAlt = Color(hex: 0x1F3380)
    static let deep = Color(hex: 0x0B1440)
    static let ink = Color.white
    static let dim = Color(hex: 0xB8C4F0)
    static let select = Color(hex: 0xF6E05E)
    static let btnTop = Color(hex: 0xE4E4E4)
    static let btnBottom = Color(hex: 0xB4B4B4)
    static let bevelLight = Color.white
    static let bevelDark = Color(hex: 0x555555)
    static let go = Color(hex: 0x238B23)
    static let ai = Color(hex: 0x7FDBFF) // AI-generated content accent
    static let strong = Color(hex: 0x4ADE80) // confidence chips
    static let mixed = Color(hex: 0xF6E05E)
    static let thin = Color(hex: 0xF87171)

    // Extra flat tones used by the chrome.
    static let barTop = Color(hex: 0x3B5BD0)
    static let barBottom = Color(hex: 0x22388F)
    static let dialog = Color(hex: 0xC8C8C8)
    static let good = Color(hex: 0x4ADE80)
    static let bad = Color(hex: 0xF87171)
    static let zoneCL = Color(hex: 0x4ADE80)
    static let zoneEurope = Color(hex: 0x7FDBFF)
    static let zoneDrop = Color(hex: 0xF87171)

    /// Flat vertical screen background.
    static var background: LinearGradient {
        LinearGradient(colors: [bgTop, bgBottom], startPoint: .top, endPoint: .bottom)
    }
}

/// Verdana at the sizes the brief calls for, scaled with Dynamic Type.
enum CMFont {
    static func regular(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Verdana", size: size, relativeTo: style)
    }

    static func bold(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Verdana-Bold", size: size, relativeTo: style)
    }

    static let body = regular(15)
    static let bodyBold = bold(15)
    static let meta = regular(13, relativeTo: .footnote)
    static let metaBold = bold(13, relativeTo: .footnote)
    static let small = regular(11, relativeTo: .caption2)
    static let smallBold = bold(11, relativeTo: .caption2)
    static let section = bold(15, relativeTo: .headline)
    static let button = bold(13, relativeTo: .footnote)
    static let table = regular(13, relativeTo: .footnote)
    static let tableBold = bold(13, relativeTo: .footnote)
}
