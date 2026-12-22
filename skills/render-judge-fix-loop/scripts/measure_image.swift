// measure_image.swift - mean colour, saturation and contrast of a region of an image, with optional limits.
//
// Usage:
//   swift measure_image.swift <image> --rect x,y,w,h [--against x,y,w,h] [--target "#RRGGBB"]
//                             [--min-saturation S] [--min-sat-diff D] [--min-contrast C] [--max-off F]
//
//   --rect       region to measure, in image pixels, origin top-left (as an image viewer shows it)
//   --against    a second region (the background, the scenery) for contrast and saturation difference
//   --target     expected colour of --rect; reports the largest channel difference (0.06 = "within 6 %")
//   --min-saturation S   mean HSV saturation of --rect at least S
//   --min-sat-diff D     saturation of --rect minus saturation of --against at least D
//   --min-contrast C     WCAG contrast between the two mean colours at least C (needs --against)
//   --max-off F          channel difference from --target at most F (needs --target)
//
// Only fully covered pixels (alpha above 0.99) count, so a transparent isolated-layer shot measures just the layer.
// For a judge's spot check of a claim ("the character is barely visible at night") before reporting it.
// Prints `RESULT: PASS (...)` or `RESULT: FAIL (<n> problems)`. Exit 0 pass, 1 a limit failed or nothing to measure, 2 usage.

import CoreGraphics
import Foundation
import ImageIO

func usage(_ why: String) -> Never {
    print("measure_image: \(why)")
    print("usage: swift measure_image.swift <image> --rect x,y,w,h [--against x,y,w,h] [--target \"#RRGGBB\"] [--min-saturation S] [--min-sat-diff D] [--min-contrast C] [--max-off F]")
    print("RESULT: FAIL (1 problems)")
    exit(2)
}

func rect(_ s: String) -> CGRect? {
    let v = s.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
    guard v.count == 4, v[2] > 0, v[3] > 0 else { return nil }
    return CGRect(x: v[0], y: v[1], width: v[2], height: v[3])
}
func hexColour(_ s: String) -> SIMD3<Double>? {
    let h = s.hasPrefix("#") ? String(s.dropFirst()) : s
    guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
    return SIMD3(Double(v >> 16 & 255), Double(v >> 8 & 255), Double(v & 255)) / 255
}
func hex(_ c: SIMD3<Double>) -> String { String(format: "#%02X%02X%02X", Int(c.x * 255 + 0.5), Int(c.y * 255 + 0.5), Int(c.z * 255 + 0.5)) }
func saturation(_ c: SIMD3<Double>) -> Double { let m = max(c.x, c.y, c.z); return m > 0 ? (m - min(c.x, c.y, c.z)) / m : 0 }
func contrast(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
    func lin(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
    func lum(_ c: SIMD3<Double>) -> Double { 0.2126 * lin(c.x) + 0.7152 * lin(c.y) + 0.0722 * lin(c.z) }
    let x = lum(a), y = lum(b)
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}

var args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty || args.contains("--help") || args.contains("-h") { usage("needs an image and --rect") }
let path = args.removeFirst()
var region: CGRect?, against: CGRect?, target: SIMD3<Double>?
var minSat: Double?, minSatDiff: Double?, minContrast: Double?, maxOff: Double?
while !args.isEmpty {
    let a = args.removeFirst()
    guard let v = args.first else { usage("\(a) needs a value") }
    args.removeFirst()
    switch a {
    case "--rect": guard let r = rect(v) else { usage("--rect wants x,y,w,h") }; region = r
    case "--against": guard let r = rect(v) else { usage("--against wants x,y,w,h") }; against = r
    case "--target": guard let c = hexColour(v) else { usage("--target wants #RRGGBB") }; target = c
    case "--min-saturation": guard let d = Double(v) else { usage("--min-saturation wants a number") }; minSat = d
    case "--min-sat-diff": guard let d = Double(v) else { usage("--min-sat-diff wants a number") }; minSatDiff = d
    case "--min-contrast": guard let d = Double(v) else { usage("--min-contrast wants a number") }; minContrast = d
    case "--max-off": guard let d = Double(v) else { usage("--max-off wants a number") }; maxOff = d
    default: usage("unknown option \(a)")
    }
}
guard let region else { usage("--rect is required") }
if minContrast != nil || minSatDiff != nil, against == nil { usage("--min-contrast and --min-sat-diff need --against") }
if maxOff != nil, target == nil { usage("--max-off needs --target") }

guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
    print("FAIL \(path) [read] not an image Fix: check the path")
    print("RESULT: FAIL (1 problems)")
    exit(1)
}

// Draw into a known RGBA sRGB layout, top row first in memory.
let w = image.width, h = image.height
var px = [UInt8](repeating: 0, count: w * h * 4)
let drew = px.withUnsafeMutableBytes { buf -> Bool in
    guard let c = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
    c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    return true
}
if !drew { print("RESULT: FAIL (1 problems)"); exit(1) }

struct Stats { var mean: SIMD3<Double>; var sat: Double; var count: Int }
func measure(_ r: CGRect) -> Stats {
    let r = r.integral.intersection(CGRect(x: 0, y: 0, width: w, height: h))
    var sum = SIMD3<Double>.zero, sat = 0.0, n = 0
    if !r.isNull {
        for y in Int(r.minY)..<Int(r.maxY) {
            for x in Int(r.minX)..<Int(r.maxX) {
                let i = (y * w + x) * 4
                guard Double(px[i + 3]) / 255 > 0.99 else { continue }
                let c = SIMD3(Double(px[i]), Double(px[i + 1]), Double(px[i + 2])) / 255
                sum += c; sat += saturation(c); n += 1
            }
        }
    }
    return Stats(mean: n > 0 ? sum / Double(n) : .zero, sat: n > 0 ? sat / Double(n) : 0, count: n)
}

var problems: [String] = []
func limit(_ name: String, _ ok: Bool, _ text: String) {
    print("\(ok ? "pass" : "FAIL")  \(name)  \(text)")
    if !ok { problems.append(name) }
}

let a = measure(region)
print(String(format: "rect     %@  mean %@  saturation %.3f  (%d covered pixels)", "\(region)", hex(a.mean), a.sat, a.count))
if a.count == 0 { problems.append("no fully covered pixels in --rect") ; print("FAIL  rect  nothing to measure (all transparent or outside the image)") }

var b: Stats?
if let against {
    let s = measure(against)
    b = s
    print(String(format: "against  %@  mean %@  saturation %.3f  (%d covered pixels)", "\(against)", hex(s.mean), s.sat, s.count))
    if s.count == 0 { problems.append("no fully covered pixels in --against"); print("FAIL  against  nothing to measure") }
    print(String(format: "contrast %.2f   saturation difference %.3f", contrast(a.mean, s.mean), a.sat - s.sat))
}
if let target {
    let d = a.mean - target, off = max(abs(d.x), abs(d.y), abs(d.z))
    print(String(format: "target   %@  largest channel difference %.1f %%", hex(target), off * 100))
    if let maxOff { limit("max-off", off <= maxOff, String(format: "%.3f (limit %.3f)", off, maxOff)) }
}
if let minSat { limit("min-saturation", a.sat >= minSat, String(format: "%.3f (at least %.3f)", a.sat, minSat)) }
if let minSatDiff, let b { limit("min-sat-diff", a.sat - b.sat >= minSatDiff, String(format: "%.3f (at least %.3f)", a.sat - b.sat, minSatDiff)) }
if let minContrast, let b { let k = contrast(a.mean, b.mean); limit("min-contrast", k >= minContrast, String(format: "%.2f (at least %.2f)", k, minContrast)) }

if problems.isEmpty {
    print("RESULT: PASS (\(a.count) pixels measured)")
    exit(0)
}
print("RESULT: FAIL (\(problems.count) problems)")
exit(1)
