// contact_sheet.swift - lays PNG/JPEG images out as one labelled grid (a contact sheet or strip).
//
// Usage:
//   swift contact_sheet.swift <out.png> [--columns N] [--tile W] [--title TEXT] <image[=label]> ...
//   (or compile once: swiftc -O contact_sheet.swift -o contact_sheet)
//
//   --columns N   images per row (default 4)
//   --tile W      width of each tile in pixels (default 600); height follows each image's aspect
//   --title TEXT  a title bar across the top
//   image=label   label shown over the tile; default is the file name without extension
//
// A judge reads one picture instead of thirty, with the labels (times, sizes, "target" / "shipping") printed on it.
// Prints `RESULT: PASS (<n> images)` or `RESULT: FAIL (<n> problems)`. Exit 0 pass, 1 an image could not be read
// or the sheet could not be written, 2 usage.

import AppKit
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

func usage(_ why: String) -> Never {
    print("contact_sheet: \(why)")
    print("usage: swift contact_sheet.swift <out.png> [--columns N] [--tile W] [--title TEXT] <image[=label]> ...")
    print("RESULT: FAIL (1 problems)")
    exit(2)
}

var args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty || args.contains("--help") || args.contains("-h") { usage("needs an output file and at least one image") }
let outPath = args.removeFirst()
var columns = 4, tile = 600, title: String?
var items: [(path: String, label: String)] = []
while !args.isEmpty {
    let a = args.removeFirst()
    switch a {
    case "--columns": guard let v = args.first.flatMap(Int.init), v > 0 else { usage("--columns needs a positive number") }; columns = v; args.removeFirst()
    case "--tile": guard let v = args.first.flatMap(Int.init), v >= 32 else { usage("--tile needs a width of at least 32") }; tile = v; args.removeFirst()
    case "--title": guard let v = args.first else { usage("--title needs text") }; title = v; args.removeFirst()
    default:
        if a.hasPrefix("--") { usage("unknown option \(a)") }
        if let eq = a.firstIndex(of: "="), FileManager.default.fileExists(atPath: String(a[..<eq])) {
            items.append((String(a[..<eq]), String(a[a.index(after: eq)...])))
        } else {
            items.append((a, URL(fileURLWithPath: a).deletingPathExtension().lastPathComponent))
        }
    }
}
if items.isEmpty { usage("no images given") }

var problems: [String] = []
var loaded: [(CGImage?, String)] = []
for it in items {
    let url = URL(fileURLWithPath: it.path) as CFURL
    if let src = CGImageSourceCreateWithURL(url, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) {
        loaded.append((img, it.label))
    } else {
        problems.append("cannot read \(it.path)")
        print("FAIL \(it.path) [read] not an image Fix: check the path")
        loaded.append((nil, it.label + " (missing)"))
    }
}

let gap = 10, bar = 34, titleBar = title == nil ? 0 : 54
func tileHeight(_ i: CGImage?) -> Int { i.map { max(1, tile * $0.height / max(1, $0.width)) } ?? tile * 9 / 16 }
let rows = stride(from: 0, to: loaded.count, by: columns).map { Array(loaded[$0..<min($0 + columns, loaded.count)]) }
let rowHeights = rows.map { $0.map { tileHeight($0.0) }.max()! }
let width = min(columns, loaded.count) * (tile + gap) + gap
let height = titleBar + rowHeights.reduce(0) { $0 + $1 + bar + gap } + gap

let space = CGColorSpace(name: CGColorSpace.sRGB)!
guard let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { usage("sheet too large: \(width) x \(height)") }
c.interpolationQuality = .high
// Dark neutral background: no frame's colours are judged against white.
c.setFillColor(CGColor(srgbRed: 0.13, green: 0.12, blue: 0.15, alpha: 1))
c.fill(CGRect(x: 0, y: 0, width: width, height: height))

func text(_ s: String, at p: CGPoint, size: CGFloat, color: CGColor = CGColor(gray: 0.93, alpha: 1)) {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: .semibold), .foregroundColor: NSColor(cgColor: color) ?? .white]))
    c.textPosition = p
    CTLineDraw(line, c)
}

if let t = title { text(t, at: CGPoint(x: gap + 4, y: height - titleBar + 14), size: 28) }
var top = height - titleBar
for (r, row) in rows.enumerated() {
    let rh = rowHeights[r]
    for (k, f) in row.enumerated() {
        let x = gap + k * (tile + gap), th = tileHeight(f.0)
        let y = top - bar - rh - gap / 2
        if let img = f.0 {
            c.draw(img, in: CGRect(x: x, y: y + (rh - th), width: tile, height: th))
        } else {
            c.setStrokeColor(CGColor(srgbRed: 1, green: 0.2, blue: 0.2, alpha: 1)); c.setLineWidth(4)
            c.stroke(CGRect(x: x, y: y + (rh - th), width: tile, height: th))
        }
        text(f.1, at: CGPoint(x: x + 4, y: y + rh + 9), size: 20, color: f.0 == nil ? CGColor(srgbRed: 1, green: 0.4, blue: 0.4, alpha: 1) : CGColor(gray: 0.93, alpha: 1))
    }
    top -= rh + bar + gap
}

let out = URL(fileURLWithPath: outPath)
try? FileManager.default.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
if let img = c.makeImage(), let d = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) {
    CGImageDestinationAddImage(d, img, nil)
    if !CGImageDestinationFinalize(d) { problems.append("cannot write \(outPath)") }
} else {
    problems.append("cannot write \(outPath)")
}

print("wrote \(outPath)  \(width) x \(height)  \(loaded.count) images, \(columns) columns")
if problems.isEmpty {
    print("RESULT: PASS (\(loaded.count) images)")
    exit(0)
} else {
    problems.forEach { print("  " + $0) }
    print("RESULT: FAIL (\(problems.count) problems)")
    exit(1)
}
