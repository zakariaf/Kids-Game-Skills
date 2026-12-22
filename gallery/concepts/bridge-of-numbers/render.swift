// Bridge of Numbers — concept mockup renderer (felt & wool style).
// Everything is drawn here with CoreGraphics + CoreText; no image assets.
//
// Build & run (example):
//   swiftc -O render.swift -o render && ./render <output-dir>
// Writes ipad.jpg (2388x1668) and iphone.jpg (2556x1179) into <output-dir>.
//
// Material language: every shape is a piece of felt — a flat colour with a
// soft bevel, a darker cut edge (thickness), a soft fabric shadow from one
// key light (top-left), fuzzy fibres on the outline, and hand stitches
// (running stitch or blanket stitch) in contrasting thread. Ropes and
// strings are twisted yarn. A global fibre texture (fine, combed grain) is laid
// over everything.
//
// Play rules the layout keeps: one unit length everywhere (tray planks look
// exactly as long as the slots they fill), touch targets of 56 pt or more,
// tray content lifted above the home indicator and clear of the side safe area.

import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

// MARK: - Small utilities

struct RNG {
    var s: UInt64
    mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func f() -> CGFloat { CGFloat(next() >> 11) / CGFloat(UInt64(1) << 53) }
    mutating func r(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * f() }
}
var rng = RNG(s: 20261222)

typealias Poly = [CGPoint]
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func add(_ a: CGPoint, _ b: CGPoint) -> CGPoint { P(a.x + b.x, a.y + b.y) }
func sub(_ a: CGPoint, _ b: CGPoint) -> CGPoint { P(a.x - b.x, a.y - b.y) }
func mul(_ a: CGPoint, _ k: CGFloat) -> CGPoint { P(a.x * k, a.y * k) }
func len(_ a: CGPoint) -> CGFloat { (a.x * a.x + a.y * a.y).squareRoot() }
func norm(_ a: CGPoint) -> CGPoint { let l = max(len(a), 1e-6); return P(a.x / l, a.y / l) }
func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { P(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t) }

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: a)
}
/// k > 0 lightens toward white, k < 0 darkens toward black.
func shade(_ c: CGColor, _ k: CGFloat, alpha: CGFloat? = nil) -> CGColor {
    let comps = c.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)!.components!
    var out = [CGFloat](repeating: 0, count: 3)
    for i in 0..<3 {
        out[i] = k >= 0 ? comps[i] + (1 - comps[i]) * k : comps[i] * (1 + k)
    }
    return CGColor(srgbRed: out[0], green: out[1], blue: out[2], alpha: alpha ?? comps[3])
}

// MARK: - Polygon helpers (design space: y grows downward)

func pathOf(_ p: Poly, closed: Bool = true) -> CGPath {
    let m = CGMutablePath()
    guard let f = p.first else { return m }
    m.move(to: f)
    for q in p.dropFirst() { m.addLine(to: q) }
    if closed { m.closeSubpath() }
    return m
}
func signedArea(_ p: Poly) -> CGFloat {
    var a: CGFloat = 0
    for i in 0..<p.count { let q = p[i], r = p[(i + 1) % p.count]; a += q.x * r.y - r.x * q.y }
    return a / 2
}
func resample(_ p: Poly, _ step: CGFloat, closed: Bool = true) -> Poly {
    var pts = p
    if closed, let f = p.first { pts.append(f) }
    var out: Poly = []
    guard pts.count > 1 else { return pts }
    var carry: CGFloat = 0
    out.append(pts[0])
    for i in 0..<(pts.count - 1) {
        let a = pts[i], b = pts[i + 1]
        let L = len(sub(b, a))
        var t = step - carry
        while t <= L { out.append(lerp(a, b, t / L)); t += step }
        carry = L - (t - step)
    }
    if closed, out.count > 1, len(sub(out.last!, out[0])) < step * 0.5 { out.removeLast() }
    return out
}
func normals(_ p: Poly, closed: Bool = true) -> [CGPoint] {
    let sgn: CGFloat = closed && signedArea(p) < 0 ? -1 : 1
    var out: [CGPoint] = []
    for i in 0..<p.count {
        let a = closed ? p[(i - 1 + p.count) % p.count] : p[max(i - 1, 0)]
        let b = closed ? p[(i + 1) % p.count] : p[min(i + 1, p.count - 1)]
        let t = norm(sub(b, a))
        out.append(P(t.y * sgn, -t.x * sgn))
    }
    return out
}
func offsetPoly(_ p: Poly, _ d: CGFloat, closed: Bool = true) -> Poly {
    let n = normals(p, closed: closed)
    return p.indices.map { add(p[$0], mul(n[$0], d)) }
}
func rrect(_ r: CGRect, _ rad: CGFloat, per: Int = 10) -> Poly {
    let rad = min(rad, r.width / 2, r.height / 2)
    var out: Poly = []
    let cs: [(CGFloat, CGFloat, CGFloat)] = [
        (r.maxX - rad, r.minY + rad, -.pi / 2), (r.maxX - rad, r.maxY - rad, 0),
        (r.minX + rad, r.maxY - rad, .pi / 2), (r.minX + rad, r.minY + rad, .pi)]
    for (cx, cy, a0) in cs {
        for k in 0...per {
            let a = a0 + CGFloat(k) / CGFloat(per) * .pi / 2
            out.append(P(cx + cos(a) * rad, cy + sin(a) * rad))
        }
    }
    return out
}
func ellipse(_ c: CGPoint, _ rx: CGFloat, _ ry: CGFloat, n: Int = 120, wob: CGFloat = 0, rot: CGFloat = 0) -> Poly {
    let ph1 = rng.r(0, 6.28), ph2 = rng.r(0, 6.28)
    return (0..<n).map { i in
        let a = CGFloat(i) / CGFloat(n) * 2 * .pi
        let w = 1 + wob * (sin(a * 3 + ph1) * 0.6 + sin(a * 5 + ph2) * 0.4)
        let x = cos(a) * rx * w, y = sin(a) * ry * w
        return P(c.x + x * cos(rot) - y * sin(rot), c.y + x * sin(rot) + y * cos(rot))
    }
}
/// Outline of a union of circles, star-shaped around `c`.
func circlesUnion(_ c: CGPoint, _ circles: [(CGPoint, CGFloat)], n: Int = 220) -> Poly {
    (0..<n).map { i in
        let a = CGFloat(i) / CGFloat(n) * 2 * .pi
        let d = P(cos(a), sin(a))
        var best: CGFloat = 0
        for (q, r) in circles {
            let m = sub(c, q)
            let b = m.x * d.x + m.y * d.y
            let cc = m.x * m.x + m.y * m.y - r * r
            let disc = b * b - cc
            if disc >= 0 { best = max(best, -b + disc.squareRoot()) }
        }
        return add(c, mul(d, best))
    }
}
/// Outline of a union of shapes given as an inside test, star-shaped around `c`.
func unionOutline(_ c: CGPoint, maxR: CGFloat, n: Int = 360, _ inside: (CGPoint) -> Bool) -> Poly {
    (0..<n).map { i in
        let a = CGFloat(i) / CGFloat(n) * 2 * .pi
        let d = P(cos(a), sin(a))
        var r = maxR
        while r > 0 && !inside(add(c, mul(d, r))) { r -= 0.35 }
        return add(c, mul(d, r))
    }
}
func sdRoundRect(_ p: CGPoint, _ r: CGRect, _ rad: CGFloat) -> CGFloat {
    let qx = abs(p.x - r.midX) - (r.width / 2 - rad), qy = abs(p.y - r.midY) - (r.height / 2 - rad)
    return len(P(max(qx, 0), max(qy, 0))) + min(max(qx, qy), 0) - rad
}
func sdCapsule(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint, _ r: CGFloat) -> CGFloat {
    let pa = sub(p, a), ba = sub(b, a)
    let h = max(0, min(1, (pa.x * ba.x + pa.y * ba.y) / (ba.x * ba.x + ba.y * ba.y)))
    return len(sub(pa, mul(ba, h))) - r
}
func quadPts(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, n: Int = 60) -> Poly {
    (0...n).map { i in
        let t = CGFloat(i) / CGFloat(n)
        return add(add(mul(a, (1 - t) * (1 - t)), mul(c, 2 * (1 - t) * t)), mul(b, t * t))
    }
}
func rotatePoly(_ p: Poly, _ c: CGPoint, _ ang: CGFloat) -> Poly {
    p.map { q in let d = sub(q, c); return P(c.x + d.x * cos(ang) - d.y * sin(ang), c.y + d.x * sin(ang) + d.y * cos(ang)) }
}

// MARK: - Renderer

final class Painter {
    let ctx: CGContext
    let S: CGFloat // pixels per design unit
    init(ctx: CGContext, S: CGFloat) { self.ctx = ctx; self.S = S }

    func shadow(_ dx: CGFloat, _ dy: CGFloat, _ blur: CGFloat, _ col: CGColor) {
        ctx.setShadow(offset: CGSize(width: dx * S, height: -dy * S), blur: blur * S, color: col)
    }
    func fill(_ path: CGPath, _ col: CGColor) { ctx.addPath(path); ctx.setFillColor(col); ctx.fillPath() }

    // Thread: stitches as short segments, with a shadow, body and a glint.
    func thread(_ segs: [(CGPoint, CGPoint)], _ col: CGColor, _ w: CGFloat) {
        guard !segs.isEmpty else { return }
        let sh = CGMutablePath(), body = CGMutablePath(), hi = CGMutablePath()
        for (a, b) in segs {
            sh.move(to: add(a, P(w * 0.45, w * 0.6))); sh.addLine(to: add(b, P(w * 0.45, w * 0.6)))
            body.move(to: a); body.addLine(to: b)
            let a2 = lerp(a, b, 0.22), b2 = lerp(a, b, 0.7)
            hi.move(to: add(a2, P(-w * 0.18, -w * 0.22))); hi.addLine(to: add(b2, P(-w * 0.18, -w * 0.22)))
        }
        ctx.setLineCap(.round)
        ctx.addPath(sh); ctx.setStrokeColor(rgb(0x1E1626, 0.28)); ctx.setLineWidth(w * 1.15); ctx.strokePath()
        ctx.addPath(body); ctx.setStrokeColor(col); ctx.setLineWidth(w); ctx.strokePath()
        ctx.addPath(hi); ctx.setStrokeColor(shade(col, 0.5, alpha: 0.75)); ctx.setLineWidth(w * 0.32); ctx.strokePath()
    }
    func runningStitch(_ p: Poly, closed: Bool = true, on: CGFloat = 9, off: CGFloat = 6, _ col: CGColor, w: CGFloat = 2.4) {
        let r = resample(p, on + off, closed: closed)
        var segs: [(CGPoint, CGPoint)] = []
        let n = closed ? r.count : r.count - 1
        if n <= 0 { return }
        for i in 0..<n {
            let a = r[i], b = r[(i + 1) % r.count]
            segs.append((a, lerp(a, b, on / (on + off))))
        }
        thread(segs, col, w)
    }
    func blanketStitch(_ p: Poly, spacing: CGFloat = 11, depth: CGFloat = 8, _ col: CGColor, w: CGFloat = 2.2) {
        let r = resample(offsetPoly(p, 0.6), spacing)
        let n = normals(r)
        var segs: [(CGPoint, CGPoint)] = []
        for i in 0..<r.count {
            segs.append((r[i], sub(r[i], mul(n[i], depth))))
            segs.append((r[i], r[(i + 1) % r.count]))
        }
        thread(segs, col, w)
    }

    enum Stitch { case none, running(CGColor), blanket(CGColor) }

    /// A piece of felt.
    func felt(_ p: Poly, _ col: CGColor, thick: CGFloat = 4, elev: CGFloat = 6, blur: CGFloat? = nil,
              stitch: Stitch = .none, inset: CGFloat = 7, fuzz: CGFloat = 1, shadowAlpha: CGFloat = 0.34, nap napK: CGFloat = 1) {
        let path = pathOf(p)
        // cut edge + soft fabric shadow
        ctx.saveGState()
        if elev > 0 { shadow(elev * 0.55, elev, blur ?? elev * 1.6 + 3, rgb(0x241A2E, shadowAlpha)) }
        var t = CGAffineTransform(translationX: thick * 0.35, y: thick)
        if let edge = path.copy(using: &t) { fill(edge, shade(col, -0.3)) }
        ctx.restoreGState()
        // top face
        fill(path, col)
        // soft bevel + key light
        ctx.saveGState()
        ctx.addPath(path); ctx.clip()
        let bb = path.boundingBox
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [
            rgb(0xFFFBEF, 0.20), rgb(0xFFFFFF, 0.0), rgb(0x1A1020, 0.16)] as CFArray, locations: [0, 0.45, 1])!
        ctx.drawLinearGradient(g, start: P(bb.minX, bb.minY), end: P(bb.minX + bb.width * 0.35, bb.maxY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.addPath(path); ctx.setStrokeColor(shade(col, -0.35, alpha: 0.35)); ctx.setLineWidth(5); ctx.strokePath()
        var t2 = CGAffineTransform(translationX: 2.2, y: 2.6)
        if let hp = path.copy(using: &t2) {
            ctx.addPath(path); ctx.addPath(hp); ctx.setFillColor(shade(col, 0.45, alpha: 0.35)); ctx.fillPath(using: .evenOdd)
        }
        ctx.restoreGState()
        // nap and pilling on big pieces, so large areas read as wool felt, not card
        let bbN = path.boundingBox
        if napK > 0 && min(bbN.width, bbN.height) >= 90 {
            nap(path, light: shade(col, 0.32, alpha: 0.30), dark: shade(col, -0.32, alpha: 0.24), amount: napK)
        }
        // fuzzy fibres along the edge. Real felt is uneven: density drifts along
        // the edge, most fibres are short and lean or curl, a few stray long ones.
        // Tiny shapes (droplets, eyes, petals) get none: on them fuzz reads as spikes.
        let bb0 = path.boundingBox
        let minDim = min(bb0.width, bb0.height)
        if fuzz > 0 && minDim >= 26 {
            // big silhouettes (hills, cliffs, tray, wool) get longer, denser halo fibres
            let sizeK = (0.45 + 0.55 * min(1, minDim / 140)) * (1 + 0.9 * max(0, min(1, (minDim - 140) / 260)))
            let r = resample(p, 1.0)
            let n = normals(r)
            let light = CGMutablePath(), dark = CGMutablePath(), stray = CGMutablePath()
            let ph1 = rng.r(0, 6.28), ph2 = rng.r(0, 6.28)
            var i = 0
            while i < r.count {
                let s = CGFloat(i)
                let dens = 0.5 + 0.5 * sin(s * 0.045 + ph1) * sin(s * 0.017 + ph2) // 0..1, drifts along edge
                let L = (0.6 + 4.2 * pow(rng.f(), 2.4)) * sizeK * (0.6 + 0.6 * dens)
                let lean = rng.r(-1.25, 1.25)
                let nn = P(n[i].x * cos(lean) - n[i].y * sin(lean), n[i].x * sin(lean) + n[i].y * cos(lean))
                let a = sub(r[i], mul(n[i], rng.r(0.3, 2.2)))
                let longOne = rng.f() < 0.05
                let b = add(r[i], mul(nn, longOne ? L * 2.1 + 2 : L))
                let curl = P(-nn.y, nn.x)
                let ctrl = add(lerp(a, b, 0.55), mul(curl, rng.r(-0.7, 0.7) * len(sub(b, a))))
                let target = longOne ? stray : (rng.f() < 0.3 ? dark : light)
                target.move(to: a); target.addQuadCurve(to: b, control: ctrl)
                i += max(1, Int((rng.r(1.0, 4.5) / fuzz) / (0.35 + dens)))
            }
            ctx.setLineCap(.round)
            ctx.addPath(light); ctx.setStrokeColor(shade(col, 0.16, alpha: 0.65)); ctx.setLineWidth(0.75); ctx.strokePath()
            ctx.addPath(dark); ctx.setStrokeColor(shade(col, -0.2, alpha: 0.5)); ctx.setLineWidth(0.6); ctx.strokePath()
            ctx.addPath(stray); ctx.setStrokeColor(shade(col, 0.08, alpha: 0.6)); ctx.setLineWidth(0.55); ctx.strokePath()
        }
        switch stitch {
        case .none: break
        case .running(let c): runningStitch(offsetPoly(p, -inset), c)
        case .blanket(let c): blanketStitch(p, depth: inset, c)
        }
    }

    /// Felt nap: short curly surface fibres in a lighter and a darker tone, plus
    /// small pills (fuzz balls), clipped to `path`. Density scales with area.
    func nap(_ path: CGPath, light: CGColor, dark: CGColor, amount: CGFloat = 1, pills: CGFloat = 1) {
        let bb = path.boundingBox
        let area = bb.width * bb.height
        ctx.saveGState(); ctx.addPath(path); ctx.clip()
        ctx.setLineCap(.round)
        let lp = CGMutablePath(), dp = CGMutablePath()
        let n = Int(area / 46 * amount)
        for i in 0..<n {
            let a = P(rng.r(bb.minX, bb.maxX), rng.r(bb.minY, bb.maxY))
            let ang = rng.r(0, 2 * .pi), L = rng.r(3, 8.5)
            let b = add(a, P(cos(ang) * L, sin(ang) * L))
            let ctrl = add(lerp(a, b, 0.5), P(rng.r(-2.8, 2.8), rng.r(-2.8, 2.8)))
            let t = i % 5 < 3 ? lp : dp
            t.move(to: a); t.addQuadCurve(to: b, control: ctrl)
        }
        ctx.addPath(lp); ctx.setStrokeColor(light); ctx.setLineWidth(0.7); ctx.strokePath()
        ctx.addPath(dp); ctx.setStrokeColor(dark); ctx.setLineWidth(0.6); ctx.strokePath()
        // pills: a soft dark base, a light ball and a few stray hairs each
        let pb = CGMutablePath(), pt = CGMutablePath(), ph = CGMutablePath()
        let np = Int(area / 850 * amount * pills)
        for _ in 0..<np {
            let q = P(rng.r(bb.minX, bb.maxX), rng.r(bb.minY, bb.maxY))
            let r = rng.r(1.1, 2.6)
            pb.addEllipse(in: CGRect(x: q.x - r + 0.6, y: q.y - r + 0.9, width: 2 * r, height: 2 * r))
            pt.addEllipse(in: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r))
            for _ in 0..<3 {
                let a = rng.r(0, 2 * .pi)
                ph.move(to: add(q, P(cos(a) * r * 0.6, sin(a) * r * 0.6)))
                ph.addLine(to: add(q, P(cos(a) * r * 2.1, sin(a) * r * 2.1)))
            }
        }
        ctx.addPath(pb); ctx.setFillColor(dark); ctx.fillPath()
        ctx.addPath(pt); ctx.setFillColor(light); ctx.fillPath()
        ctx.addPath(ph); ctx.setStrokeColor(light); ctx.setLineWidth(0.45); ctx.strokePath()
        ctx.restoreGState()
    }

    /// Fine fibre fuzz for big backdrops: many very short hairs at random
    /// angles plus soft specks, evenly spread, clipped to `path`. No long
    /// strands, so it never reads as streaks, creases or ripples.
    func fuzz(_ path: CGPath, light: CGColor, dark: CGColor, amount: CGFloat = 1) {
        let bb = path.boundingBox
        ctx.saveGState(); ctx.addPath(path); ctx.clip()
        ctx.setLineCap(.round)
        let lp = CGMutablePath(), dp = CGMutablePath(), sp = CGMutablePath()
        let n = Int(bb.width * bb.height / 30 * amount)
        for i in 0..<n {
            let a = P(rng.r(bb.minX, bb.maxX), rng.r(bb.minY, bb.maxY))
            let ang = rng.r(0, 2 * .pi), L = rng.r(1.2, 3.6)
            let b = add(a, P(cos(ang) * L, sin(ang) * L))
            let ctrl = add(lerp(a, b, 0.5), P(rng.r(-1.2, 1.2), rng.r(-1.2, 1.2)))
            let t = i % 3 == 0 ? dp : lp
            t.move(to: a); t.addQuadCurve(to: b, control: ctrl)
            if i % 9 == 0 {
                let r = rng.r(0.5, 1.1)
                sp.addEllipse(in: CGRect(x: a.x - r, y: a.y - r, width: 2 * r, height: 2 * r))
            }
        }
        ctx.addPath(lp); ctx.setStrokeColor(light); ctx.setLineWidth(0.55); ctx.strokePath()
        ctx.addPath(dp); ctx.setStrokeColor(dark); ctx.setLineWidth(0.5); ctx.strokePath()
        ctx.addPath(sp); ctx.setFillColor(light); ctx.fillPath()
        ctx.restoreGState()
    }

    /// A curly yarn loop (a small spiral), for sheep wool.
    func curl(_ q: CGPoint, r: CGFloat, rot: CGFloat, _ col: CGColor, w: CGFloat) {
        var pts: Poly = []
        for j in 0...28 {
            let t = CGFloat(j) / 28
            let a = rot + t * 2 * .pi * 1.2
            let rr = r * (0.18 + 0.82 * t)
            pts.append(add(q, P(cos(a) * rr, sin(a) * rr)))
        }
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.addPath(pathOf(pts.map { add($0, P(w * 0.35, w * 0.55)) }, closed: false))
        ctx.setStrokeColor(shade(col, -0.4, alpha: 0.55)); ctx.setLineWidth(w * 1.1); ctx.strokePath()
        yarn(pts, col, w: w, shadowOn: false)
    }

    /// Twisted yarn along an open polyline.
    func yarn(_ pts: Poly, _ col: CGColor, w: CGFloat = 7, shadowOn: Bool = true) {
        let path = pathOf(pts, closed: false)
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        if shadowOn {
            ctx.saveGState(); shadow(3, 5, 6, rgb(0x241A2E, 0.32))
            ctx.addPath(path); ctx.setStrokeColor(col); ctx.setLineWidth(w); ctx.strokePath()
            ctx.restoreGState()
        }
        ctx.addPath(path); ctx.setStrokeColor(col); ctx.setLineWidth(w); ctx.strokePath()
        let r = resample(pts, w * 0.62, closed: false)
        let n = normals(r, closed: false)
        let tw = CGMutablePath()
        for i in 0..<r.count {
            let t = P(-n[i].y, n[i].x)
            tw.move(to: add(add(r[i], mul(n[i], w * 0.42)), mul(t, -w * 0.28)))
            tw.addLine(to: add(add(r[i], mul(n[i], -w * 0.42)), mul(t, w * 0.28)))
        }
        ctx.addPath(tw); ctx.setStrokeColor(shade(col, -0.35, alpha: 0.55)); ctx.setLineWidth(max(w * 0.16, 0.8)); ctx.strokePath()
        let hl = pts.map { add($0, P(-w * 0.12, -w * 0.2)) }
        ctx.addPath(pathOf(hl, closed: false)); ctx.setStrokeColor(shade(col, 0.45, alpha: 0.45)); ctx.setLineWidth(w * 0.22); ctx.strokePath()
    }

    /// Embroidered (satin-stitch) digit centred at c.
    func digit(_ s: String, _ c: CGPoint, size: CGFloat, _ col: CGColor) {
        let font = CTFontCreateWithName("ArialRoundedMTBold" as CFString, size, nil)
        let chars = Array(s.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: chars.count)
        CTFontGetGlyphsForCharacters(font, chars, &glyphs, chars.count)
        var flip = CGAffineTransform(scaleX: 1, y: -1)
        guard let gp = CTFontCreatePathForGlyph(font, glyphs[0], &flip) else { return }
        let bb = gp.boundingBox
        var mv = CGAffineTransform(translationX: c.x - bb.midX, y: c.y - bb.midY)
        let path = gp.copy(using: &mv)!
        ctx.saveGState(); shadow(1.6, 2.4, 3, rgb(0x1A1020, 0.4)); fill(path, col); ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(path); ctx.clip()
        let b2 = path.boundingBox
        let hatch = CGMutablePath(), hatch2 = CGMutablePath()
        let sp: CGFloat = max(size * 0.03, 1.6)
        var k = 0
        var x = b2.minX - b2.height
        while x < b2.maxX + b2.height {
            let h = k % 2 == 0 ? hatch : hatch2
            h.move(to: P(x, b2.maxY + 2)); h.addLine(to: P(x + b2.height * 0.55, b2.minY - 2))
            x += sp; k += 1
        }
        ctx.addPath(hatch); ctx.setStrokeColor(shade(col, 0.28, alpha: 0.55)); ctx.setLineWidth(sp * 0.45); ctx.strokePath()
        ctx.addPath(hatch2); ctx.setStrokeColor(shade(col, -0.25, alpha: 0.45)); ctx.setLineWidth(sp * 0.35); ctx.strokePath()
        ctx.addPath(path); ctx.setStrokeColor(shade(col, -0.45, alpha: 0.7)); ctx.setLineWidth(size * 0.035); ctx.strokePath()
        ctx.restoreGState()
    }

    /// A sewn-on button with thread cross.
    func button(_ c: CGPoint, r: CGFloat, _ col: CGColor, threadCol: CGColor) {
        ctx.saveGState(); shadow(1.5, 2.5, 3, rgb(0x1A1020, 0.4))
        fill(pathOf(ellipse(c, r, r, n: 48)), col); ctx.restoreGState()
        ctx.saveGState(); ctx.addPath(pathOf(ellipse(c, r, r, n: 48))); ctx.clip()
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [shade(col, 0.45, alpha: 1), col, shade(col, -0.3, alpha: 1)] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(g, start: P(c.x - r, c.y - r), end: P(c.x + r, c.y + r), options: [])
        ctx.restoreGState()
        ctx.addPath(pathOf(ellipse(c, r * 0.72, r * 0.72, n: 48))); ctx.setStrokeColor(shade(col, -0.3, alpha: 0.6)); ctx.setLineWidth(r * 0.1); ctx.strokePath()
        let o = r * 0.26
        let holes = [P(c.x - o, c.y - o), P(c.x + o, c.y - o), P(c.x - o, c.y + o), P(c.x + o, c.y + o)]
        for h in holes { fill(pathOf(ellipse(h, r * 0.11, r * 0.11, n: 16)), shade(col, -0.55)) }
        thread([(holes[0], holes[3]), (holes[1], holes[2])], threadCol, r * 0.16)
    }

    /// French knots / wool curls inside a clip path.
    func knots(in clip: CGPath, _ col: CGColor, spacing: CGFloat, r: CGFloat) {
        ctx.saveGState(); ctx.addPath(clip); ctx.clip()
        let bb = clip.boundingBox
        var y = bb.minY + 2
        var row = 0
        while y < bb.maxY + r {
            var x = bb.minX + (row % 2 == 0 ? 0 : spacing / 2)
            while x < bb.maxX + r {
                let q = P(x + rng.r(-spacing * 0.2, spacing * 0.2), y + rng.r(-spacing * 0.2, spacing * 0.2))
                let rr = r * rng.r(0.8, 1.15)
                fill(pathOf(ellipse(add(q, P(rr * 0.25, rr * 0.35)), rr, rr, n: 20)), shade(col, -0.3, alpha: 0.55))
                fill(pathOf(ellipse(q, rr, rr, n: 20)), col)
                let arc = CGMutablePath()
                arc.addArc(center: q, radius: rr * 0.55, startAngle: .pi * 0.95, endAngle: .pi * 1.65, clockwise: false)
                ctx.addPath(arc); ctx.setStrokeColor(shade(col, 0.55, alpha: 0.8)); ctx.setLineWidth(rr * 0.3); ctx.setLineCap(.round); ctx.strokePath()
                x += spacing
            }
            y += spacing * 0.87; row += 1
        }
        ctx.restoreGState()
    }
}

// MARK: - Fibre texture (grey, 0.5 = neutral)

func hash2(_ x: Int, _ y: Int, _ seed: Int) -> Float {
    var h = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263 &+ seed &* 1442695041)
    h = (h ^ (h >> 13)) &* 1274126177
    h = h ^ (h >> 16)
    return Float(h & 0xFFFF) / 65535
}
func vnoise(_ x: Float, _ y: Float, _ seed: Int) -> Float {
    let xi = Int(floorf(x)), yi = Int(floorf(y))
    let fx = x - floorf(x), fy = y - floorf(y)
    let sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy)
    let a = hash2(xi, yi, seed), b = hash2(xi + 1, yi, seed), c = hash2(xi, yi + 1, seed), d = hash2(xi + 1, yi + 1, seed)
    return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy
}
func fibreTexture(w: Int, h: Int, S: CGFloat) -> CGImage {
    // Mostly fine, high-frequency grain; only a whisper of large-scale mottling
    // (large blotches read as clouds/watercolour, not felt).
    var buf = [UInt8](repeating: 128, count: w * h)
    let s = Float(S)
    for y in 0..<h {
        for x in 0..<w {
            let fx = Float(x) / s, fy = Float(y) / s
            var v: Float = 0
            v += (vnoise(fx / 1.6, fy / 1.6, 4) - 0.5) * 0.09   // fine grain kept low: visible nap carries the felt
            v += (vnoise(fx / 5.0, fy / 3.0, 1) - 0.5) * 0.14
            v += (vnoise(fx / 9.0, fy / 9.0, 7) - 0.5) * 0.12   // felt density mottling
            v += (vnoise(fx / 40.0, fy / 40.0, 3) - 0.5) * 0.07
            buf[y * w + x] = UInt8(max(0, min(255, 128 + v * 150)))
        }
    }
    let cs = CGColorSpaceCreateDeviceGray()
    let g = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: cs, bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    g.setLineCap(.round)
    var r = RNG(s: 99)
    // 1) loose curly fibres, sparse
    let count = Int(CGFloat(w * h) / (S * S * 70))
    for pass in 0..<2 {
        let path = CGMutablePath()
        for _ in 0..<(count / 2) {
            let a = P(r.r(0, CGFloat(w)), r.r(0, CGFloat(h)))
            let ang = r.r(0, 2 * .pi), L = r.r(3, 10) * S
            let b = add(a, P(cos(ang) * L, sin(ang) * L))
            path.move(to: a)
            path.addQuadCurve(to: b, control: add(lerp(a, b, 0.5), P(r.r(-3, 3) * S, r.r(-3, 3) * S)))
        }
        g.addPath(path)
        g.setStrokeColor(gray: pass == 0 ? 1 : 0, alpha: 0.08)
        g.setLineWidth(max(0.5 * S, 0.7))
        g.strokePath()
    }
    // 2) fine directional grain: many short fibres combed roughly one way
    let grain = Int(CGFloat(w * h) / (S * S * 4))
    for pass in 0..<2 {
        let path = CGMutablePath()
        for _ in 0..<(grain / 2) {
            let a = P(r.r(0, CGFloat(w)), r.r(0, CGFloat(h)))
            let ang = -0.18 + r.r(-0.3, 0.3), L = r.r(1.5, 6) * S
            let b = add(a, P(cos(ang) * L, sin(ang) * L))
            path.move(to: a)
            path.addQuadCurve(to: b, control: add(lerp(a, b, 0.5), P(0, r.r(-0.8, 0.8) * S)))
        }
        g.addPath(path)
        g.setStrokeColor(gray: pass == 0 ? 1 : 0, alpha: 0.07)
        g.setLineWidth(max(0.32 * S, 0.6))
        g.strokePath()
    }
    return g.makeImage()!
}

// MARK: - Palette

let plankCol: [Int: UInt32] = [1: 0xE25A53, 2: 0xF08B3B, 3: 0xF3C443, 4: 0x4DB596, 5: 0x4C8FD8, 6: 0x9B6FCB]
let cream = rgb(0xF6EEDB)
let ink = rgb(0x2C3550)

// MARK: - Scene

func render(pxW: Int, pxH: Int, out: String, phone: Bool) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: pxW, height: pxH, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let S = CGFloat(pxH) / 1000
    let W = CGFloat(pxW) / S
    let pt = Painter(ctx: ctx, S: S)
    rng = RNG(s: 20261222)

    ctx.saveGState()
    ctx.translateBy(x: 0, y: CGFloat(pxH)); ctx.scaleBy(x: S, y: -S)
    ctx.interpolationQuality = .high

    // Layout. Design space is 1000 units tall.
    //   iPhone (2556x1179 @3x = 852x393 pt): 1 unit = 0.393 pt, so 56 pt = 142 units.
    //   iPad   (2388x1668 @2x = 1194x834 pt): 1 unit = 0.834 pt, so 56 pt = 67 units.
    // `u` is THE unit length: bridge slots, placed planks and tray planks all use it,
    // so a child can compare lengths by eye.
    let u: CGFloat = phone ? 118 : 86
    let c = W / 2
    let gapL = c - 3.5 * u, gapR = c + 3.5 * u
    let cliffTop: CGFloat = phone ? 478 : 590
    let ph: CGFloat = 0.8 * u                // plank height on the bridge
    let deckTop = cliffTop - 8               // deck is level with the grass: the sheep walks onto it
    let deckBottom = deckTop + ph
    // The tray is an inset panel with a full stitched border: it ends above the
    // home indicator and hugs its row of planks (no empty band under them).
    let trayY: CGFloat = phone ? 738 : 798
    let trayBottom: CGFloat = phone ? 944 : 988
    let margin: CGFloat = phone ? 150 : 70   // phone: landscape side safe area (~59 pt)
    let safeBottom: CGFloat = phone ? 53 : 24 // home-indicator inset (21 pt iPhone, 20 pt iPad)
    let goR: CGFloat = phone ? 72 : 58        // play button: 57 pt / 97 pt across, inside the tray's stitched border
    let th: CGFloat = phone ? 144 : 80        // tray plank height: 57 pt iPhone / 67 pt iPad
    // tray row above the home indicator. iPad: centred in the tray. iPhone: the
    // tray is docked full width to the bottom edge, the row sits just above the
    // home-indicator inset.
    let rowCY = phone ? 850 : (trayY + trayBottom) / 2
    precondition(rowCY + max(goR, th / 2) <= 1000 - safeBottom, "tray row in the home-indicator area")
    let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

    // Sky
    let sky = CGGradient(colorsSpace: sRGB, colors: [rgb(0x86BFD6), rgb(0xBADBE0), rgb(0xE9EFD9)] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(sky, start: P(0, 0), end: P(0, 560), options: [.drawsAfterEndLocation])
    // phone: the sun sits in the open sky between the home button and the sign,
    // clear of the left tree's crown
    let sun = phone ? P(590, 106) : P(margin + 250, 165)
    let sk: CGFloat = phone ? 0.82 : 1
    let glow = CGGradient(colorsSpace: sRGB, colors: [rgb(0xFFF4D0, 0.75), rgb(0xFFF4D0, 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: sun, startRadius: 0, endCenter: sun, endRadius: 420, options: [])
    // the sky is a felt backdrop too: a fine, even fibre fuzz (no long strands,
    // which read as creases or ripples)
    let skyRect = pathOf(rrect(CGRect(x: 0, y: 0, width: W, height: 620), 0))
    pt.fuzz(skyRect, light: rgb(0xFFFFFF, 0.16), dark: rgb(0x2E5A6E, 0.07), amount: 1.6)

    // Sun: felt disc, stitched rays, yarn spiral
    do {
        var rays: [(CGPoint, CGPoint)] = []
        for i in 0..<14 {
            let a = CGFloat(i) / 14 * 2 * .pi + 0.1
            let d = P(cos(a), sin(a))
            rays.append((add(sun, mul(d, 84 * sk)), add(sun, mul(d, (i % 2 == 0 ? 118 : 104) * sk))))
        }
        pt.thread(rays, rgb(0xF2A63A), 4)
        pt.felt(ellipse(sun, 66 * sk, 66 * sk, wob: 0.02), rgb(0xF7C951), thick: 3, elev: 4, stitch: .blanket(rgb(0xE8892E)), inset: 9)
        var sp: Poly = []
        for i in 0..<120 { let a = CGFloat(i) * 0.13; let r = (4 + CGFloat(i) * 0.36) * sk; sp.append(add(sun, P(cos(a) * r, sin(a) * r))) }
        pt.yarn(sp, rgb(0xF5B23C), w: 5, shadowOn: false)
    }

    // Clouds
    func cloud(_ c0: CGPoint, _ k: CGFloat) {
        let cs: [(CGPoint, CGFloat)] = [(P(c0.x - 58 * k, c0.y + 8 * k), 34 * k), (P(c0.x - 15 * k, c0.y - 14 * k), 46 * k),
                                        (P(c0.x + 35 * k, c0.y - 2 * k), 38 * k), (P(c0.x + 72 * k, c0.y + 12 * k), 26 * k),
                                        (P(c0.x, c0.y + 18 * k), 34 * k)]
        let poly = circlesUnion(P(c0.x, c0.y + 4 * k), cs)
        pt.felt(poly, rgb(0xFBF8F0), thick: 3, elev: 6, blur: 14, stitch: .running(rgb(0xA9C8D6)), inset: 9, fuzz: 0.55, shadowAlpha: 0.2)
    }
    if !phone { cloud(P(W * 0.33, 250), 0.8) }   // phone: no room beside the sign and dragged plank
    cloud(P(W * 0.73, 175), 1.0)
    cloud(P(W * (phone ? 0.9 : 0.93), 320), 0.62)

    // Hills — far and mid, softer and lower contrast with distance
    func hill(base: CGFloat, amp: CGFloat, freq: CGFloat, phase: CGFloat, col: CGColor, thread: CGColor, elev: CGFloat) -> Poly {
        var top: Poly = []
        var x: CGFloat = -30
        while x <= W + 30 {
            let y = base - amp * (0.6 * sin(x * freq + phase) + 0.4 * sin(x * freq * 2.3 + phase * 1.7))
            top.append(P(x, y)); x += 6
        }
        let poly = top + [P(W + 30, 900), P(-30, 900)]
        // the layer lies ON the sky felt: a soft contact shadow all round its edge
        ctx.saveGState(); pt.shadow(0, -2, 10, rgb(0x1E3A48, 0.3)); pt.fill(pathOf(poly), col); ctx.restoreGState()
        pt.felt(poly, col, thick: 4, elev: elev, blur: 16, fuzz: 1.3, shadowAlpha: 0.3)
        // cut edge: a darker hairline on the very edge, then a lit felt thickness band
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.addPath(pathOf(top.map { add($0, P(0, 1.2)) }, closed: false)); ctx.setStrokeColor(shade(col, -0.32, alpha: 0.75)); ctx.setLineWidth(2.2); ctx.strokePath()
        ctx.addPath(pathOf(top.map { add($0, P(0, 4.6)) }, closed: false)); ctx.setStrokeColor(shade(col, 0.3, alpha: 0.6)); ctx.setLineWidth(3.2); ctx.strokePath()
        ctx.addPath(pathOf(top.map { add($0, P(0, 8.5)) }, closed: false)); ctx.setStrokeColor(shade(col, -0.12, alpha: 0.35)); ctx.setLineWidth(2.4); ctx.strokePath()
        pt.runningStitch(top.map { add($0, P(0, 17)) }, closed: false, on: 9, off: 17, thread, w: 2.2)
        // felt layering: the sheet deepens in value toward its lower edge, where
        // the next layer overlaps it
        ctx.saveGState(); ctx.addPath(pathOf(poly)); ctx.clip()
        let vg = CGGradient(colorsSpace: sRGB, colors: [shade(col, -0.45, alpha: 0), shade(col, -0.45, alpha: 0.12), shade(col, -0.5, alpha: 0.3)] as CFArray, locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(vg, start: P(0, base - amp + 20), end: P(0, base + 120), options: [.drawsAfterEndLocation])
        ctx.restoreGState()
        return top
    }
    // a small appliqué bush (three felt bumps) stitched onto a hill
    func tuft(_ b: CGPoint, _ k: CGFloat, _ col: CGColor) {
        let bumps: [(CGPoint, CGFloat)] = [(P(b.x - 17 * k, b.y - 9 * k), 13 * k), (P(b.x, b.y - 15 * k), 17 * k), (P(b.x + 17 * k, b.y - 8 * k), 12 * k)]
        let outline = circlesUnion(P(b.x, b.y - 8 * k), bumps, n: 120).map { P($0.x, min($0.y, b.y)) }
        pt.felt(outline, col, thick: 3, elev: 4, blur: 7, stitch: .running(shade(col, 0.35)), inset: 5 * k, fuzz: 0.8, shadowAlpha: 0.28, nap: 0)
    }
    let hillDy: CGFloat = phone ? -38 : 0   // phone: the whole scene sits higher
    // far hill: a clean, light blue-green for atmospheric depth (no grey-teal)
    let farTop = hill(base: 405 + hillDy, amp: 42, freq: 0.0042, phase: 1.3, col: rgb(0xA9D3C6), thread: rgb(0xD8EDE5), elev: 5)
    func yOn(_ top: Poly, _ x: CGFloat) -> CGFloat { top.min(by: { abs($0.x - x) < abs($1.x - x) })!.y }
    // tiny, pale bushes on the far hill: depth through scale and value
    for fx in stride(from: W * 0.08, to: W, by: W * (phone ? 0.13 : 0.17)) {
        tuft(P(fx, yOn(farTop, fx) + 34), 0.55, rgb(0x8BBCAB))
    }
    let midTop = hill(base: 468 + hillDy, amp: 30, freq: 0.0061, phase: 4.0, col: rgb(0x7FB36E), thread: rgb(0xB9DAA2), elev: 7)
    // appliqué bushes on the mid hill, including behind the bridge
    for (fx, k) in [(0.12, 1.0), (0.37, 0.85), (0.47, 0.7), (0.58, 0.9), (0.66, 0.75), (0.9, 1.0)] as [(CGFloat, CGFloat)] {
        let x = W * fx
        tuft(P(x, yOn(midTop, x) + 62 + 14 * k), k, rgb(0x62984F))
    }

    // Gorge between the cliffs: a real drop. The far wall of the ravine is felt
    // in shadow, in layers that get darker toward the water; both inner cliff
    // faces show as darker brown felt, shaded under the grass lip.
    let waterTop = deckBottom + (trayY - deckBottom) * 0.42
    do {
        let gorge = rrect(CGRect(x: gapL - 80, y: cliffTop - 8, width: gapR - gapL + 160, height: 1080 - cliffTop), 0)
        ctx.saveGState(); ctx.addPath(pathOf(gorge)); ctx.clip()
        let gg = CGGradient(colorsSpace: sRGB, colors: [rgb(0x9C8276), rgb(0x7A6068), rgb(0x4E4458)] as CFArray, locations: [0, 0.55, 1])!
        ctx.drawLinearGradient(gg, start: P(0, cliffTop - 8), end: P(0, waterTop + 10), options: [.drawsAfterEndLocation])
        // back-wall strata, each band a darker felt layer
        let strata: [(CGFloat, UInt32, UInt32)] = [(0.0, 0x9C8276, 0xBFA597), (0.3, 0x86696A, 0xA88C8A), (0.62, 0x6A5462, 0x8C7584)]
        for (i, (f, col, th)) in strata.enumerated() {
            let y0 = cliffTop - 8 + f * (waterTop - cliffTop + 8)
            var top: Poly = []
            var x = gapL - 80
            while x <= gapR + 80 { top.append(P(x, y0 + (i == 0 ? 0 : sin(x * 0.03 + CGFloat(i) * 2) * 5 + sin(x * 0.07) * 2))); x += 6 }
            pt.felt(top + [P(gapR + 80, 1080), P(gapL - 80, 1080)], rgb(col), thick: 3, elev: i == 0 ? 0 : 5, blur: 10, fuzz: 0.8, shadowAlpha: 0.35, nap: 0.6)
            if i > 0 { pt.runningStitch(top.map { add($0, P(0, 9)) }, closed: false, on: 9, off: 8, rgb(th), w: 2) }
        }
        ctx.restoreGState()
        // inner faces: two felt layers per side, the deeper one darker; they
        // widen as they drop, so the ravine recedes
        for side in [CGFloat(1), CGFloat(-1)] {
            let edge = side > 0 ? gapL : gapR
            let layers: [(CGFloat, CGFloat, UInt32, UInt32)] = [(30, 0.36, 0x6E4632, 0x9A6E54), (16, 0.2, 0x95603F, 0xC08C68)]
            for (k, (w0, grow, col, th)) in layers.enumerated() {
                // flush with the lip down through the deck, so nothing pokes
                // into the empty slots; the face only juts out below the deck
                var face: Poly = [P(edge - side * 40, cliffTop - 8), P(edge - side * 2, cliffTop - 8)]
                var y = cliffTop
                while y < 1080 {
                    let t = y - cliffTop
                    let ramp = max(0, min(1, (y - deckBottom - 6) / 40))
                    let j = 4 * sin(y * 0.06 + CGFloat(k) * 2 + side) + 2.5 * sin(y * 0.17 + side * 3)
                    face.append(P(edge + side * ((w0 + t * grow + j) * ramp - 2 * (1 - ramp)), y)); y += 7
                }
                face.append(P(edge - side * 40, 1080))
                pt.felt(face, rgb(col), thick: 4, elev: 6, blur: 12, stitch: .none, fuzz: 0.9, shadowAlpha: 0.45, nap: 0.6)
                let inner = face.filter { $0.y > cliffTop + 20 && abs($0.x - edge) > 4 }.map { add($0, P(-side * 9, 0)) }
                pt.runningStitch(inner, closed: false, on: 8, off: 7, rgb(th), w: 2)
                // occlusion shadow tucked under the grass lip
                ctx.saveGState(); ctx.addPath(pathOf(face)); ctx.clip()
                let og = CGGradient(colorsSpace: sRGB, colors: [rgb(0x1E1420, 0.55), rgb(0x1E1420, 0)] as CFArray, locations: [0, 1])!
                ctx.drawLinearGradient(og, start: P(0, cliffTop + 8), end: P(0, cliffTop + 70), options: [.drawsBeforeStartLocation])
                ctx.restoreGState()
            }
        }
        // the lip overhang also shades the top of the far wall a little
        ctx.saveGState(); ctx.addPath(pathOf(gorge)); ctx.clip()
        let lg = CGGradient(colorsSpace: sRGB, colors: [rgb(0x1E1420, 0.28), rgb(0x1E1420, 0)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(lg, start: P(0, cliffTop - 8), end: P(0, cliffTop + 40), options: [])
        ctx.restoreGState()
        // Water: three layered felt wave bands, light at the back, each with a
        // stitched crest and a yarn wave; stones sit between the first two bands.
        let wh = trayY - waterTop
        let bands: [(CGFloat, UInt32, UInt32)] = [(0, 0x8FD2E4, 0xE2F5FA), (0.36, 0x5CB4D8, 0xCDEDF7), (0.7, 0x3E97C6, 0xB0DDF0)]
        for (i, (f, col, th)) in bands.enumerated() {
            let ii = CGFloat(i)
            let y0 = waterTop + f * wh
            var top: Poly = []
            var x = gapL - 70
            while x <= gapR + 70 { top.append(P(x, y0 + sin(x * 0.034 + ii * 1.9) * 6 + sin(x * 0.09 + ii) * 2.5)); x += 5 }
            pt.felt(top + [P(gapR + 70, 1070), P(gapL - 70, 1070)], rgb(col), thick: 3, elev: 5, blur: 10, fuzz: 0.9, shadowAlpha: 0.26)
            pt.runningStitch(top.map { add($0, P(0, 8)) }, closed: false, on: 9, off: 6, rgb(th), w: 2.2)
            let wave = top.map { add($0, P(0, 15 + sin($0.x * 0.05 + ii) * 3)) }
            pt.yarn(wave, shade(rgb(col), 0.38), w: 4, shadowOn: false)
            // little curling crests on each band
            var cx = gapL + 40 + ii * 37
            while cx < gapR - 30 {
                let q = top.min(by: { abs($0.x - cx) < abs($1.x - cx) })!
                var crest: Poly = []
                for j in 0...14 {
                    let a = CGFloat.pi * 1.05 + CGFloat(j) / 14 * .pi * 1.5
                    crest.append(add(q, P(cos(a) * 7, 4 + sin(a) * 7)))
                }
                pt.yarn(crest, rgb(th), w: 3, shadowOn: false)
                cx += 118
            }
            if i == 0 {
                for (dx, rx, ry) in [(-2.6, 34.0, 20.0), (2.4, 42.0, 24.0), (2.95, 22.0, 14.0)] as [(CGFloat, CGFloat, CGFloat)] {
                    let sc = P(c + dx * u, waterTop + bands[1].0 * wh - 4)
                    pt.felt(ellipse(sc, rx, ry, wob: 0.05), rgb(0x9C98AE), thick: 4, elev: 5, stitch: .running(rgb(0xC9C5D8)), inset: 6, fuzz: 0.8)
                }
            }
        }
        // a felt fish leaps out of the water under plank 3
        let fk: CGFloat = phone ? 0.8 : 1
        let fc = P(c - 1.35 * u, waterTop - 16 * fk)
        let fang: CGFloat = -0.55
        let tail: Poly = rotatePoly([P(fc.x - 30 * fk, fc.y), P(fc.x - 56 * fk, fc.y - 18 * fk), P(fc.x - 50 * fk, fc.y), P(fc.x - 56 * fk, fc.y + 18 * fk)], fc, fang)
        pt.felt(resample(tail, 2), rgb(0xF08B3B), thick: 3, elev: 6, fuzz: 0.8)
        let fish = ellipse(fc, 38 * fk, 21 * fk, rot: fang)
        pt.felt(fish, rgb(0xF6A34A), thick: 4, elev: 8, stitch: .running(rgb(0xFFE2B8)), inset: 6)
        let fin = rotatePoly(ellipse(add(fc, P(-4 * fk, -18 * fk)), 12 * fk, 6 * fk), fc, fang)
        pt.felt(fin, rgb(0xF08B3B), thick: 2, elev: 2, fuzz: 0.6)
        let fe = add(fc, mul(P(cos(fang) * 20 - sin(fang) * -4, sin(fang) * 20 + cos(fang) * -4), fk))
        pt.felt(ellipse(fe, 7 * fk, 7 * fk, n: 30), rgb(0xFFFFFF), thick: 1, elev: 1, fuzz: 0.4)
        pt.fill(pathOf(ellipse(add(fe, P(1.5, -0.5)), 4 * fk, 4 * fk, n: 20)), rgb(0x16121C))
        for (dx, dy, r) in [(-44.0, 26.0, 5.0), (-62.0, 14.0, 4.0), (-24.0, 30.0, 3.5)] as [(CGFloat, CGFloat, CGFloat)] {
            pt.felt(ellipse(add(fc, P(dx * fk, dy * fk)), r, r * 1.2, n: 24), rgb(0xE2F5FA), thick: 1, elev: 2, fuzz: 0)
        }
    }

    // Cliffs
    func cliff(left: Bool) {
        let edge = left ? gapL : gapR
        let s: CGFloat = left ? 1 : -1
        let far: CGFloat = left ? -30 : W + 30
        // The cliff lip is exactly at the gap edge down to the underside of the
        // deck, so the gap is exactly seven units wide; the face only juts or
        // recedes below that.
        var body: Poly = [P(far, cliffTop), P(edge, cliffTop)]
        let jag: [(CGFloat, CGFloat)] = [(0, ph + 2), (6, ph + 34), (-4, ph + 80), (-12, ph + 140), (-6, ph + 190), (-26, ph + 250), (-14, 1080 - cliffTop)]
        for (dx, dy) in jag { body.append(P(edge + dx * s, cliffTop + dy)) }
        body.append(P(far, 1080))
        pt.felt(body, rgb(0xE0A46C), thick: 5, elev: 10, blur: 22, fuzz: 0.8, shadowAlpha: 0.45)
        // strata bands, clipped to the cliff body
        ctx.saveGState(); ctx.addPath(pathOf(body)); ctx.clip()
        let depth = trayY - cliffTop
        for (i, (y0, col, th)) in [(cliffTop + depth * 0.36, 0xCF8A5A, 0xF6D2A8), (cliffTop + depth * 0.68, 0xAE6A42, 0xE6B88E)].enumerated() {
            var top: Poly = []
            var x = min(far, edge) - 40
            let x1 = max(far, edge) + 40
            while x <= x1 { top.append(P(x, y0 + sin(x * 0.02 + CGFloat(i) * 2) * 8 + sin(x * 0.051) * 4)); x += 8 }
            let yb = i == 0 ? y0 + depth * 0.2 : 1080
            let band = top + [P(x1, yb), P(min(far, edge) - 40, yb)]
            pt.felt(band, rgb(UInt32(col)), thick: 3, elev: 4, blur: 8, stitch: .running(rgb(UInt32(th))), inset: 8, fuzz: 0.7, shadowAlpha: 0.3)
        }
        // stitched details in the earth: yarn roots, felt pebbles
        let ex0 = min(far, edge) + 30, ex1 = max(far, edge) - 46
        var rx = ex0 + rng.r(20, 60)
        var roots: [(CGFloat, CGFloat)] = []   // (x, lowest y) of each root, to keep pebbles off them
        while rx < ex1 {
            var root: Poly = []
            let rl = depth * rng.r(0.13, 0.2)
            roots.append((rx, cliffTop + 16 + rl))
            for k in 0...14 {
                let t = CGFloat(k) / 14
                root.append(P(rx + sin(t * 5 + rx) * 7 * t, cliffTop + 16 + t * rl))
            }
            pt.yarn(root, rgb(0xA8744C), w: 3.2, shadowOn: false)
            let fork = Array(root[6...]).enumerated().map { add($0.element, P(CGFloat($0.offset) * 2.2, -CGFloat($0.offset) * 0.6)) }
            pt.yarn(fork, rgb(0xA8744C), w: 2.4, shadowOn: false)
            rx += rng.r(150, 260)
        }
        let pebbleCols: [UInt32] = [0xF3E8D2, 0xB9AFA0, 0xA7A2BE, 0xF1CFA0]
        var px = ex0 + rng.r(10, 50)
        while px < ex1 {
            let py = cliffTop + depth * rng.r(0.3, 0.92)
            // a pebble never sits at the tip of a root (that reads as a pebble on a string)
            let nearRoot = roots.contains { abs($0.0 - px) < 48 && py < $0.1 + 46 }
            if py < trayY - 14 && !nearRoot {
                let prx = rng.r(11, 19)
                let pcol = rgb(pebbleCols[Int(rng.r(0, 3.99))])
                pt.felt(ellipse(P(px, py), prx, prx * rng.r(0.62, 0.8), n: 40, wob: 0.06, rot: rng.r(-0.4, 0.4)), pcol, thick: 2, elev: 3,
                        stitch: .none, fuzz: 0, shadowAlpha: 0.3)
            }
            px += rng.r(55, 120)
        }
        ctx.restoreGState()
        // grass cap with scalloped edge
        var cap: Poly = []
        var x = far
        while (x - edge) * s < 0 {
            cap.append(P(x, cliffTop - 8 + sin(x * 0.05) * 2)); x += 6 * s
        }
        cap.append(P(edge, cliffTop - 7))
        cap.append(P(edge, cliffTop + 18))
        x = edge
        var scal: Poly = []
        while (far - x) * s > 0 {
            for k in 0...8 {
                let a = CGFloat(k) / 8 * .pi
                scal.append(P(x - s * 22 * (1 - cos(a)), cliffTop + 18 + sin(a) * 14))
            }
            x -= 44 * s
        }
        cap += scal
        cap.append(P(far, cliffTop + 20))
        pt.felt(cap, rgb(0x6EAA52), thick: 4, elev: 6, blur: 10, stitch: .running(rgb(0xBFE09A)), inset: 9, fuzz: 1.1, shadowAlpha: 0.38)
        // yarn grass tufts
        var gx = min(far, edge) + 20
        while gx < max(far, edge) - 10 {
            if abs(gx - edge) > 30 {
                let base = P(gx, cliffTop - 6)
                for k in -1...1 {
                    let tip = add(base, P(CGFloat(k) * 6 + rng.r(-2, 2), -rng.r(12, 20)))
                    pt.yarn(quadPts(base, add(lerp(base, tip, 0.5), P(CGFloat(k) * 3, 0)), tip, n: 6), rgb(0x4E8C3E), w: 3.2, shadowOn: false)
                }
            }
            gx += rng.r(60, 110)
        }
    }
    cliff(left: true)
    cliff(left: false)
    // Deep earth runs on under the tray from bank to bank, so the river ends
    // behind the tray and nothing peeks out below it.
    do {
        var top: Poly = []
        var x: CGFloat = -30
        let y0 = trayY + (trayBottom - trayY) * 0.45
        while x <= W + 30 { top.append(P(x, y0 + sin(x * 0.021) * 7 + sin(x * 0.06) * 3)); x += 8 }
        pt.felt(top + [P(W + 30, 1080), P(-30, 1080)], rgb(0x8E5536), thick: 4, elev: 6, blur: 12, stitch: .none, fuzz: 0.8, shadowAlpha: 0.35)
        pt.runningStitch(top.map { add($0, P(0, 12)) }, closed: false, on: 10, off: 8, rgb(0xC98F68), w: 2.2)
    }
    // Trees
    func tree(_ x: CGFloat, _ k: CGFloat, apples: Bool) {
        let trunk = rrect(CGRect(x: x - 15 * k, y: cliffTop - 150 * k, width: 30 * k, height: 154 * k), 10 * k)
        pt.felt(trunk, rgb(0x8C5F45), thick: 4, elev: 8, stitch: .running(rgb(0xC69A78)), inset: 6)
        let cc = P(x, cliffTop - 210 * k)
        let blobs: [(CGPoint, CGFloat)] = [(add(cc, P(-55 * k, 10 * k)), 58 * k), (add(cc, P(0, -38 * k)), 68 * k),
                                           (add(cc, P(56 * k, 6 * k)), 60 * k), (add(cc, P(0, 30 * k)), 62 * k)]
        let canopy = circlesUnion(cc, blobs)
        pt.felt(canopy, rgb(0x4F9A55), thick: 5, elev: 10, blur: 18, stitch: .blanket(rgb(0x2F6E3A)), inset: 9)
        pt.knots(in: pathOf(offsetPoly(canopy, -16)), rgb(0x66B263), spacing: 24 * k, r: 6 * k)
        if apples {
            for (dx, dy) in [(-50, 0), (20, -50), (45, 25), (-12, 40), (-30, -55)] as [(CGFloat, CGFloat)] {
                let a = add(cc, P(dx * k, dy * k))
                pt.felt(ellipse(a, 15 * k, 14 * k), rgb(0xD9463F), thick: 3, elev: 4, stitch: .running(rgb(0xF6B3A6)), inset: 5, fuzz: 0.7)
                pt.felt(ellipse(add(a, P(5 * k, -15 * k)), 7 * k, 3.5 * k, rot: -0.5), rgb(0x5FAE4E), thick: 1, elev: 1, fuzz: 0)
            }
        }
    }
    tree(gapL - (phone ? 330 : 290), phone ? 1.0 : 0.9, apples: false)
    tree(gapR + (phone ? 270 : 230), phone ? 1.0 : 0.9, apples: true)

    // Goal flag on the right cliff
    do {
        let fx = gapR + (phone ? 110 : 100)
        pt.yarn([P(fx, cliffTop - 2), P(fx, cliffTop - 175)], rgb(0x7D5240), w: 8)
        let flag: Poly = [P(fx + 3, cliffTop - 172), P(fx + 86, cliffTop - 148), P(fx + 3, cliffTop - 122)]
        pt.felt(resample(flag, 3), rgb(0xE25A53), thick: 3, elev: 6, stitch: .running(rgb(0xFFE3D6)), inset: 7)
        // felt heart on the flag
        var heart: Poly = []
        for i in 0..<80 {
            let t = CGFloat(i) / 80 * 2 * .pi
            heart.append(P(fx + 30 + 8 * pow(sin(t), 3) * 1.1, cliffTop - 146 - (6.5 * cos(t) - 2.5 * cos(2 * t) - 1.2 * cos(3 * t) - 0.5 * cos(4 * t)) * 1.1))
        }
        pt.felt(heart, cream, thick: 2, elev: 2, fuzz: 0.6)
        pt.button(P(fx, cliffTop - 180), r: 9, rgb(0xF3C443), threadCol: rgb(0x8C5F45))
    }

    // Flowers
    func flower(_ c0: CGPoint, _ col: UInt32, _ k: CGFloat) {
        pt.yarn([add(c0, P(0, 4)), add(c0, P(2, 30 * k))], rgb(0x4E8C3E), w: 3.5, shadowOn: false)
        for i in 0..<5 {
            let a = CGFloat(i) / 5 * 2 * .pi - .pi / 2
            pt.felt(ellipse(add(c0, P(cos(a) * 11 * k, sin(a) * 11 * k)), 9 * k, 6 * k, n: 40, rot: a), rgb(col), thick: 2, elev: 2, fuzz: 0.6)
        }
        pt.button(c0, r: 6.5 * k, rgb(0xF3C443), threadCol: rgb(0x8C5F45))
    }
    flower(P(gapL - 80, cliffTop - 30), 0xF4A6B8, 0.9)
    flower(P(gapL - 390, cliffTop - 26), 0xFFFFFF, 0.9)
    flower(P(gapR + 170, cliffTop - 28), 0xB79AE6, 1)
    flower(P(gapR + 68, cliffTop - 24), 0xF4A6B8, 0.85)
    if phone { flower(P(gapR + 420, cliffTop - 30), 0xFFFFFF, 1); flower(P(gapL - 520, cliffTop - 26), 0xF4A6B8, 0.9) }

    // Rope bridge frame: posts, sagging yarn handrail, hangers
    let postTop = deckTop - 175
    // posts stand back on the banks, so the end hangers, rings and planks all
    // sit clear of them
    let pL = gapL - 32, pR = gapR + 32
    let ropeA = P(pL, postTop + 10), ropeB = P(pR, postTop + 10)
    let ropeC = P(c, deckTop + 10)
    let rope = quadPts(ropeA, ropeC, ropeB, n: 80)
    func ropeY(_ x: CGFloat) -> CGFloat { rope.min(by: { abs($0.x - x) < abs($1.x - x) })!.y }
    // Placed plank: 3, seated level on the same baseline as the empty slots,
    // so 3 + 4 = 7 reads as one continuous deck.
    let p3 = P(gapL, deckTop)
    func p3Top(_ x: CGFloat) -> CGFloat { p3.y }
    let hangCol = rgb(0xE6D6B4)
    for k in 0...7 {
        let x = gapL + CGFloat(k) * u
        let top = P(x, ropeY(x) + 2)
        let built = k <= 3
        let end = P(x, built ? p3Top(min(x, gapL + 3 * u - 6)) + 6 : deckTop - 6)
        pt.yarn([top, end], hangCol, w: 7)
        if !built {   // an open loop waits for the next plank
            let loop = ellipse(add(end, P(0, 9)), 8, 10, n: 28)
            pt.yarn(loop + [loop[0], loop[1]], hangCol, w: 5)
        }
    }
    for x in [pL, pR] {
        let post = rrect(CGRect(x: x - 13, y: postTop, width: 26, height: cliffTop + 26 - postTop), 9)
        pt.felt(post, rgb(0x9A6A4C), thick: 5, elev: 10, stitch: .running(rgb(0xD5AB86)), inset: 6)
        for k in 0..<3 {
            let y = postTop + 22 + CGFloat(k) * 13
            pt.yarn([P(x - 15, y + 4), P(x + 15, y - 2)], rgb(0xE25A53), w: 6, shadowOn: k == 0)
        }
        pt.felt(ellipse(P(x, postTop - 3), 17, 15), rgb(0xF3C443), thick: 3, elev: 4, stitch: .running(rgb(0xB98A20)), inset: 6, fuzz: 0.6)
    }
    pt.yarn(rope, rgb(0xEFE2C4), w: 8)
    for k in 0...7 {
        let x = gapL + CGFloat(k) * u
        let q = P(x, ropeY(x))
        pt.yarn([add(q, P(-6, -7)), add(q, P(4, 7))], hangCol, w: 4, shadowOn: false)
        pt.yarn([add(q, P(-2, -8)), add(q, P(8, 6))], hangCol, w: 4, shadowOn: false)
    }

    // Target slots: the 4 empty units still to fill. Stitched outlines straight on
    // the felt behind (no tint slab, no glow), in a warm gold thread.
    let slot = CGRect(x: gapL + 3 * u, y: deckTop, width: 4 * u, height: ph)
    for k in 0..<4 {
        let cell = CGRect(x: slot.minX + CGFloat(k) * u + 6, y: slot.minY + 5, width: u - 12, height: ph - 10)
        pt.runningStitch(rrect(cell, 14), on: 11, off: 6, rgb(0xFFD66B), w: 3.6)
    }

    // A number plank: n separate stitched felt patches, one per unit of length `unit`.
    func plank(_ n: Int, _ origin: CGPoint, unit: CGFloat, h: CGFloat, rot: CGFloat = 0, elev: CGFloat = 8) {
        let col = rgb(plankCol[n]!)
        let r = CGRect(x: origin.x, y: origin.y, width: CGFloat(n) * unit, height: h)
        ctx.saveGState()
        ctx.translateBy(x: r.midX, y: r.midY); ctx.rotate(by: rot); ctx.translateBy(x: -r.midX, y: -r.midY)
        let body = rrect(r, min(h, unit) * 0.28)
        pt.felt(body, col, thick: 5, elev: elev, stitch: .none, fuzz: 0.6, shadowAlpha: 0.4)
        // alternate patches are a lighter felt, with a deep seam between patches
        ctx.saveGState(); ctx.addPath(pathOf(body)); ctx.clip()
        for k in 0..<n where k % 2 == 1 {
            pt.fill(pathOf(rrect(CGRect(x: r.minX + CGFloat(k) * unit, y: r.minY - 2, width: unit, height: h + 4), 0)), shade(col, 0.26))
        }
        if n > 1 {
            for k in 1..<n {
                let x = r.minX + CGFloat(k) * unit
                ctx.move(to: P(x + 2, r.minY)); ctx.addLine(to: P(x + 2, r.maxY))
                ctx.setStrokeColor(shade(col, 0.5, alpha: 0.6)); ctx.setLineWidth(1.6); ctx.strokePath()
                ctx.move(to: P(x, r.minY)); ctx.addLine(to: P(x, r.maxY))
                ctx.setStrokeColor(shade(col, -0.5, alpha: 0.85)); ctx.setLineWidth(3); ctx.strokePath()
            }
        }
        ctx.restoreGState()
        // each patch has its own dark stitched outline, so length can be counted
        let depth = min(h * 0.12, 11)
        let thr = shade(col, -0.55)
        for k in 0..<n {
            let cell = CGRect(x: r.minX + CGFloat(k) * unit, y: r.minY, width: unit, height: h)
                .insetBy(dx: max(unit * 0.08, 6), dy: depth + 5)
            pt.runningStitch(rrect(cell, min(cell.width, cell.height) * 0.25), on: 7, off: 4.5, thr, w: max(h * 0.026, 2.2))
        }
        pt.blanketStitch(body, spacing: min(max(h * 0.18, 9), 14), depth: depth, cream, w: max(min(h * 0.03, 3.2), 2))
        // the number badge sits inside the first unit cell, so no seam is hidden
        let pc = P(r.minX + unit / 2, r.midY)
        let pr = min(h * 0.36, unit * 0.34)
        pt.felt(ellipse(pc, pr, pr, n: 64, wob: 0.015), cream, thick: 2, elev: 3, stitch: .running(shade(col, -0.15)), inset: pr * 0.17, fuzz: 0.35)
        pt.digit(String(n), add(pc, P(0, 0.5)), size: pr * 1.78, shade(col, -0.6))
        ctx.restoreGState()
    }

    plank(3, p3, unit: u, h: ph, elev: 9)
    // each hanger is tied to the placed plank with a yarn knot
    for k in 0...3 {
        let x = min(gapL + CGFloat(k) * u, gapL + 3 * u - 6)
        let kc = P(max(x, gapL + 8), p3Top(max(x, gapL + 8)) + 4)
        let wrap = ellipse(kc, 9, 6, n: 24)
        pt.yarn(wrap + [wrap[0], wrap[1]], hangCol, w: 4.5)
        pt.curl(add(kc, P(0, -1)), r: 4.5, rot: CGFloat(k), hangCol, w: 3.2)
    }

    // The friend: a wool sheep waiting on the bank, all four feet planted on the
    // grass and clear of the post, looking at the bridge.
    do {
        let sx = gapL - 180, sy = cliffTop - 100
        let dark = rgb(0x3E3A48)
        // far legs (a lighter, cooler grey so they stay separate), then near legs;
        // each is its own stitched felt strip with a lit edge and a hoof with a
        // cuff of thread on the grass line
        for (dx, near) in [(-30, false), (44, false), (-56, true), (16, true)] as [(CGFloat, Bool)] {
            let col = near ? dark : rgb(0x5E596C)
            let lx = sx + dx
            let leg = CGRect(x: lx, y: sy + 20, width: 20, height: cliffTop - 10 - sy - 20)
            pt.felt(rrect(leg, 8), col, thick: 3, elev: near ? 6 : 4, stitch: .running(rgb(near ? 0x9C95AC : 0xB2ACC0)), inset: 4.5, fuzz: 0)
            ctx.setLineCap(.round)
            ctx.move(to: P(leg.minX + 3.2, leg.minY + 44)); ctx.addLine(to: P(leg.minX + 3.2, leg.maxY - 6))
            ctx.setStrokeColor(shade(col, 0.4, alpha: 0.7)); ctx.setLineWidth(2.2); ctx.strokePath()
            let hoof = ellipse(P(lx + 10, cliffTop - 8), 13, 7, n: 40)
            pt.felt(hoof, shade(dark, -0.4), thick: 2, elev: 2, fuzz: 0)
            pt.runningStitch(quadPts(P(lx + 1, cliffTop - 13), P(lx + 10, cliffTop - 16), P(lx + 19, cliffTop - 13), n: 10), closed: false, on: 3.5, off: 2, rgb(0xCFC8DA), w: 2)
        }
        let blobs: [(CGPoint, CGFloat)] = (0..<11).map { i in
            let a = CGFloat(i) / 11 * 2 * .pi
            return (P(sx + cos(a) * 58, sy + sin(a) * 36), 28)
        } + [(P(sx, sy), 50)]
        let wool = circlesUnion(P(sx, sy), blobs, n: 260)
        pt.felt(wool, rgb(0xE9E0CE), thick: 5, elev: 10, blur: 18, fuzz: 2.4, nap: 0.6)
        // wool: rows of curly yarn loops, plus loops around the edge that break
        // the silhouette into a fuzzy, curly outline
        let woolCol = rgb(0xFFFAF0)
        ctx.saveGState(); ctx.addPath(pathOf(offsetPoly(wool, -3))); ctx.clip()
        let wb = pathOf(wool).boundingBox
        var row = 0
        var yy = wb.minY + 6
        while yy < wb.maxY {
            var xx = wb.minX + (row % 2 == 0 ? 4 : 13)
            while xx < wb.maxX {
                pt.curl(P(xx + rng.r(-3, 3), yy + rng.r(-3, 3)), r: rng.r(6.5, 8.5), rot: rng.r(0, 6.28), woolCol, w: 3.4)
                xx += 18
            }
            yy += 15; row += 1
        }
        ctx.restoreGState()
        for q in resample(offsetPoly(wool, -4), 15) {
            pt.curl(q, r: rng.r(6, 8), rot: rng.r(0, 6.28), woolCol, w: 3.2)
        }
        // head
        let hc = P(sx + 76, sy - 30)
        pt.felt(ellipse(add(hc, P(-14, -24)), 22, 10, rot: -2.4), shade(dark, -0.2), thick: 2, elev: 3, fuzz: 0)
        pt.felt(ellipse(hc, 36, 31, rot: 0.15), dark, thick: 4, elev: 8, stitch: .running(rgb(0x8A8496)), inset: 6, fuzz: 0.5)
        pt.felt(ellipse(add(hc, P(24, -26)), 21, 9, rot: -0.7), dark, thick: 2, elev: 4, fuzz: 0)
        pt.felt(ellipse(add(hc, P(25, -25)), 13, 4.5, rot: -0.7), rgb(0xE98FA0), thick: 0, elev: 0, fuzz: 0)
        let tuft = circlesUnion(add(hc, P(-6, -28)), [(add(hc, P(-18, -26)), 13), (add(hc, P(-4, -34)), 14), (add(hc, P(10, -27)), 12)], n: 120)
        pt.felt(tuft, rgb(0xE9E0CE), thick: 3, elev: 4, fuzz: 1.6)
        for (dx, dy) in [(-16, -27), (-3, -36), (10, -28), (-5, -22)] as [(CGFloat, CGFloat)] {
            pt.curl(add(hc, P(dx, dy)), r: 6, rot: rng.r(0, 6.28), woolCol, w: 3)
        }
        for (ex, ey) in [(4, -4), (24, -6)] as [(CGFloat, CGFloat)] {
            let e = add(hc, P(ex, ey))
            pt.felt(ellipse(e, 9, 10), rgb(0xFFFFFF), thick: 1, elev: 1, fuzz: 0)
            pt.fill(pathOf(ellipse(add(e, P(2.5, 2.5)), 5.5, 6.5, n: 24)), rgb(0x16121C))
            pt.fill(pathOf(ellipse(add(e, P(4.2, 0)), 1.9, 1.9, n: 12)), rgb(0xFFFFFF))
        }
        pt.felt(ellipse(add(hc, P(0, 13)), 7, 5), rgb(0xE98FA0, 0.9), thick: 0, elev: 0, fuzz: 0)
        pt.felt(ellipse(add(hc, P(31, 11)), 6, 4.5), rgb(0xE98FA0, 0.9), thick: 0, elev: 0, fuzz: 0)
        let smile = quadPts(add(hc, P(10, 15)), add(hc, P(17, 19)), add(hc, P(24, 15)), n: 12)
        pt.runningStitch(smile, closed: false, on: 3.2, off: 1.2, rgb(0xF2B3C0), w: 2.4)
    }

    // Tray: a cream felt panel on a deep shadow, so it lifts off the dark earth
    // as its own layer. iPhone: docked full width to the bottom edge (its sides
    // and bottom run off screen), so no strip of earth shows around it.
    let trayRect = phone ? CGRect(x: -40, y: trayY, width: W + 80, height: 1060 - trayY)
                         : CGRect(x: 20, y: trayY, width: W - 40, height: trayBottom - trayY)
    let trayPoly = rrect(trayRect, 40)
    pt.felt(trayPoly, rgb(0xF5EDDB), thick: 7, elev: 20, blur: 36, stitch: .none, shadowAlpha: 0.62, nap: 1.1)
    pt.blanketStitch(trayPoly, spacing: 12, depth: 12, rgb(0xC0563F), w: 2.6)
    pt.runningStitch(rrect(trayRect.insetBy(dx: 22, dy: 22), 24), on: 10, off: 7, rgb(0xC4AB80), w: 2.4)

    // Planks in the tray at the SAME unit length as the bridge, with the empty
    // pocket the 4 came from. Everything clears the side and bottom safe areas.
    let goC = P(phone ? W - margin - 16 - goR : trayRect.maxX - 46 - goR, rowCY)
    let trayItems: [Int] = [5, 4, 2, 1]
    let pocketIndex = 1
    let availL = phone ? margin + 18 : trayRect.minX + 48
    let availR = goC.x - goR - (phone ? 44 : 34)
    let units = CGFloat(trayItems.reduce(0, +))
    let gapT = min(phone ? 64 : 44, (availR - availL - units * u) / CGFloat(trayItems.count - 1))
    precondition(gapT >= 24, "tray too narrow: \(gapT)")
    let totalW = units * u + CGFloat(trayItems.count - 1) * gapT
    var tx = availL + (availR - availL - totalW) / 2
    let rowY = rowCY - th / 2
    for (i, n) in trayItems.enumerated() {
        if i == pocketIndex {
            let pr = CGRect(x: tx, y: rowY, width: CGFloat(n) * u, height: th)
            let pp = pathOf(rrect(pr, min(th, u) * 0.28))
            let pocketCol = rgb(0xD9C8A6)   // a darker felt inset than the tray
            pt.fill(pp, pocketCol)
            pt.nap(pp, light: rgb(0xFFF6E2, 0.22), dark: rgb(0x7A5E3A, 0.16), amount: 0.8, pills: 0.5)
            ctx.saveGState(); ctx.addPath(pp); ctx.clip()   // sunken pocket: clear inner shadow on the top-left
            ctx.setShadow(offset: CGSize(width: 4 * S, height: -7 * S), blur: 12 * S, color: rgb(0x4A3420, 0.7))
            ctx.addRect(pr.insetBy(dx: -40, dy: -40)); ctx.addPath(pp); ctx.setFillColor(pocketCol); ctx.fillPath(using: .evenOdd)
            ctx.restoreGState()
            ctx.addPath(pp); ctx.setStrokeColor(rgb(0x6E5534, 0.45)); ctx.setLineWidth(2); ctx.strokePath()
            pt.runningStitch(rrect(pr.insetBy(dx: 9, dy: 9), min(th, u) * 0.24), on: 8, off: 6, rgb(0x8E6E44), w: 2.6)
        } else {
            plank(n, P(tx, rowY), unit: u, h: th, rot: CGFloat(i % 2 == 0 ? 1 : -1) * 0.006, elev: 7)
        }
        tx += CGFloat(n) * u + gapT
    }

    // Go button: test the bridge
    do {
        // the test: a little sheep walks off to the right, over a stitched arrow
        let k = goR / 50
        pt.felt(ellipse(goC, goR, goR, wob: 0.01), rgb(0x5DAE5A), thick: 6, elev: 10, stitch: .blanket(cream), inset: 11)
        func g(_ x: CGFloat, _ y: CGFloat) -> CGPoint { P(goC.x + x * k, goC.y + y * k) }
        let dark = rgb(0x3E3A48)
        for (lx, a) in [(-15.0, 0.35), (-5.0, -0.3), (6.0, 0.3), (15.0, -0.35)] as [(CGFloat, CGFloat)] {   // legs mid-stride
            pt.yarn([g(lx, 2), g(lx + sin(a) * 18, 2 + cos(a) * 18)], dark, w: 5 * k, shadowOn: false)
        }
        let body = circlesUnion(g(-1, -6), [(g(-15, -4), 12 * k), (g(-3, -13), 13 * k), (g(10, -6), 12 * k), (g(-2, 1), 12 * k)], n: 120)
        pt.felt(body, rgb(0xFFF8EA), thick: 3, elev: 4, stitch: .none, fuzz: 1.4)
        pt.runningStitch(offsetPoly(body, -5 * k), on: 4 * k, off: 3 * k, rgb(0xD8CBB0), w: 1.8 * k)
        pt.felt(ellipse(g(24, -12), 10 * k, 8.5 * k, rot: 0.2), dark, thick: 2, elev: 3, fuzz: 0)
        pt.fill(pathOf(ellipse(g(27, -14), 2.6 * k, 2.6 * k, n: 16)), rgb(0xFFFFFF))
        let arrow: Poly = [g(-30, 28), g(26, 28)]
        pt.runningStitch(arrow, closed: false, on: 6 * k, off: 4 * k, cream, w: 3 * k)
        pt.thread([(g(26, 28), g(18, 22)), (g(26, 28), g(18, 34))], cream, 3 * k)
    }

    // The dragged plank: 4, lifted. Scaled up only 4%, so its cells still match
    // the slot pitch by eye, with a big, soft fabric shadow offset down-right
    // that stays attached to the plank (no hard box).
    let lift: CGFloat = 1.04
    let dragUnit = u * lift, dragH = ph * lift
    let dragC = P(gapL + 4.3 * u, deckTop - (phone ? 180 : 185))
    let dragRot: CGFloat = -0.06
    let dragRect = CGRect(x: dragC.x - 2 * dragUnit, y: dragC.y - dragH / 2, width: 4 * dragUnit, height: dragH)
    do {
        let off: CGFloat = 4000
        let sh = offsetPoly(rotatePoly(rrect(dragRect, min(dragH, dragUnit) * 0.28), dragC, dragRot), 6).map { add($0, P(-off, 0)) }
        ctx.saveGState()
        pt.shadow(off + 22, 38, 42, rgb(0x241A2E, 0.42))
        pt.fill(pathOf(sh), rgb(0x241A2E))
        ctx.restoreGState()
    }
    plank(4, P(dragRect.minX, dragRect.minY), unit: dragUnit, h: dragH, rot: dragRot, elev: 12)
    // Touch marker: a small stitched felt hand. The fingertip presses the third
    // cell near its lower edge; the hand hangs below the plank, so the last cell
    // and the number stay visible. (No press ripples: next to the digit two
    // short arcs read as an "=" sign.)
    do {
        let f: CGFloat = phone ? 28 : 22                    // finger width
        let tip = rotatePoly([P(dragRect.minX + 2.62 * dragUnit, dragRect.minY + dragH * 0.8)], dragC, dragRot)[0]
        // local frame: fingertip at the origin, finger pointing up (-y)
        let palm = CGRect(x: -0.55 * f, y: 1.85 * f, width: 2.3 * f, height: 2.0 * f)
        let knuckles: [(CGPoint, CGFloat)] = [(P(0.78 * f, 2.02 * f), 0.44 * f), (P(1.3 * f, 2.12 * f), 0.42 * f)]
        let local = unionOutline(P(0.6 * f, 2.85 * f), maxR: 4.5 * f) { q in
            if sdCapsule(q, P(0, 0.5 * f), P(0, 2.3 * f), 0.5 * f) <= 0 { return true }
            if sdRoundRect(q, palm, 0.8 * f) <= 0 { return true }
            if sdCapsule(q, P(-0.3 * f, 3.0 * f), P(-1.05 * f, 2.25 * f), 0.38 * f) <= 0 { return true }
            return knuckles.contains { len(sub(q, $0.0)) <= $0.1 }
        }
        let hRot: CGFloat = -0.32
        func toWorld(_ p: Poly) -> Poly { rotatePoly(p, P(0, 0), hRot).map { add($0, tip) } }
        let hand = toWorld(local)
        pt.felt(hand, rgb(0xFFF3E2), thick: 4, elev: 12, blur: 18, stitch: .running(rgb(0xE07A5F)), inset: 5, fuzz: 0.6, shadowAlpha: 0.2)
        // curled-finger creases and a fingernail, in the same thread
        let creases: [Poly] = [
            [P(1.04 * f, 1.95 * f), P(1.04 * f, 2.5 * f)],
            [P(0.5 * f, 1.9 * f), P(0.5 * f, 2.45 * f)],
            quadPts(P(-0.22 * f, 0.55 * f), P(0, 0.3 * f), P(0.22 * f, 0.55 * f), n: 8)]
        for cr in creases { pt.runningStitch(toWorld(cr), closed: false, on: 4, off: 2.5, rgb(0xE07A5F), w: 2.2) }
    }

    // Hanging goal sign: "7", with seven sewn dots — three filled by the placed plank.
    // iPad: digit over the dots. iPhone (short landscape): a wide sign, digit
    // beside the dots, so both can be big (digit 1.4x, dots ~19 pt across).
    do {
        // phone: hung lower, so its ropes show above it and it does not float
        let bw: CGFloat = phone ? 650 : 330, bh: CGFloat = phone ? 146 : 196, by: CGFloat = phone ? 62 : 50
        let board = CGRect(x: c - bw / 2, y: by, width: bw, height: bh)
        let hang: CGFloat = phone ? 150 : 70
        pt.yarn([P(c - hang, -10), P(board.minX + 34, by + 14)], rgb(0xE9DCC0), w: 6)
        pt.yarn([P(c + hang, -10), P(board.maxX - 34, by + 14)], rgb(0xE9DCC0), w: 6)
        pt.felt(rrect(board, 30), cream, thick: 5, elev: 12, blur: 20, stitch: .blanket(rgb(0xE25A53)), inset: 11, fuzz: 0.6)
        pt.button(P(board.minX + 34, by + 18), r: 10, rgb(0xE25A53), threadCol: cream)
        pt.button(P(board.maxX - 34, by + 18), r: 10, rgb(0xE25A53), threadCol: cream)
        let dr: CGFloat = phone ? 25 : 15, dsp: CGFloat = phone ? 62 : 41
        let digitC = phone ? P(board.minX + 104, by + bh / 2 + 2) : P(c, by + 84)
        let dotsC = phone ? P(board.minX + 200 + 3 * dsp + dr, by + bh / 2 + 4) : P(c, by + 158)
        pt.digit("7", digitC, size: phone ? 126 : 142, ink)
        if phone {   // a stitched divider between the goal and its dots
            pt.runningStitch([P(board.minX + 180, by + 34), P(board.minX + 180, by + bh - 30)], closed: false, on: 7, off: 5, rgb(0xD9B9A0), w: 2.4)
        }
        // seven big dots: the 3 filled ones are the placed plank's own yellow felt
        for k in 0..<7 {
            let q = P(dotsC.x - 3 * dsp + CGFloat(k) * dsp, dotsC.y)
            if k < 3 {
                let yc = rgb(plankCol[3]!)
                pt.felt(ellipse(q, dr, dr, n: 48), yc, thick: 3, elev: 4, stitch: .none, fuzz: 0)
                pt.runningStitch(ellipse(q, dr * 0.62, dr * 0.62, n: 30), on: 3.5, off: 2.2, shade(yc, -0.45), w: 2)
            } else {   // an empty place: a darker felt dimple ringed in clear stitches
                pt.fill(pathOf(ellipse(q, dr - 1, dr - 1, n: 48)), rgb(0xE6D9BE))
                pt.runningStitch(ellipse(q, dr - 1.5, dr - 1.5, n: 48), on: 4.5, off: 2.6, rgb(0x7E6A4C), w: 2.8)
            }
        }
    }

    // Home button (top-left)
    do {
        let hr: CGFloat = phone ? 74 : 54          // 58 pt / 90 pt across
        let k = hr / 50
        let hc = P(margin + hr, phone ? 100 : 94)
        pt.felt(ellipse(hc, hr, hr, wob: 0.01), rgb(0xF08B3B), thick: 5, elev: 9, stitch: .blanket(cream), inset: 9 * k, fuzz: 0.6)
        let house: Poly = [P(-20, 20), P(-20, -2), P(0, -22), P(20, -2), P(20, 20)].map { add(hc, mul($0, k)) }
        pt.felt(resample(house, 2), cream, thick: 2, elev: 3, fuzz: 0.5)
        pt.felt(rrect(CGRect(x: hc.x - 6 * k, y: hc.y + 4 * k, width: 12 * k, height: 16 * k), 5 * k), rgb(0xF08B3B), thick: 1, elev: 0, fuzz: 0)
    }

    ctx.restoreGState()

    // Global felt fibre texture + gentle vignette
    let tex = fibreTexture(w: pxW, h: pxH, S: S)
    ctx.saveGState()
    ctx.setBlendMode(.softLight); ctx.setAlpha(0.78)
    ctx.draw(tex, in: CGRect(x: 0, y: 0, width: pxW, height: pxH))
    ctx.restoreGState()
    ctx.saveGState()
    ctx.setBlendMode(.multiply)
    let vc = P(CGFloat(pxW) / 2, CGFloat(pxH) * 0.55)
    let vg = CGGradient(colorsSpace: sRGB, colors: [rgb(0xFFFFFF, 0), rgb(0xFFFFFF, 0), rgb(0x5A4660, 0.28)] as CFArray, locations: [0, 0.55, 1])!
    ctx.drawRadialGradient(vg, startCenter: vc, startRadius: 0, endCenter: vc, endRadius: CGFloat(pxW) * 0.62, options: [.drawsAfterEndLocation])
    ctx.restoreGState()

    let img = ctx.makeImage()!
    // Highest JPEG quality (from 0.85 down) that keeps the file under ~500 KB,
    // the gallery's size range for these mockups.
    var q: CGFloat = 0.85
    while true {
        let data = CFDataCreateMutable(nil, 0)!
        let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, img, [kCGImageDestinationLossyCompressionQuality: q] as CFDictionary)
        CGImageDestinationFinalize(dest)
        if CFDataGetLength(data) < 500 * 1024 || q < 0.3 {
            try! (data as Data).write(to: URL(fileURLWithPath: out))
            print(out, "quality", q, CFDataGetLength(data) / 1024, "KB")
            break
        }
        q -= 0.02
    }
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
render(pxW: 2388, pxH: 1668, out: outDir + "/ipad.jpg", phone: false)
render(pxW: 2556, pxH: 1179, out: outDir + "/iphone.jpg", phone: true)
print("done")
