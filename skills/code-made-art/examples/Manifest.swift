// Manifest.swift - stage shapes, cropping, output files and the manifest the game reads.
//
// The game never guesses: every sprite's size, anchor, offset, depth, plane, pivot and companion files
// (soft twin, shadow) are in manifest.json beside the images. The game decodes the manifest with its own
// copy of this struct; a test compares the two through real files, so the bake tool never depends on the game.
import CoreGraphics
import Foundation
import ImageIO

// MARK: stage shapes

/// One baked set of art per stage SHAPE, not one picture stretched to every screen.
/// `u` = pixels per design unit, so every size in the art functions is relative.
struct Stage {
    let w: Int, h: Int, u: CGFloat
    var tall: Bool { h > w }
    /// A tablet in portrait: tall, but nearly as wide as high.
    var pad: Bool { tall && CGFloat(w) / CGFloat(h) > 0.6 }
}
enum StageShape: String, CaseIterable {
    case wide, tall, pad
    /// Worked example sizes (tablet landscape, phone portrait, tablet portrait). Pick yours from the
    /// largest real screen of each shape, then add canvas margin for parallax overscan.
    var stage: Stage {
        switch self {
        case .wide: Stage(w: 2732, h: 2048, u: 1.158)
        case .tall: Stage(w: 1320, h: 2868, u: 1.094)
        case .pad: Stage(w: 2064, h: 2752, u: 1.258)
        }
    }
}

// MARK: manifest

struct SpriteManifest: Codable, Equatable {
    enum Anchor: String, Codable { case fill, center, top, bottom, left, right, topLeft, topRight, bottomLeft, bottomRight }
    var name: String
    var file: String                  // sharp image
    var softFile: String              // quarter-res pre-blurred twin
    var shadowFile: String?           // plane or prop shadow, quarter res
    var shadowOffset = CGPoint.zero   // shadow centre minus sprite centre, stage px
    var size: CGSize                  // stage px, after cropping (the image may be half of this: halfRes)
    var anchor = Anchor.center        // which screen point the sprite keeps its distance from
    var offset = CGPoint.zero         // sprite centre minus anchor point, stage px
    var depth: Double                 // zPosition band
    var plane: Int                    // parallax plane, 0 = farthest
    var pivot = CGPoint(x: 0.5, y: 0.5)   // 0...1 of the cropped sprite, for things that turn
    var halfRes = false               // far, soft layers ship at half resolution
    var opaque = false                // no alpha channel: less memory, cheaper blending
    var tintDusk = SIMD3<Float>(1, 1, 1)  // per-layer time-of-day factor, linear, chosen by eye
    var tintNight = SIMD3<Float>(1, 1, 1)
}

/// Same input, same bytes: sorted keys, no escaped slashes, stable order of entries.
func writeManifest(_ entries: [SpriteManifest], to folder: URL) throws {
    let e = JSONEncoder()
    e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try e.encode(entries.sorted { $0.name < $1.name }).write(to: folder.appendingPathComponent("manifest.json"))
}

// MARK: cropping

/// Cut on an 8 px grid, so half and quarter copies have whole, even pixel sizes.
func grid8(_ r: CGRect) -> CGRect {
    let x0 = floor(r.minX / 8) * 8, y0 = floor(r.minY / 8) * 8
    return CGRect(x: x0, y: y0, width: ceil((r.maxX - x0) / 8) * 8, height: ceil((r.maxY - y0) / 8) * 8)
}

/// The painted part of a picture (alpha above `threshold`), grown by `margin` so the soft twin's blur is not cut.
/// Returned in pixel coordinates, y up. Engines shade the WHOLE quad, empty pixels included: crop everything.
func inkBox(_ img: CGImage, threshold: UInt8 = 5, margin: CGFloat = 20) -> CGRect {
    let w = img.width, h = img.height, c = bitmap(w, h)
    c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    let d = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow
    var x0 = w, x1 = -1, y0 = h, y1 = -1
    for y in 0..<h { for x in 0..<w where d[y * row + x * 4 + 3] > threshold {
        x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
    } }
    guard x1 >= 0 else { return CGRect(x: 0, y: 0, width: 8, height: 8) }     // empty: a tiny clear sprite, never a crash
    let full = CGRect(x: 0, y: 0, width: w, height: h)
    return CGRect(x: CGFloat(x0), y: CGFloat(h - 1 - y1), width: CGFloat(x1 - x0 + 1), height: CGFloat(y1 - y0 + 1))
        .insetBy(dx: -margin, dy: -margin).intersection(full)
}

// MARK: files

enum ImageFormat: String { case heic, png }

/// HEIC with alpha is small and decodes in hardware on Apple devices; PNG for engines or tools that need it.
/// Worked example qualities: sharp 0.92, soft twin and shadow 0.85.
func write(_ img: CGImage, to url: URL, format: ImageFormat, quality: CGFloat = 0.92) throws {
    let type = format == .heic ? "public.heic" : "public.png"
    guard let d = CGImageDestinationCreateWithURL(url as CFURL, type as CFString, 1, nil) else { throw CocoaError(.fileWriteUnknown) }
    let options = format == .heic ? [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary : nil
    CGImageDestinationAddImage(d, img, options)
    guard CGImageDestinationFinalize(d) else { throw CocoaError(.fileWriteUnknown) }
}

/// One lit layer to files + its manifest entry. `img` covers the whole stage; `name` is the file stem.
func emit(_ img: CGImage, name: String, plane: Int, depth: Double, stage: Stage,
          drop: Drop? = nil, format: ImageFormat = .heic, into folder: URL) throws -> SpriteManifest {
    let box = grid8(inkBox(img)).intersection(CGRect(x: 0, y: 0, width: img.width, height: img.height))
    let crop = img.cropping(to: CGRect(x: box.minX, y: CGFloat(img.height) - box.maxY, width: box.width, height: box.height))!
    let ext = format.rawValue
    var m = SpriteManifest(name: name, file: "\(name).\(ext)", softFile: "\(name).soft.\(ext)",
                           size: box.size, depth: depth, plane: plane)
    m.offset = CGPoint(x: box.midX - CGFloat(stage.w) / 2, y: box.midY - CGFloat(stage.h) / 2)
    try write(crop, to: folder.appendingPathComponent(m.file), format: format, quality: 0.92)
    try write(softTwin(crop), to: folder.appendingPathComponent(m.softFile), format: format, quality: 0.85)
    if let d = drop {
        m.shadowFile = "\(name).shadow.\(ext)"
        m.shadowOffset = d.shift
        try write(planeShadow(of: crop, d), to: folder.appendingPathComponent(m.shadowFile!), format: format, quality: 0.85)
    }
    return m
}

/// Overdraw of a stage as the game would show it: sum of visible quad areas in screens.
/// Print it from the `look` subcommand for every stage and screen size.
func overdraw(_ entries: [SpriteManifest], screen: CGSize, scale k: CGFloat) -> Double {
    let page = CGRect(origin: .zero, size: screen)
    return entries.reduce(0.0) { sum, m in
        let mid = CGPoint(x: screen.width / 2 + m.offset.x * k, y: screen.height / 2 + m.offset.y * k)
        let r = CGRect(x: mid.x - m.size.width * k / 2, y: mid.y - m.size.height * k / 2,
                       width: m.size.width * k, height: m.size.height * k).intersection(page)
        return r.isNull ? sum : sum + Double(r.width * r.height / (screen.width * screen.height))
    }
}
