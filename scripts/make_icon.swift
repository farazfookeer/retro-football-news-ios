// Draws the app icon: a generic navy bevel tile with the current season in white (for example
// "26/27") and a small football. No crests, no logos.
// Run with: swift scripts/make_icon.swift <output.png> [season label]
// Without a label the season is worked out from today's date (seasons run July to June).
import AppKit

let size = 1024
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png"
let seasonLabel: String = {
    if CommandLine.arguments.count > 2 { return CommandLine.arguments[2] }
    let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: Date())
    let start = (parts.month ?? 7) >= 7 ? (parts.year ?? 2026) : (parts.year ?? 2026) - 1
    return String(format: "%02d/%02d", start % 100, (start + 1) % 100)
}()
guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else { fatalError("no bitmap") }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
let s = CGFloat(size)

func colour(_ hex: UInt32) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

// Flat navy gradient tile.
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [colour(0x1A2A6C), colour(0x0B1440)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: s), end: CGPoint(x: 0, y: 0), options: [])

// Bevel: light on the top and left, dark on the bottom and right.
let b: CGFloat = 56
ctx.setFillColor(colour(0x6C82D8))
ctx.beginPath()
ctx.move(to: CGPoint(x: 0, y: s)); ctx.addLine(to: CGPoint(x: s, y: s)); ctx.addLine(to: CGPoint(x: s - b, y: s - b))
ctx.addLine(to: CGPoint(x: b, y: s - b)); ctx.addLine(to: CGPoint(x: b, y: b)); ctx.addLine(to: CGPoint(x: 0, y: 0))
ctx.closePath(); ctx.fillPath()
ctx.setFillColor(colour(0x050A26))
ctx.beginPath()
ctx.move(to: CGPoint(x: s, y: 0)); ctx.addLine(to: CGPoint(x: 0, y: 0)); ctx.addLine(to: CGPoint(x: b, y: b))
ctx.addLine(to: CGPoint(x: s - b, y: b)); ctx.addLine(to: CGPoint(x: s - b, y: s - b)); ctx.addLine(to: CGPoint(x: s, y: s))
ctx.closePath(); ctx.fillPath()

// The season in white with a hard black drop shadow.
let font = NSFont(name: "Verdana-Bold", size: 250) ?? NSFont.boldSystemFont(ofSize: 250)
let shadowText = NSAttributedString(string: seasonLabel, attributes: [.font: font, .foregroundColor: NSColor.black])
let mainText = NSAttributedString(string: seasonLabel, attributes: [.font: font, .foregroundColor: NSColor.white])
let textSize = mainText.size()
let origin = CGPoint(x: (s - textSize.width) / 2, y: 520)
shadowText.draw(at: CGPoint(x: origin.x + 12, y: origin.y - 12))
mainText.draw(at: origin)

// A small plain football: white disc, black outline, simple pentagon and seams.
let centre = CGPoint(x: s / 2, y: 310)
let radius: CGFloat = 130
ctx.setFillColor(colour(0xFFFFFF))
ctx.fillEllipse(in: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
ctx.setStrokeColor(colour(0x000000))
ctx.setLineWidth(12)
ctx.strokeEllipse(in: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
var points: [CGPoint] = []
for i in 0..<5 {
    let angle = CGFloat.pi / 2 + CGFloat(i) * 2 * CGFloat.pi / 5
    points.append(CGPoint(x: centre.x + cos(angle) * 52, y: centre.y + sin(angle) * 52))
}
ctx.setFillColor(colour(0x000000))
ctx.beginPath(); ctx.move(to: points[0]); for p in points.dropFirst() { ctx.addLine(to: p) }; ctx.closePath(); ctx.fillPath()
ctx.setLineWidth(10)
for i in 0..<5 {
    let angle = CGFloat.pi / 2 + CGFloat(i) * 2 * CGFloat.pi / 5
    ctx.beginPath()
    ctx.move(to: points[i])
    ctx.addLine(to: CGPoint(x: centre.x + cos(angle) * (radius - 6), y: centre.y + sin(angle) * (radius - 6)))
    ctx.strokePath()
}
NSGraphicsContext.restoreGraphicsState()
guard let data = rep.representation(using: .png, properties: [:]) else { fatalError("no png") }
try! data.write(to: URL(fileURLWithPath: output))
print("wrote", output)
