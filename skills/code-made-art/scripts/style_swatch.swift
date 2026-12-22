// style_swatch.swift - renders a labelled swatch PNG for a named style recipe, so looks can be compared
// side by side in minutes, before any game code exists.
//
// Usage:
//   swiftc -O style_swatch.swift -o style_swatch      (once; or run with `swift style_swatch.swift ...`)
//   ./style_swatch --list
//   ./style_swatch <style> <out.png>
//   ./style_swatch all <out-folder>                    (one <style>.png per recipe)
//
// Every swatch draws the SAME content (a land strip from a height function, a prop, a leaf, a creature with a
// face, and the ramp stops of each pigment) through the same pipeline:
//   clean path -> style filter -> ONE material function -> pixels.
// Only the recipe changes. Add your own recipe to `recipes` to try a new look.
// `paper-cut` is the worked example's look and is listed as USED: it is here for comparison, not to copy.
//
// Checks: something drew, enough distinct colours, and the face reads (pupils and mouth have WCAG contrast of
// at least 2.0 against what is right behind them).
// Prints `RESULT: PASS (0 problems)` or `RESULT: FAIL (<n> problems)`. Exit 0 pass, 1 fail, 2 usage error.
// macOS only (CoreGraphics, CoreText, ImageIO). Deterministic: the same recipe always gives the same picture.
import CoreGraphics
import CoreText
import Foundation
import ImageIO

// MARK: seeded randomness

struct RNG {
    var s: UInt64
    init(_ name: String) { s = name.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 } &* 0x9E37_79B9_7F4A_7C15 &+ 0x1234_5678 }
    mutating func next() -> UInt64 {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func f(_ a: CGFloat = 0, _ b: CGFloat = 1) -> CGFloat { a + (b - a) * CGFloat(next() >> 11) / CGFloat(1 << 53) }
    mutating func chance(_ p: CGFloat) -> Bool { f() < p }
}

// MARK: colour

struct RGB {
    var r, g, b: CGFloat
    init(_ hex: UInt32) { r = CGFloat((hex >> 16) & 255) / 255; g = CGFloat((hex >> 8) & 255) / 255; b = CGFloat(hex & 255) / 255 }
    init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) { self.r = r; self.g = g; self.b = b }
    func mix(_ o: RGB, _ t: CGFloat) -> RGB { RGB(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    func cg(_ a: CGFloat = 1) -> CGColor { CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [r, g, b, a])! }
    var hex: String { String(format: "#%02X%02X%02X", Int(r * 255 + 0.5), Int(g * 255 + 0.5), Int(b * 255 + 0.5)) }
}
struct Ramp3 {
    var shadow, base, light: RGB
    init(_ s: UInt32, _ b: UInt32, _ l: UInt32) { shadow = RGB(s); base = RGB(b); light = RGB(l) }
    func at(_ s: CGFloat) -> RGB {
        let s = min(max(s, 0), 1)
        if s < 0.5 { let t = s * 2; return shadow.mix(base, t * t * (3 - 2 * t)) }
        return base.mix(light, (s - 0.5) * 2)
    }
}

// MARK: geometry

extension CGPoint {
    static func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: CGPoint, s: CGFloat) -> CGPoint { CGPoint(x: a.x * s, y: a.y * s) }
    var length: CGFloat { hypot(x, y) }
    var unit: CGPoint { let l = max(length, 1e-6); return CGPoint(x: x / l, y: y / l) }
    var perp: CGPoint { CGPoint(x: -y, y: x) }
    static func polar(_ a: CGFloat, _ r: CGFloat) -> CGPoint { CGPoint(x: cos(a) * r, y: sin(a) * r) }
}
func smooth(_ p: [CGPoint], closed: Bool = true, tension: CGFloat = 1) -> CGMutablePath {
    let m = CGMutablePath(), n = p.count
    guard n > 2 else { return m }
    func at(_ i: Int) -> CGPoint { closed ? p[((i % n) + n) % n] : p[min(max(i, 0), n - 1)] }
    m.move(to: p[0])
    for i in 0..<(closed ? n : n - 1) {
        let a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2)
        m.addCurve(to: c, control1: b + (c - a) * (tension / 6), control2: c - (d - b) * (tension / 6))
    }
    if closed { m.closeSubpath() }
    return m
}
func rings(_ path: CGPath, _ spacing: CGFloat) -> [[CGPoint]] {
    var out: [[CGPoint]] = [], cur: [CGPoint] = [], start = CGPoint.zero, last = CGPoint.zero
    func add(_ b: CGPoint) { let n = max(1, Int((b - last).length / spacing)); for i in 1...n { cur.append(last + (b - last) * (CGFloat(i) / CGFloat(n))) }; last = b }
    path.applyWithBlock { e in
        let q = e.pointee.points
        switch e.pointee.type {
        case .moveToPoint: if cur.count > 2 { out.append(cur) }; start = q[0]; last = start; cur = [start]
        case .addLineToPoint: add(q[0])
        case .addQuadCurveToPoint:
            let a = last; for i in 1...8 { let t = CGFloat(i) / 8; add(a * ((1 - t) * (1 - t)) + q[0] * (2 * t * (1 - t)) + q[1] * (t * t)) }
        case .addCurveToPoint:
            let a = last; for i in 1...10 { let t = CGFloat(i) / 10, s = 1 - t; add(a * (s * s * s) + q[0] * (3 * s * s * t) + q[1] * (3 * s * t * t) + q[2] * (t * t * t)) }
        case .closeSubpath: add(start)
        @unknown default: break
        }
    }
    if cur.count > 2 { out.append(cur) }
    return out
}
func jitter(_ p: CGPath, _ r: inout RNG, step: CGFloat, amp: CGFloat, tension: CGFloat) -> CGPath {
    let out = CGMutablePath()
    for ring in rings(p, 3) {
        // small pieces (eyes, pupils) keep at least ~14 facets and a gentler wobble, or they stop reading as round
        let perimeter = zip(ring, ring.dropFirst()).reduce(CGFloat(0)) { $0 + ($1.1 - $1.0).length }
        let step = min(step, perimeter / 14), amp = min(amp, perimeter / 60)
        var pts: [CGPoint] = [], acc: CGFloat = 0, next: CGFloat = 0
        for i in ring.indices {
            if i > 0 { acc += (ring[i] - ring[i - 1]).length }
            if acc >= next { pts.append(ring[i] + CGPoint(x: r.f(-amp, amp), y: r.f(-amp, amp))); next = acc + step * r.f(0.6, 1.4) }
        }
        if pts.count > 2 { out.addPath(smooth(pts, tension: tension)) }
    }
    return out
}
func blob(_ c: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ r: inout RNG) -> CGPath {
    let ph = r.f(0, 6.28)
    return smooth((0..<10).map { i in let a = CGFloat(i) / 10 * 2 * .pi + ph, k = r.f(0.93, 1.07); return c + CGPoint(x: cos(a) * rx * k, y: sin(a) * ry * k) })
}
func leaf(_ a: CGPoint, _ b: CGPoint, _ w: CGFloat) -> CGPath {
    let d = b - a, q = d.unit.perp, m = CGMutablePath()
    m.move(to: a)
    m.addCurve(to: b, control1: a + d * 0.25 + q * w, control2: a + d * 0.72 + q * (w * 0.75))
    m.addCurve(to: a, control1: a + d * 0.72 - q * (w * 0.75), control2: a + d * 0.25 - q * w)
    m.closeSubpath(); return m
}
func landPath(_ w: CGFloat, _ f: (CGFloat) -> CGFloat) -> CGPath {
    var top: [CGPoint] = []; var x: CGFloat = -40
    while x < w + 70 { top.append(CGPoint(x: x, y: f(x))); x += 30 }
    let m = CGMutablePath(); m.move(to: CGPoint(x: -40, y: -40)); m.addLine(to: top[0])
    smooth(top, closed: false).applyWithBlock { e in
        if e.pointee.type == .addCurveToPoint { m.addCurve(to: e.pointee.points[2], control1: e.pointee.points[0], control2: e.pointee.points[1]) }
    }
    m.addLine(to: CGPoint(x: top.last!.x, y: -40)); m.closeSubpath(); return m
}

// MARK: recipes

enum Filter { case none, handCut(CGFloat, CGFloat), inkWobble(CGFloat, CGFloat), crayon(CGFloat), feltFuzz(CGFloat, CGFloat), stencil(Int), pixel(CGFloat) }
enum Finish { case paperCut, felt, linocut, crayon, pixel, stencil, neon }

struct Recipe {
    var name: String
    var used: Bool = false
    var filter: Filter
    var finish: Finish
    var backdrop: RGB
    var ground: Ramp3
    var pigments: [Ramp3]          // [prop, leaf, creature]
    var ink: RGB                   // shadow ink on the ground surface
    var note: String
}

let lightFrom = CGPoint(x: -0.55, y: 0.83)   // upper left; the same direction for every recipe

let recipes: [Recipe] = [
    Recipe(name: "paper-cut", used: true, filter: .handCut(46, 2.2), finish: .paperCut, backdrop: RGB(0xFFF4DE),
           ground: Ramp3(0x3F8A62, 0x7DB865, 0xC6DB7B),
           pigments: [Ramp3(0x8E0718, 0xE2141F, 0xFF4B3E), Ramp3(0x2E6E58, 0x5FA36A, 0xA3CB69), Ramp3(0xEE9200, 0xFFC60A, 0xFFE74F)],
           ink: RGB(0x1F6048), note: "worked example, USED: scissor facets, card core edge, lit bevel"),
    Recipe(name: "felt", filter: .feltFuzz(3.2, 0.9), finish: .felt, backdrop: RGB(0xE9DFCB),
           ground: Ramp3(0x3E4A3A, 0x6F8A55, 0xB9C98A),
           pigments: [Ramp3(0x7A3A4E, 0xC97A82, 0xF2C2B4), Ramp3(0x2F4F4A, 0x4F7F6E, 0x9CC2A8), Ramp3(0x8A5A2E, 0xD9A05B, 0xF5D9A0)],
           ink: RGB(0x3B3550), note: "fuzz edge, pile fibres, running stitch"),
    Recipe(name: "linocut", filter: .inkWobble(60, 1.6), finish: .linocut, backdrop: RGB(0xF3EBDD),
           ground: Ramp3(0x1E3B4A, 0x2F6F7A, 0x8FC1B5),
           pigments: [Ramp3(0x6B1E1E, 0xC8442E, 0xF0A07A), Ramp3(0x1E3B4A, 0x2F6F7A, 0x8FC1B5), Ramp3(0x6B4A14, 0xE0A93A, 0xF6DE9A)],
           ink: RGB(0x1E3B4A), note: "flat inks, carved highlight lines, misregistration"),
    Recipe(name: "crayon", filter: .crayon(1.4), finish: .crayon, backdrop: RGB(0xFBF7EE),
           ground: Ramp3(0x2D7A3E, 0x52B04F, 0xA8DC6A),
           pigments: [Ramp3(0x1F4FA8, 0x3D7FE0, 0x8DBDF7), Ramp3(0x2D7A3E, 0x52B04F, 0xA8DC6A), Ramp3(0xC2410C, 0xF97316, 0xFDBA74)],
           ink: RGB(0x5A6B8C), note: "waxy hatching, paper tooth shows, broken edge"),
    Recipe(name: "pixel", filter: .pixel(10), finish: .pixel, backdrop: RGB(0x9BD4E8),
           ground: Ramp3(0x2B6B5E, 0x4FA35A, 0xA6D85B),
           pigments: [Ramp3(0x7A2F6B, 0xD9506A, 0xFF9E7A), Ramp3(0x2B6B5E, 0x4FA35A, 0xA6D85B), Ramp3(0x3B4BA8, 0x5F8BE8, 0xA8E0F0)],
           ink: RGB(0x2B3A6B), note: "grid snap, 3-step hue-shifted ramps, no antialiasing"),
    Recipe(name: "stencil", filter: .stencil(2), finish: .stencil, backdrop: RGB(0xEDE6DA),
           ground: Ramp3(0x3A3F6B, 0x5965A8, 0x9AA6E0),
           pigments: [Ramp3(0x8A2B2B, 0xE0533D, 0xF7A58A), Ramp3(0x2F5A3A, 0x4E9A5E, 0x9CD49A), Ramp3(0x8A6A1E, 0xF2B632, 0xFBE08A)],
           ink: RGB(0x3A3F6B), note: "bridged shapes, spray overspray and speckle"),
    Recipe(name: "neon", filter: .inkWobble(120, 0.6), finish: .neon, backdrop: RGB(0x0E1430),
           ground: Ramp3(0x0F5F5A, 0x18C8B0, 0xA8FFF0),
           pigments: [Ramp3(0x8A1F6B, 0xFF3FA8, 0xFFC2E8), Ramp3(0x2F6B1F, 0x7CFF4F, 0xDDFFC2), Ramp3(0x8A6A1F, 0xFFD23F, 0xFFF2C2)],
           ink: RGB(0x05081A), note: "light lines on a dark ground, glow is the only fill"),
]

// MARK: the one material function

final class Swatch {
    let c: CGContext, w: Int, h: Int, u: CGFloat = 1, recipe: Recipe
    var rng: RNG
    /// Face features to check: the feature's box and a point just behind it (eye white or body).
    var face: [(name: String, box: CGRect, behind: CGPoint)] = []
    init(_ r: Recipe, _ w: Int, _ h: Int) {
        recipe = r; self.w = w; self.h = h; rng = RNG(r.name)
        c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        c.setAllowsAntialiasing(r.finish != .pixel)
    }

    func filtered(_ p: CGPath) -> CGPath {
        switch recipe.filter {
        case .none: return p
        case let .handCut(step, amp): return jitter(p, &rng, step: step * u, amp: amp * u, tension: 0.62)
        case let .crayon(amp): return jitter(p, &rng, step: 5 * u, amp: amp * u, tension: 0.9)
        case let .feltFuzz(step, amp): return jitter(p, &rng, step: step * u, amp: amp * u, tension: 1)
        case let .inkWobble(wl, amp):
            let out = CGMutablePath(), ph = rng.f(0, 100)
            for ring in rings(p, 3) {
                var acc: CGFloat = 0, pts: [CGPoint] = []
                for i in ring.indices {
                    if i > 0 { acc += (ring[i] - ring[i - 1]).length }
                    let n = (ring[(i + 1) % ring.count] - ring[(i + ring.count - 1) % ring.count]).unit.perp
                    let k = sin(acc / (wl * u) * 6.28 + ph) * 0.6 + sin(acc / (wl * u) * 15.1 + ph * 2) * 0.4
                    if i % 4 == 0 { pts.append(ring[i] + n * (k * amp * u)) }
                }
                if pts.count > 2 { out.addPath(smooth(pts)) }
            }
            return out
        case let .stencil(n):
            var s: CGPath = p
            let b = p.boundingBoxOfPath, m = CGPoint(x: b.midX, y: b.midY), reach = hypot(b.width, b.height)
            if max(b.width, b.height) > 600 * u { return p }        // a stencil holds small shapes; big grounds are masked, not cut
            for i in 0..<n {
                let a = CGFloat(i) / CGFloat(n) * .pi + 0.4 + rng.f(-0.2, 0.2), d = CGPoint.polar(a, reach), q = d.unit.perp * (3 * u)
                let bar = CGMutablePath(); bar.addLines(between: [m - d + q, m + d + q, m + d - q, m - d - q]); bar.closeSubpath()
                s = s.subtracting(bar)
            }
            return s
        case let .pixel(cell):
            let s = cell * u, b = p.boundingBoxOfPath, out = CGMutablePath()
            var y = floor(b.minY / s) * s
            while y < b.maxY { var x = floor(b.minX / s) * s
                while x < b.maxX { if p.contains(CGPoint(x: x + s / 2, y: y + s / 2)) { out.addRect(CGRect(x: x, y: y, width: s, height: s)) }; x += s }
                y += s }
            return out
        }
    }

    /// Clean path in, finished paint out. Props never draw anything else.
    func material(_ clean: CGPath, _ ramp: Ramp3, lift: CGFloat, ink: RGB) {
        let p = filtered(clean), box = p.boundingBoxOfPath, mid = CGPoint(x: box.midX, y: box.midY)
        let reach = max(box.width, box.height) * 0.6, L = lift * u
        func faceGradient(_ lo: CGFloat, _ hi: CGFloat) {
            let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: [ramp.at(hi).cg(), ramp.at(0.5).cg(), ramp.at(lo).cg()] as CFArray, locations: [0, 0.5, 1])!
            c.drawLinearGradient(g, start: mid + lightFrom * reach, end: mid - lightFrom * reach, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        switch recipe.finish {
        case .paperCut:   // the worked example's recipe, condensed
            let card = RGB(0xFFF8EA), t = 2.6 * u
            c.saveGState(); c.setShadow(offset: CGSize(width: L * 0.62, height: -L * 0.85), blur: L * 1.7, color: ink.cg(0.42))
            c.translateBy(x: -t * 0.35, y: t); c.addPath(p); c.setFillColor(ramp.base.mix(card, 0.8).cg()); c.fillPath(); c.restoreGState()
            c.saveGState(); c.translateBy(x: -t * 0.12, y: t * 0.38); c.addPath(p); c.setFillColor(ramp.base.mix(card, 0.35).cg()); c.fillPath(); c.restoreGState()
            c.saveGState(); c.addPath(p); c.clip(); faceGradient(0.4, 0.6)
            for _ in 0..<Int(box.width * box.height / 900) {       // brush streaks in the second stop
                let s = CGPoint(x: rng.f(box.minX, box.maxX), y: rng.f(box.minY, box.maxY))
                c.setStrokeColor(ramp.at(rng.f(0.3, 0.7)).cg(0.25)); c.setLineWidth(rng.f(2, 6)); c.move(to: s); c.addLine(to: s + CGPoint(x: rng.f(30, 90), y: rng.f(-6, 6))); c.strokePath()
            }
            c.restoreGState()
            c.saveGState(); c.setLineWidth(2.4 * u)
            c.translateBy(x: 1.1 * u, y: -1.3 * u); c.addPath(p); c.setStrokeColor(card.cg(0.55)); c.strokePath(); c.restoreGState()
        case .felt:
            c.saveGState(); c.setShadow(offset: CGSize(width: -lightFrom.x * L * 0.9, height: -lightFrom.y * L * 0.9), blur: L * 1.6, color: ink.cg(0.38))
            c.addPath(p); c.setFillColor(ramp.base.cg()); c.fillPath(); c.restoreGState()
            c.saveGState(); c.addPath(p); c.clip(); faceGradient(0.36, 0.62); c.setLineCap(.round)
            for _ in 0..<Int(box.width * box.height / 26) {
                let s = CGPoint(x: rng.f(box.minX, box.maxX), y: rng.f(box.minY, box.maxY))
                c.setStrokeColor((rng.chance(0.5) ? ramp.light : ramp.shadow).cg(rng.f(0.1, 0.28))); c.setLineWidth(rng.f(0.5, 1.1))
                c.move(to: s); c.addLine(to: s + .polar(rng.f(0, 6.28), rng.f(1.5, 4))); c.strokePath()
            }
            c.restoreGState()
            c.setLineWidth(0.7)
            for ring in rings(p, 2.5) { for q in ring where rng.chance(0.55) {
                c.setStrokeColor(ramp.at(rng.f(0.35, 0.6)).cg(0.7)); c.move(to: q); c.addLine(to: q + .polar(rng.f(0, 6.28), rng.f(1, 3.2))); c.strokePath() } }
            c.saveGState(); c.addPath(p); c.clip()
            // the band's inner outline lies 5 px inside the edge; the clip hides the outer one
            c.setStrokeColor(ramp.light.mix(recipe.backdrop, 0.4).cg(0.95)); c.setLineWidth(1.4 * u)
            c.addPath(p.copy(strokingWithWidth: 10 * u, lineCap: .round, lineJoin: .round, miterLimit: 2).copy(dashingWithPhase: 0, lengths: [4, 3]))
            c.strokePath(); c.restoreGState()
        case .linocut:
            let reg = CGPoint(x: rng.f(1.5, 3), y: -rng.f(1.5, 3)) * u
            c.saveGState(); c.translateBy(x: reg.x, y: reg.y); c.addPath(p); c.setFillColor(ramp.shadow.cg()); c.fillPath(); c.restoreGState()
            c.saveGState(); c.addPath(p); c.clip(); c.setFillColor(ramp.base.cg()); c.fill(box.insetBy(dx: -2, dy: -2))
            let along = lightFrom, across = along.perp, r2 = max(box.width, box.height)
            var t = -r2 / 2
            while t < r2 / 2 {
                let k = (t / (r2 / 2) + 1) / 2, s = min(max((k - 0.45) / 0.55, 0), 1), wd = s * s * (3 - 2 * s) * 2.6 * u
                if wd > 0.25 { let q = mid + along * t; c.setStrokeColor(ramp.light.mix(recipe.backdrop, 0.5).cg()); c.setLineWidth(wd)
                    c.move(to: q - across * r2); c.addLine(to: q + across * r2); c.strokePath() }
                t += 6 * u
            }
            c.setFillColor(recipe.backdrop.cg(0.85))
            for _ in 0..<Int(box.width * box.height / 900) { let r = rng.f(0.4, 1.2); c.fillEllipse(in: CGRect(x: rng.f(box.minX, box.maxX), y: rng.f(box.minY, box.maxY), width: r, height: r)) }
            c.restoreGState()
        case .crayon:
            c.saveGState(); c.addPath(p); c.clip(); c.setLineCap(.round)
            let dir = CGPoint.polar(0.9, 1), nrm = dir.perp, r2 = hypot(box.width, box.height) / 2
            var t = -r2
            while t < r2 {
                var a = -r2
                while a < r2 {
                    let len = rng.f(6, 22), q = mid + nrm * t + dir * a
                    let lit = ((q - mid).x * lightFrom.x + (q - mid).y * lightFrom.y) / reach
                    if rng.chance(0.86) {
                        c.setStrokeColor(ramp.at(0.5 + lit * 0.32 + rng.f(-0.06, 0.06)).cg(rng.f(0.55, 0.95))); c.setLineWidth(rng.f(1.6, 2.8))
                        c.move(to: q); c.addLine(to: q + dir * len); c.strokePath()
                    }
                    a += len + rng.f(0.5, 3)
                }
                t += 2.1
            }
            c.restoreGState()
            c.setStrokeColor(ramp.shadow.cg(0.8)); c.setLineWidth(2.4); c.setLineCap(.round)
            for ring in rings(p, 3) { var i = 0; while i < ring.count - 1 { if rng.chance(0.8) { c.move(to: ring[i]); c.addLine(to: ring[i + 1]); c.strokePath() }; i += 1 } }
        case .pixel:
            guard case let .pixel(cell) = recipe.filter else { return }
            let s = cell * u
            func inside(_ x: CGFloat, _ y: CGFloat) -> Bool { p.contains(CGPoint(x: x + s / 2, y: y + s / 2)) }
            var y = floor(box.minY / s) * s
            while y < box.maxY { var x = floor(box.minX / s) * s
                while x < box.maxX {
                    if inside(x, y) {
                        let edge = !inside(x - s, y) || !inside(x + s, y) || !inside(x, y - s) || !inside(x, y + s)
                        let d = CGPoint(x: x + s / 2, y: y + s / 2) - mid, lit = (d.x * lightFrom.x + d.y * lightFrom.y) / reach
                        var col = edge && lit < 0.1 ? ink : lit > 0.35 ? ramp.light : lit < -0.25 ? ramp.shadow : ramp.base   // 3 steps, no blends
                        if box.width > 600 * u {          // a big ground is not one round body: lit top row, one dithered row, then flat
                            let top = !inside(x, y + s), second = !top && !inside(x, y + 2 * s)
                            col = top ? ramp.light : second && Int((x + y) / s) % 2 == 0 ? ramp.light : ramp.base
                        }
                        c.setFillColor(col.cg()); c.fill(CGRect(x: x, y: y, width: s, height: s))
                    } else if inside(x - s, y + s) {      // light from the upper left: the shadow falls down and right
                        c.setFillColor(ink.cg(0.35)); c.fill(CGRect(x: x, y: y, width: s, height: s))   // hard one-cell drop shadow
                    }
                    x += s }
                y += s }
        case .stencil:
            c.saveGState(); c.setShadow(offset: .zero, blur: 7 * u, color: ramp.base.cg(0.55)); c.addPath(p); c.setFillColor(ramp.base.cg()); c.fillPath(); c.restoreGState()
            c.saveGState(); c.addPath(p); c.clip()
            for _ in 0..<Int(box.width * box.height / 14) {
                let q = CGPoint(x: rng.f(box.minX, box.maxX), y: rng.f(box.minY, box.maxY)), lit = ((q - mid).x * lightFrom.x + (q - mid).y * lightFrom.y) / reach
                if rng.f() < lit * 0.8 { let r = rng.f(0.5, 1.6); c.setFillColor(ramp.light.cg(0.8)); c.fillEllipse(in: CGRect(x: q.x, y: q.y, width: r, height: r)) }
                else if rng.f() < -lit * 0.6 { let r = rng.f(0.5, 1.4); c.setFillColor(ramp.shadow.cg(0.7)); c.fillEllipse(in: CGRect(x: q.x, y: q.y, width: r, height: r)) }
            }
            c.restoreGState()
        case .neon:
            c.saveGState(); c.addPath(p); c.setFillColor(ramp.shadow.cg(0.18)); c.fillPath(); c.restoreGState()
            for (wd, a, blur) in [(9.0, 0.35, 26.0), (4.0, 0.9, 10.0)] as [(CGFloat, CGFloat, CGFloat)] {
                c.saveGState(); c.setShadow(offset: .zero, blur: blur * u, color: ramp.base.cg(1))
                c.addPath(p); c.setStrokeColor(ramp.base.cg(a)); c.setLineWidth(wd * u); c.setLineJoin(.round); c.strokePath(); c.restoreGState()
            }
            c.addPath(p); c.setStrokeColor(ramp.light.cg()); c.setLineWidth(1.6 * u); c.strokePath()
        }
    }

    func render() -> CGImage {
        let W = CGFloat(w), H = CGFloat(h), labelH: CGFloat = 92
        c.setFillColor(recipe.backdrop.cg()); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
        // land from a height function (a few sines), the same constants for every recipe
        material(landPath(W) { x in let t = x / W; return labelH + (H - labelH) * (0.30 + 0.05 * sin(t * 4.2 + 0.7) + 0.015 * sin(t * 11 + 2)) },
                 recipe.ground, lift: 6, ink: recipe.ink)
        let base = labelH + (H - labelH) * 0.30
        material(blob(CGPoint(x: W * 0.20, y: base + 120), 120, 105, &rng), recipe.pigments[0], lift: 10, ink: recipe.ink)
        material(leaf(CGPoint(x: W * 0.42, y: base + 10), CGPoint(x: W * 0.50, y: base + 250), 46), recipe.pigments[1], lift: 8, ink: recipe.ink)
        // a creature from parameters: body, two eyes with pupils, one mouth
        let body = CGPoint(x: W * 0.72, y: base + 125)
        material(blob(body, 150, 120, &rng), recipe.pigments[2], lift: 12, ink: recipe.ink)
        // face ink: dark on light looks; neon draws everything as light lines on a dark ground, the face too
        let white = Ramp3(0xC9CFE0, 0xF7F6F0, 0xFFFFFF)
        let dark = recipe.finish == .neon ? Ramp3(0x6A7AA8, 0xDDE6FF, 0xFFFFFF) : Ramp3(0x101828, 0x1E2A3A, 0x3A4A66)
        for sx in [-1.0, 1.0] as [CGFloat] {
            let e = body + CGPoint(x: sx * 48, y: 36)
            material(CGPath(ellipseIn: CGRect(x: e.x - 30, y: e.y - 34, width: 60, height: 68), transform: nil), white, lift: 2, ink: recipe.ink)
            let pupil = CGRect(x: e.x - 12, y: e.y - 16, width: 26, height: 30)
            material(CGPath(ellipseIn: pupil, transform: nil), dark, lift: 0, ink: recipe.ink)
            face.append((sx < 0 ? "left pupil" : "right pupil", pupil, e + CGPoint(x: 0, y: 25)))
        }
        let mouth = CGMutablePath(); mouth.move(to: body + CGPoint(x: -34, y: -38)); mouth.addQuadCurve(to: body + CGPoint(x: 34, y: -38), control: body + CGPoint(x: 0, y: -78))
        mouth.addQuadCurve(to: body + CGPoint(x: -34, y: -38), control: body + CGPoint(x: 0, y: -52)); mouth.closeSubpath()
        material(mouth, dark, lift: 0, ink: recipe.ink)
        face.append(("mouth", mouth.boundingBoxOfPath, body + CGPoint(x: -85, y: -45)))
        // ramp stops, top right: shadow / base / light of every pigment
        for (i, r) in ([recipe.ground] + recipe.pigments).enumerated() {
            for (j, col) in [r.shadow, r.base, r.light].enumerated() {
                c.setFillColor(col.cg()); c.fill(CGRect(x: W - 250 + CGFloat(j) * 70, y: H - 52 - CGFloat(i) * 40, width: 64, height: 32))
            }
        }
        // label band
        c.setAllowsAntialiasing(true)
        let dark0 = recipe.finish == .neon
        c.setFillColor((dark0 ? RGB(0x05081A) : RGB(0xFFFFFF)).cg(1)); c.fill(CGRect(x: 0, y: 0, width: W, height: labelH))
        let text = dark0 ? RGB(0xF2F2F2) : RGB(0x1A1A1A)
        line("\(recipe.name)\(recipe.used ? "  (USED, worked example: do not ship this look again)" : "")", 30, CGPoint(x: 24, y: 50), text)
        line("filter \(recipe.filter)  ·  \(recipe.note)  ·  shadow ink \(recipe.ink.hex)", 18, CGPoint(x: 24, y: 18), text)
        return c.makeImage()!
    }
    func line(_ s: String, _ size: CGFloat, _ at: CGPoint, _ col: RGB) {
        let font = CTFontCreateWithName("Helvetica" as CFString, size, nil)
        let attr = NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font,
                                                              NSAttributedString.Key(kCTForegroundColorAttributeName as String): col.cg()])
        c.textPosition = at; CTLineDraw(CTLineCreateWithAttributedString(attr), c)
    }
}

// MARK: checks and files

func luminance(_ b: UInt8, _ g: UInt8, _ r: UInt8) -> Double {
    func lin(_ v: UInt8) -> Double { let c = Double(v) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
}
let minFaceContrast = 2.0   // WCAG contrast ratio of pupil and mouth ink against what is right behind them

/// A swatch fails if it is nearly one flat colour (nothing drew), has fewer than 6 distinct colour buckets,
/// or a face feature does not stand out from what is behind it.
func problems(_ img: CGImage, _ r: Recipe, face: [(name: String, box: CGRect, behind: CGPoint)]) -> [String] {
    let w = img.width, h = img.height
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    let d = c.data!.assumingMemoryBound(to: UInt8.self)
    let bg = (UInt8(r.backdrop.b * 255 + 0.5), UInt8(r.backdrop.g * 255 + 0.5), UInt8(r.backdrop.r * 255 + 0.5))
    var differ = 0, buckets = Set<Int>()
    for i in stride(from: 0, to: w * h * 4, by: 16) {
        if abs(Int(d[i]) - Int(bg.0)) + abs(Int(d[i + 1]) - Int(bg.1)) + abs(Int(d[i + 2]) - Int(bg.2)) > 24 { differ += 1 }
        buckets.insert(Int(d[i] >> 5) << 6 | Int(d[i + 1] >> 5) << 3 | Int(d[i + 2] >> 5))
    }
    var out: [String] = []
    if Double(differ) / Double(w * h / 4) < 0.15 { out.append("FAIL \(r.name) [empty] less than 15 % of the swatch differs from the backdrop. Fix: check the filter returns a closed path.") }
    if buckets.count < 6 { out.append("FAIL \(r.name) [flat] only \(buckets.count) colour buckets. Fix: check the ramps and the material.") }
    // CG y runs up, bitmap rows run down
    func lum(_ x: Int, _ y: Int) -> Double { let i = ((h - 1 - y) * w + x) * 4; return luminance(d[i], d[i + 1], d[i + 2]) }
    for f in face {
        var behind = 0.0
        for dy in -2...2 { for dx in -2...2 { behind += lum(Int(f.behind.x) + dx, Int(f.behind.y) + dy) / 25 } }
        var ratios: [Double] = []
        for y in Int(f.box.minY)...Int(f.box.maxY) { for x in Int(f.box.minX)...Int(f.box.maxX) {
            let l = lum(x, y); ratios.append((max(l, behind) + 0.05) / (min(l, behind) + 0.05)) } }
        ratios.sort()
        let seen = ratios[Int(Double(ratios.count - 1) * 0.8)]   // the ink, not the gaps: 80th percentile of the feature box
        if seen < minFaceContrast {
            out.append("FAIL \(r.name) [face] \(f.name) contrast \(String(format: "%.2f", seen)) against what is behind it, below \(minFaceContrast). Fix: draw face features in an ink that stands out in this look.")
        }
    }
    return out
}
func writePNG(_ img: CGImage, _ url: URL) -> Bool {
    guard let d = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { return false }
    CGImageDestinationAddImage(d, img, nil); return CGImageDestinationFinalize(d)
}

let args = Array(CommandLine.arguments.dropFirst())
if args.first == "--list" || args.first == "-h" || args.first == "--help" {
    print("styles: " + recipes.map { $0.name + ($0.used ? " (used)" : "") }.joined(separator: ", "))
    print("render one with: style_swatch <style|all> <out.png|out-folder>")
    exit(0)
}
guard args.count == 2 else { print("usage: style_swatch <style|all> <out.png|out-folder>   (--list for styles)"); exit(2) }
let chosen = args[0] == "all" ? recipes : recipes.filter { $0.name == args[0] }
guard !chosen.isEmpty else { print("no style named \(args[0]); try --list"); exit(2) }
var found: [String] = []
for r in chosen {
    let url: URL
    if args[0] == "all" {
        try? FileManager.default.createDirectory(atPath: args[1], withIntermediateDirectories: true)
        url = URL(fileURLWithPath: args[1]).appendingPathComponent("\(r.name).png")
    } else { url = URL(fileURLWithPath: args[1]) }
    let swatch = Swatch(r, 1400, 860), img = swatch.render()
    found += problems(img, r, face: swatch.face)
    if !writePNG(img, url) { found.append("FAIL \(url.path) [write] could not write the PNG. Fix: check the folder exists.") }
    else { print("wrote \(url.path)") }
}
found.forEach { print($0) }
print(found.isEmpty ? "RESULT: PASS (0 problems)" : "RESULT: FAIL (\(found.count) problems)")
exit(found.isEmpty ? 0 : 1)
