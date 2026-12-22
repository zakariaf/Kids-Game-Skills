// Measure.swift - numbers taken from pixels, and the two ledgers they go to (checks.txt, timing.txt).
//
// Generalised from the worked example (Scribble Friends). Measure isolated layers (Studio.shoot(only:)),
// type the constants under test again here on purpose ("the check must not read the numbers it checks"),
// and print the measured value with its limit on every line.

import CoreGraphics
import Foundation
import SpriteKit

enum Measure {
    /// Mean colour of fully covered pixels (alpha above 0.99), sRGB 0...1.
    static func mean(_ p: Pixels) -> SIMD3<Double> {
        var sum = SIMD3<Double>.zero, n = 0.0
        p.forEach { _, c, a in if a > 0.99 { sum += c; n += 1 } }
        return sum / max(1, n)
    }

    /// Mean HSV saturation of fully covered pixels, and the share of the frame they cover.
    static func saturation(_ p: Pixels) -> (mean: Double, cover: Double) {
        var sum = 0.0, n = 0.0
        p.forEach { _, c, a in if a > 0.99 { sum += saturation(c); n += 1 } }
        return (n > 0 ? sum / n : 0, n / Double(p.w * p.h))
    }
    static func saturation(_ c: SIMD3<Double>) -> Double { let m = max(c.x, c.y, c.z); return m > 0 ? (m - min(c.x, c.y, c.z)) / m : 0 }

    /// WCAG 2 contrast ratio of two sRGB colours, 1...21.
    static func contrast(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        func lin(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        func lum(_ c: SIMD3<Double>) -> Double { 0.2126 * lin(c.x) + 0.7152 * lin(c.y) + 0.0722 * lin(c.z) }
        let x = lum(a), y = lum(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /// Largest difference in one channel, 0...1: "within 6 %" means this is at most 0.06.
    static func off(_ c: SIMD3<Double>, _ target: SIMD3<Double>) -> Double { let d = c - target; return max(abs(d.x), abs(d.y), abs(d.z)) }

    /// Centroid of pixels with alpha above 0.5, in pixels, top row first.
    static func centroid(_ p: Pixels) -> CGPoint? {
        var x = 0.0, y = 0.0, n = 0.0
        p.forEach { i, _, a in if a > 0.5 { x += Double(i % p.w); y += Double(i / p.w); n += 1 } }
        return n > 0 ? CGPoint(x: x / n, y: y / n) : nil
    }

    /// Steps from each pixel to the mask's edge: positive inside, negative outside, clamped at `reach`.
    /// Sample colour at -8 (behind), 2...6 (a rim) and 13 (inside) to judge contrast at an outline.
    static func depth(_ m: [Bool], _ w: Int, _ h: Int, reach: Int) -> [Int] {
        var out = m.map { $0 ? reach + 1 : -reach - 1 }, front: [Int] = []
        func near(_ i: Int, _ f: (Int) -> Void) {
            let x = i % w, y = i / w
            if x > 0 { f(i - 1) }; if x < w - 1 { f(i + 1) }; if y > 0 { f(i - w) }; if y < h - 1 { f(i + w) }
        }
        for i in m.indices {
            var edge = false
            near(i) { if m[$0] != m[i] { edge = true } }
            if edge { out[i] = m[i] ? 1 : -1; front.append(i) }
        }
        var d = 1
        while d < reach, !front.isEmpty {
            d += 1
            var next: [Int] = []
            for i in front { near(i) { j in if abs(out[j]) == reach + 1, m[j] == m[i] { out[j] = m[j] ? d : -d; next.append(j) } } }
            front = next
        }
        return out
    }

    static func rgb(_ h: UInt32) -> SIMD3<Double> { SIMD3(Double(h >> 16 & 255), Double(h >> 8 & 255), Double(h & 255)) / 255 }
    static func hex(_ c: SIMD3<Double>) -> String { String(format: "#%02X%02X%02X", Int(c.x * 255 + 0.5), Int(c.y * 255 + 0.5), Int(c.z * 255 + 0.5)) }
}

// MARK: ledgers

/// checks.txt and timing.txt. Each run replaces its own lines and keeps the others, sorted.
final class Ledger {
    let out: URL
    private(set) var failures: [String] = []
    init(out: URL) { self.out = out }

    /// One numbered check: pass or FAIL, what was measured, and the limit. Any FAIL makes the tool exit non-zero.
    func check(_ id: String, _ ok: Bool, _ text: String) {
        let line = "\(ok ? "pass" : "FAIL")  \(id)  \(text)"
        replace(in: "checks.txt", key: "  \(id)  ", with: line, banner: nil)
        if !ok { failures.append(line) }
        print("  " + line)
    }

    /// One timing line per shot and size, with loud tags. Desktop numbers are a lower bound only.
    func timing(_ shot: String, _ size: String, gpu: Double? = nil, overdraw: (now: Double, peak: Double)? = nil,
                limits: (rest: Double, peak: Double) = (3.5, 6), rest: String = "") {
        let key = shot.padding(toLength: 22, withPad: " ", startingAt: 0) + size.padding(toLength: 13, withPad: " ", startingAt: 0)
        var line = key + (gpu.map { String(format: "GPU %6.2f ms  ", $0) } ?? "")
        if let o = overdraw {
            line += String(format: "overdraw %4.2f now, %4.2f peak", o.now, o.peak)
            if o.now == 0 { line += "  NO ART, numbers mean nothing" }
            if o.now > limits.rest { line += String(format: "  OVER %.1f", limits.rest) }
            if o.peak > limits.peak { line += String(format: "  OVER %.1f", limits.peak) }
        }
        replace(in: "timing.txt", key: key, with: line + rest,
                banner: "# Rendered on a desktop GPU. A lower bound only; never quote these as device performance.")
        print("  " + line + rest)
    }

    private func replace(in name: String, key: String, with line: String, banner: String?) {
        let file = out.appending(path: name)
        var lines = ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
            .filter { !$0.hasPrefix("#") && !$0.contains(key) }
        lines.append(line)
        let body = (banner.map { [$0] } ?? []) + lines.sorted { $0.drop { $0 != " " } < $1.drop { $0 != " " } }
        try? (body.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
    }
}

// MARK: two example checks (the numbers are one game's; take yours from your art bible and child rules)

@MainActor enum ExampleChecks {
    /// Saturation hierarchy: characters at least `margin` more saturated than scenery, measured on isolated layers.
    static func saturationHierarchy(_ studio: Studio, critters: [SKNode], scenery: SKNode, margin: Double = 0.25, ledger: Ledger, id: String) {
        guard !critters.isEmpty else { ledger.check(id, false, "no critters on stage, nothing measured"); return }
        let c = Measure.saturation(studio.shoot(only: critters)), s = Measure.saturation(studio.shoot(only: [scenery]))
        ledger.check(id, c.mean - s.mean >= margin && s.cover > 0.5,
                     String(format: "mean saturation: critters %.2f (%.0f %% of the screen), scenery %.2f, difference %.2f (at least %.2f)",
                            c.mean, c.cover * 100, s.mean, c.mean - s.mean, margin))
    }

    /// Calm (Reduce Motion) stillness: the body's centre moves less than `limit` points over the strip's frames.
    static func calmStillness(centres: [CGPoint], scale: CGFloat, limit: CGFloat = 4, ledger: Ledger, id: String) {
        guard let x0 = centres.map(\.x).min(), let x1 = centres.map(\.x).max(),
              let y0 = centres.map(\.y).min(), let y1 = centres.map(\.y).max() else {
            ledger.check(id, false, "no body found in any frame"); return
        }
        let far = max(x1 - x0, y1 - y0) / scale
        ledger.check(id, far < limit, String(format: "middle of the calm body moves %.1f pt over %d frames (limit %.0f)", far, centres.count, limit))
    }
}
