// Superseded by assets/launcher/generate.cjs (2026-12-25). This script still draws
// the previous parking pillar: running it overwrites the current launcher icons.
// Run from the repository root with: swift assets/launcher/generate.swift
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
func file(_ path: String) -> URL { root.appendingPathComponent(path) }
let fontData = try Data(contentsOf: file("assets/fonts/NotoSansKR-Bold.ttf"))
let font = CTFontCreateWithGraphicsFont(CGFont(CGDataProvider(data: fontData as CFData)!)!, 256, nil, nil)
let navy = "142D50", concrete = "F5F3E9", blue = "2457CE", yellow = "FFD75A"
struct Layer {
    let path: CGPath
    let color: String
    let cutout: Bool
    init(_ path: CGPath, _ color: String, cutout: Bool = false) {
        self.path = path; self.color = color; self.cutout = cutout
    }
}
func polygon(_ xy: [Int]) -> CGPath {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: xy[0], y: xy[1]))
    for i in stride(from: 2, to: xy.count, by: 2) { path.addLine(to: CGPoint(x: xy[i], y: xy[i+1])) }
    path.closeSubpath()
    return path
}
func rect(_ x: Int, _ y: Int, _ width: Int, _ height: Int) -> CGPath {
    CGPath(rect: CGRect(x: x, y: y, width: width, height: height), transform: nil)
}
func lettering(_ label: String) -> CGPath {
    let chars = Array(label.utf16)
    var glyphs = Array(repeating: CGGlyph(0), count: chars.count)
    CTFontGetGlyphsForCharacters(font, chars, &glyphs, chars.count)
    var widths = Array(repeating: CGSize.zero, count: chars.count)
    CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &widths, chars.count)
    let result = CGMutablePath()
    var pen: CGFloat = 0
    for (i, glyph) in glyphs.enumerated() {
        if let outline = CTFontCreatePathForGlyph(font, glyph, nil) {
            result.addPath(outline, transform: .init(translationX: pen, y: 0))
        }
        pen += widths[i].width
    }
    let bounds = result.boundingBoxOfPath
    let k = min(404 / bounds.width, 234 / bounds.height)
    var transform = CGAffineTransform(a: k, b: 0, c: 0, d: -k,
                                      tx: 440 - bounds.midX * k, ty: 488 + bounds.midY * k)
    return result.copy(using: &transform)!
}
func column(_ label: String) -> [Layer] {
    var layers = [
        Layer(polygon([190,843,690,843,830,785,930,814,755,892,295,892]), "102441"),
        Layer(polygon([190,200,330,148,830,148,690,200]), "FFFFFF"),
        Layer(polygon([690,200,830,148,830,791,690,843]), "ADBDCB"),
        Layer(rect(190,200,500,643), concrete),
        Layer(rect(190,317,500,342), blue),
        Layer(polygon([690,317,830,265,830,607,690,659]), "173D9B"),
        Layer(rect(190,744,500,60), yellow),
        Layer(polygon([690,744,830,692,830,752,690,804]), "E8A92F"),
        Layer(polygon([247,804,301,744,354,744,300,804]), navy, cutout: true),
        Layer(polygon([382,804,436,744,489,744,435,804]), navy, cutout: true),
        Layer(polygon([517,804,571,744,624,744,570,804]), navy, cutout: true),
    ]
    if !label.isEmpty { layers.append(Layer(lettering(label), "FFFFFF", cutout: true)) }
    return layers
}
func cgColor(_ hex: String) -> CGColor {
    let value = Int(hex, radix: 16)!
    return CGColor(srgbRed: CGFloat(value >> 16) / 255, green: CGFloat(value >> 8 & 255) / 255,
                   blue: CGFloat(value & 255) / 255, alpha: 1)
}
enum Art { case full, adaptive, monochrome }
func raster(_ layers: [Layer], size: Int, art: Art) -> CGImage {
    let alpha: CGImageAlphaInfo = art == .full ? .noneSkipLast : .premultipliedLast
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: alpha.rawValue)!
    let factor = CGFloat(size) / 1024
    ctx.translateBy(x: 0, y: CGFloat(size)); ctx.scaleBy(x: factor, y: -factor)
    if art == .full {
        ctx.setFillColor(cgColor(navy)); ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    } else {
        ctx.translateBy(x: 112.64, y: 112.64); ctx.scaleBy(x: 0.78, y: 0.78)
    }
    for (i, layer) in layers.enumerated() {
        if art != .full && i == 0 { continue } // The cast shadow belongs to the tile.
        ctx.setBlendMode(art == .monochrome && layer.cutout ? .clear : .normal)
        ctx.setFillColor(cgColor(art == .monochrome ? "FFFFFF" : layer.color))
        ctx.addPath(layer.path); ctx.fillPath()
    }
    return ctx.makeImage()!
}
func writePNG(_ layers: [Layer], _ path: String, _ size: Int, art: Art = .full) {
    let destination = CGImageDestinationCreateWithURL(file(path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, raster(layers, size: size, art: art), nil)
    precondition(CGImageDestinationFinalize(destination), "Failed to write \(path)")
}
func number(_ x: CGFloat) -> String { String(format: "%.2f", Double(x)) }
func pathData(_ path: CGPath) -> String {
    var data = ""
    path.applyWithBlock { element in
        let value = element.pointee
        func point(_ i: Int) -> String { number(value.points[i].x) + "," + number(value.points[i].y) }
        switch value.type {
        case .moveToPoint: data += "M" + point(0)
        case .addLineToPoint: data += "L" + point(0)
        case .addQuadCurveToPoint: data += "Q" + point(0) + " " + point(1)
        case .addCurveToPoint: data += "C" + point(0) + " " + point(1) + " " + point(2)
        case .closeSubpath: data += "Z"
        @unknown default: fatalError("Unknown outline command")
        }
    }
    return data
}
func writeSVG(_ layers: [Layer], _ path: String) throws {
    var svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 1024 1024\" width=\"1024\" height=\"1024\">\n<rect width=\"1024\" height=\"1024\" fill=\"#\(navy)\"/>\n"
    for layer in layers { svg += "<path fill=\"#\(layer.color)\" d=\"\(pathData(layer.path))\"/>\n" }
    try (svg + "</svg>\n").write(to: file(path), atomically: true, encoding: .utf8)
}
let res = "android/app/src/main/res"
let labels = ["P"] + (1...5).map { "F\($0)" } + (1...6).map { "B\($0)" }
for label in labels {
    let primary = label == "P"
    let layers = column(label)
    try writeSVG(layers, primary ? "ios/Shared/AppIcon.svg" : "assets/launcher/\(label).svg")
    let catalog = "ios/Runner/Assets.xcassets/AppIcon" + (primary ? "" : "Floor" + label) + ".appiconset"
    let json = try JSONSerialization.jsonObject(with: Data(contentsOf: file(catalog + "/Contents.json"))) as! [String: Any]
    var rendered = Set<String>()
    for icon in json["images"] as! [[String: String]] {
        guard let name = icon["filename"], rendered.insert(name).inserted else { continue }
        let side = Double(icon["size"]!.split(separator: "x")[0])! * Double(icon["scale"]!.dropLast())!
        writePNG(layers, catalog + "/" + name, Int(side.rounded()))
    }
    for (density, legacy, adaptive) in [("mdpi",48,108),("hdpi",72,162),("xhdpi",96,216),("xxhdpi",144,324),("xxxhdpi",192,432)] {
        let base = "\(res)/mipmap-\(density)/ic_launcher" + (primary ? "" : "_floor_" + label.lowercased())
        writePNG(layers, base + ".png", legacy)
        writePNG(layers, base + "_foreground.png", adaptive, art: .adaptive)
        writePNG(layers, base + "_monochrome.png", adaptive, art: .monochrome)
    }
    if primary {
        for size in [192,512] {
            writePNG(layers, "web/icons/Icon-\(size).png", size)
            writePNG(layers, "web/icons/Icon-maskable-\(size).png", size)
        }
        writePNG(layers, "web/favicon.png", 32)
    }
}
writePNG(column(""), "assets/brand/parking-pillar.png", 192)
