// Little Pond - concept mockup renderer (stained-glass style).
// Everything is drawn by code: CoreGraphics paths into several masks,
// then a per-pixel "light through glass" pass (region jitter, a different glass make
// per pane - streaky, hammered, seedy, wispy - refraction, matting near the lead,
// lead of uneven width with a low solder sheen, bloom, soft shadows).
//
//   swiftc -O render.swift -o render && ./render <output-dir>
//
// Writes ipad.jpg (2388x1668) and iphone.jpg (2556x1179).

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

typealias F = CGFloat

// MARK: - Small helpers

struct RGB {
    var r: F, g: F, b: F
    init(_ h: UInt32) { r = F((h >> 16) & 255) / 255; g = F((h >> 8) & 255) / 255; b = F(h & 255) / 255 }
    init(_ r: F, _ g: F, _ b: F) { self.r = r; self.g = g; self.b = b }
    var cg: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }
    func mix(_ o: RGB, _ t: F) -> RGB { RGB(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    func k(_ s: F) -> RGB { RGB(min(1, r * s), min(1, g * s), min(1, b * s)) }
}

func P(_ x: F, _ y: F) -> CGPoint { CGPoint(x: x, y: y) }
func tf(_ p: CGPath, _ t: CGAffineTransform) -> CGPath { var t = t; return p.copy(using: &t)! }
func circle(_ x: F, _ y: F, _ r: F) -> CGPath { CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: nil) }
func ellipse(_ x: F, _ y: F, _ rx: F, _ ry: F, _ rot: F = 0) -> CGPath {
    var t = CGAffineTransform(translationX: x, y: y).rotated(by: rot)
    return CGPath(ellipseIn: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry), transform: &t)
}
func rrect(_ x: F, _ y: F, _ w: F, _ h: F, _ r: F) -> CGPath {
    CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
}
func rect(_ x: F, _ y: F, _ w: F, _ h: F) -> CGPath { CGPath(rect: CGRect(x: x, y: y, width: w, height: h), transform: nil) }

/// Catmull-Rom spline through points.
func smooth(_ pts: [CGPoint], closed: Bool = true, tension: F = 1) -> CGMutablePath {
    let p = CGMutablePath(); let n = pts.count
    p.move(to: pts[0])
    let count = closed ? n : n - 1
    for i in 0..<count {
        let p0 = pts[closed ? (i - 1 + n) % n : max(i - 1, 0)]
        let p1 = pts[i], p2 = pts[(i + 1) % n]
        let p3 = pts[closed ? (i + 2) % n : min(i + 2, n - 1)]
        let c1 = P(p1.x + (p2.x - p0.x) * tension / 6, p1.y + (p2.y - p0.y) * tension / 6)
        let c2 = P(p2.x - (p3.x - p1.x) * tension / 6, p2.y - (p3.y - p1.y) * tension / 6)
        p.addCurve(to: p2, control1: c1, control2: c2)
    }
    if closed { p.closeSubpath() }
    return p
}
func smoothSegments(_ pts: [CGPoint]) -> [(CGPoint, CGPoint, CGPoint)] {
    var out: [(CGPoint, CGPoint, CGPoint)] = []; let n = pts.count
    for i in 0..<(n - 1) {
        let p0 = pts[max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[min(i + 2, n - 1)]
        out.append((P(p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6), P(p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6), p2))
    }
    return out
}
func sm(_ a: [(F, F)], closed: Bool = true) -> CGMutablePath { smooth(a.map { P($0.0, $0.1) }, closed: closed) }
func line(_ a: [(F, F)]) -> CGMutablePath { let p = CGMutablePath(); p.addLines(between: a.map { P($0.0, $0.1) }); return p }

/// Closed ribbon (leaf, reed, stem) around a centre line, tapering to a point.
func ribbon(_ c: [CGPoint], w0: F, w1: F = 0) -> CGPath {
    var left: [CGPoint] = [], right: [CGPoint] = []
    let n = c.count
    for i in 0..<n {
        let a = c[max(i - 1, 0)], b = c[min(i + 1, n - 1)]
        var nx = -(b.y - a.y), ny = b.x - a.x
        let l = max(0.001, sqrt(nx * nx + ny * ny)); nx /= l; ny /= l
        let t = F(i) / F(n - 1)
        let w = (w0 + (w1 - w0) * t) * (i == n - 1 ? 0.05 : 1) * 0.5
        left.append(P(c[i].x + nx * w, c[i].y + ny * w)); right.append(P(c[i].x - nx * w, c[i].y - ny * w))
    }
    return smooth(left + right.reversed().dropFirst())
}

func grad(_ stops: [(F, RGB)], alpha: [F]? = nil) -> CGGradient {
    var comps: [F] = []
    for (i, s) in stops.enumerated() { comps += [s.1.r, s.1.g, s.1.b, alpha?[i] ?? 1] }
    return CGGradient(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colorComponents: comps, locations: stops.map { $0.0 }, count: stops.count)!
}
func even(_ c: [RGB]) -> [(F, RGB)] { c.enumerated().map { (F($0.offset) / F(max(1, c.count - 1)), $0.element) } }

enum Fill {
    case s(RGB)
    case lin([(F, RGB)], CGPoint, CGPoint)
    case rad([(F, RGB)], CGPoint, F)
}

// MARK: - Canvas: several aligned masks drawn in "units" (1000 units = image height), y down.

final class Canvas {
    let W: Int, H: Int, u: F, Wu: F
    let color: CGContext, lead: CGContext, paint: CGContext, mat: CGContext, front: CGContext, emit: CGContext
    let gold: CGContext, shaft: CGContext, soil: CGContext
    var T = CGAffineTransform.identity
    var stack: [CGAffineTransform] = []
    var frontOn = false, soilOn = false
    var sun = CGPoint.zero
    var surf: F = 432
    let LW: F = 5.2

    init(_ W: Int, _ H: Int) {
        self.W = W; self.H = H; u = F(H) / 1000; Wu = F(W) / (F(H) / 1000)
        func make(_ gray: Bool) -> CGContext {
            let cs = gray ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)!
            let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: gray ? W : W * 4, space: cs,
                                bitmapInfo: gray ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.setFillColor(gray ? CGColor(gray: 0, alpha: 1) : CGColor(srgbRed: 0, green: 0, blue: 0, alpha: gray ? 1 : 0))
            if gray { ctx.fill(CGRect(x: 0, y: 0, width: W, height: H)) } else { ctx.clear(CGRect(x: 0, y: 0, width: W, height: H)) }
            ctx.translateBy(x: 0, y: F(H)); ctx.scaleBy(x: F(H) / 1000, y: -F(H) / 1000)
            ctx.setLineJoin(.round); ctx.setLineCap(.round)
            return ctx
        }
        color = make(false); lead = make(true); paint = make(true); mat = make(true); front = make(true); emit = make(false)
        gold = make(true); shaft = make(true); soil = make(true)
        emit.setBlendMode(.plusLighter)
    }

    var sc: F { sqrt(abs(T.a * T.d - T.b * T.c)) }
    func push(_ t: CGAffineTransform) { stack.append(T); T = t.concatenating(T) }
    func pop() { T = stack.removeLast() }
    func pt(_ p: CGPoint) -> CGPoint { p.applying(T) }

    func pane(_ p0: CGPath, _ fill: Fill, lw: F = 1, opal: Bool = false) {
        let p = tf(p0, T)
        if p.isEmpty { return }   // clipping to an empty path is a no-op: a gradient would flood the canvas
        switch fill {
        case .s(let c):
            color.addPath(p); color.setFillColor(c.cg); color.fillPath()
        case .lin(let st, let a, let b):
            color.saveGState(); color.addPath(p); color.clip()
            color.drawLinearGradient(grad(st), start: pt(a), end: pt(b), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            color.restoreGState()
        case .rad(let st, let c, let r):
            color.saveGState(); color.addPath(p); color.clip()
            color.drawRadialGradient(grad(st), startCenter: pt(c), startRadius: 0, endCenter: pt(c), endRadius: r * sc, options: [.drawsAfterEndLocation])
            color.restoreGState()
        }
        for g in [lead, paint] { g.addPath(p); g.setFillColor(gray: 0, alpha: 1); g.fillPath() }
        mat.addPath(p); mat.setFillColor(gray: opal ? 1 : 0, alpha: 1); mat.fillPath()
        front.addPath(p); front.setFillColor(gray: frontOn ? 1 : 0, alpha: 1); front.fillPath()
        soil.addPath(p); soil.setFillColor(gray: soilOn ? 1 : 0, alpha: 1); soil.fillPath()
        shaft.addPath(p); shaft.setFillColor(gray: 0, alpha: 1); shaft.fillPath()
        gold.addPath(p); gold.setFillColor(gray: 0, alpha: 1); gold.fillPath()
        if lw > 0 {
            lead.addPath(p); lead.setStrokeColor(gray: 1, alpha: 1); lead.setLineWidth(LW * lw); lead.strokePath()
            gold.addPath(p); gold.setStrokeColor(gray: 0, alpha: 1); gold.setLineWidth(LW * lw); gold.strokePath()
        }
        if frontOn { emit.saveGState(); emit.setBlendMode(.clear); emit.addPath(p); emit.fillPath(); emit.restoreGState() }
    }
    func leadLine(_ p: CGPath, _ lw: F = 0.7) {
        lead.addPath(tf(p, T)); lead.setStrokeColor(gray: 1, alpha: 1); lead.setLineWidth(LW * lw); lead.strokePath()
    }
    /// A gilded came: lead that catches the light gold (marks the selected piece instead of a glow).
    func goldLine(_ p: CGPath, _ lw: F = 1.2) {
        let q = tf(p, T)
        lead.addPath(q); lead.setStrokeColor(gray: 1, alpha: 1); lead.setLineWidth(LW * lw); lead.strokePath()
        gold.addPath(q); gold.setStrokeColor(gray: 1, alpha: 1); gold.setLineWidth(LW * lw * 1.5); gold.strokePath()
    }
    /// Light shafts in the water: a mask that brightens whole panes it crosses (drawn after the water, before anything else).
    func shaftFill(_ p: CGPath, _ a: F) {
        shaft.addPath(tf(p, T)); shaft.setFillColor(gray: 1, alpha: a); shaft.fillPath()
    }
    func paintLine(_ p: CGPath, _ w: F, _ a: F = 0.9) {
        paint.addPath(tf(p, T)); paint.setStrokeColor(gray: 1, alpha: a); paint.setLineWidth(w * sc); paint.strokePath()
    }
    func paintFill(_ p: CGPath, _ a: F = 0.95) {
        paint.addPath(tf(p, T)); paint.setFillColor(gray: 1, alpha: a); paint.fillPath()
    }
    /// Soft grisaille shading (matting) inside a clip path.
    func paintSoft(_ clip: CGPath, _ c: CGPoint, _ r: F, _ a: F) {
        paint.saveGState(); paint.addPath(tf(clip, T)); paint.clip()
        let g = CGGradient(colorSpace: CGColorSpaceCreateDeviceGray(), colorComponents: [1, a, 1, 0], locations: [0, 1], count: 2)!
        paint.drawRadialGradient(g, startCenter: pt(c), startRadius: 0, endCenter: pt(c), endRadius: r * sc, options: [])
        paint.restoreGState()
    }
    func glow(_ x: F, _ y: F, _ r: F, _ c: RGB, _ a: F) {
        let g = grad([(0, c), (0.35, c), (1, c)], alpha: [a, a * 0.45, 0])
        emit.drawRadialGradient(g, startCenter: pt(P(x, y)), startRadius: 0, endCenter: pt(P(x, y)), endRadius: r * sc, options: [])
    }
    func emitFill(_ p: CGPath, _ c: RGB, _ a: F) {
        emit.addPath(tf(p, T)); emit.setFillColor(CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: a)); emit.fillPath()
    }
    func sparkle(_ x: F, _ y: F, _ s: F, _ a: F = 1) {
        let p = CGMutablePath()
        for i in 0..<8 {
            let ang = F(i) * .pi / 4 - .pi / 2, r = i % 2 == 0 ? s : s * 0.22
            let q = P(x + cos(ang) * r, y + sin(ang) * r)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        glow(x, y, s * 1.5, RGB(0xFFF2C0), 0.3 * a)
        emitFill(p, RGB(0xFFFBEA), 0.85 * a)
    }
}

// MARK: - Palette

let leafG = RGB(0x3FA34D), leafL = RGB(0x8BD35E), leafD = RGB(0x24713F)
let cream = RGB(0xF6EBCF), amber = RGB(0xD9902B), umber = RGB(0x6B3F26)

// MARK: - Motifs

func frog(_ c: Canvas, _ x: F, _ y: F, _ s: F, body: RGB, belly: RGB, toes: RGB, rot: F = 0, leaping: Bool = false) {
    c.push(CGAffineTransform(translationX: x, y: y).rotated(by: rot).scaledBy(x: s, y: s))
    let dark = body.k(0.74)
    if leaping {
        // hind legs sprung: thigh out to the side, shin folding back in, webbed feet spread toward the pad
        for sx: F in [-1, 1] {
            c.pane(ellipse(sx * 56, -30, 32, 18, sx * -0.12), .lin(even([body.k(1.1), dark]), P(0, -50), P(0, -10)), lw: 1.2)
            let shin = ribbon([P(sx * 82, -40), P(sx * 88, -14), P(sx * 66, 12)], w0: 22, w1: 14)
            c.pane(shin, .lin(even([body, dark]), P(0, -40), P(0, 14)), lw: 1.0)
            let foot = sm([(sx * 56, 8), (sx * 78, 16), (sx * 98, 28), (sx * 86, 32), (sx * 94, 46), (sx * 74, 38), (sx * 72, 54), (sx * 60, 34), (sx * 50, 22)])
            c.pane(foot, .lin(even([toes.k(1.1), toes.k(0.85)]), P(0, 8), P(0, 54)), lw: 0.9)
        }
    } else {
        for sx: F in [-1, 1] {
            c.pane(ellipse(sx * 50, -34, 36, 27, sx * 0.55), .lin(even([body, dark]), P(0, -60), P(0, 0)))
            let foot = sm([(sx * 50, -6), (sx * 66, -14), (sx * 74, -4), (sx * 90, -6), (sx * 80, 4), (sx * 56, 4)])
            c.pane(foot, .s(toes))
        }
    }
    let bodyP = ellipse(0, -50, 52, 47).union(ellipse(0, -90, 62, 37))
    // lit by transmission: brightest in the middle of the sheet, darker toward the lead
    c.pane(bodyP, .rad(even([body.k(1.2), body.k(1.02), dark]), P(-8, -78), 88), lw: 1.35)
    c.pane(bodyP.intersection(ellipse(-34, -128, 64, 34, -0.25)), .rad(even([body.k(1.32), body.k(1.1)]), P(-30, -118), 50), lw: 0.8)
    c.pane(bodyP.intersection(ellipse(78, -36, 52, 70, 0.3)), .lin(even([body.k(0.96), dark.k(0.86)]), P(30, -70), P(64, -20)), lw: 0.8)
    let bellyP = ellipse(0, -40, 32, 30)
    c.pane(bellyP, .lin(even([belly, belly.k(0.9)]), P(0, -70), P(0, -10)))
    c.paintSoft(bodyP, P(0, -6), 60, 0.45)
    // spots
    for (sx, sy, r) in [(F(-30), F(-62), F(8)), (F(36), F(-58), F(6)), (F(-14), F(-100), F(5))] {
        c.pane(circle(sx, sy, r), .s(dark.k(0.95)), lw: 0.45)
    }
    // eyes
    for sx: F in [-1, 1] {
        c.pane(ellipse(sx * 34, -118, 24, 22), .lin(even([body.k(1.2), body]), P(0, -140), P(0, -100)))
        c.pane(circle(sx * 34, -117, 15), .rad(even([RGB(0xFFF9D2), RGB(0xF3D76B)]), P(sx * 30, -122), 18), lw: 0.8)
        c.paintFill(ellipse(sx * 34 + sx * 2, -115, 7.5, 9), 0.97)
        c.glow(sx * 34 + 3, -121, 5, RGB(0xFFFFFF), 0.9)
        c.pane(ellipse(sx * 42, -82, 11, 7), .s(RGB(0xF59AA6)), lw: 0.5)   // cheeks
    }
    c.paintLine(sm([(-28, -84), (-10, -74), (10, -74), (28, -84)], closed: false), 3.6, 0.92)
    c.paintFill(circle(-6, -96, 2.2)); c.paintFill(circle(6, -96, 2.2))
    // arms
    if leaping {
        // arms flung up: "wheee!"
        for sx: F in [-1, 1] {
            c.pane(ribbon([P(sx * 40, -60), P(sx * 62, -80), P(sx * 74, -110)], w0: 18, w1: 13), .lin(even([body.k(1.1), body]), P(0, -60), P(0, -110)), lw: 0.9)
            c.pane(ellipse(sx * 75, -116, 12, 9, sx * 0.5), .s(toes), lw: 0.6)
            for (tx, ty) in [(F(64), F(-128)), (F(76), F(-134)), (F(88), F(-126))] { c.pane(circle(sx * tx, ty, 6.5), .s(toes), lw: 0.5) }
        }
    } else {
        for sx: F in [-1, 1] {
            c.pane(ellipse(sx * 28, -14, 11, 18, sx * -0.2), .s(body))
            for t: F in [-1, 0, 1] { c.pane(circle(sx * 28 + t * 9, 2, 5), .s(toes), lw: 0.45) }
        }
    }
    c.pop()
}

func frogFace(_ c: Canvas, _ x: F, _ y: F, _ s: F, _ body: RGB) {
    c.push(CGAffineTransform(translationX: x, y: y).scaledBy(x: s, y: s))
    c.pane(ellipse(0, 6, 46, 30), .lin(even([body.k(1.15), body.k(0.85)]), P(0, -20), P(0, 36)), lw: 0.9)
    for sx: F in [-1, 1] {
        c.pane(circle(sx * 25, -20, 16), .s(body.k(1.1)), lw: 0.8)
        c.pane(circle(sx * 25, -20, 10), .s(RGB(0xFFF6CC)), lw: 0.6)
        c.paintFill(circle(sx * 26, -19, 5))
        c.pane(ellipse(sx * 30, 12, 7, 4.5), .s(RGB(0xF59AA6)), lw: 0.4)
    }
    c.paintLine(sm([(-20, 10), (-6, 19), (6, 19), (20, 10)], closed: false), 3.4)
    c.pop()
}

func fish(_ c: Canvas, _ x: F, _ y: F, _ L: F, flip: Bool, body: RGB, head: RGB, fin: RGB, belly: RGB, stripes: Bool = false, rot: F = 0) {
    var t = CGAffineTransform(translationX: x, y: y).rotated(by: rot).scaledBy(x: flip ? -L : L, y: L)
    t = t.scaledBy(x: 0.01, y: 0.01)   // local coordinates in % of length
    c.push(t)
    let tail = sm([(-38, 0), (-62, -24), (-56, -4), (-54, 0), (-56, 4), (-62, 24)])
    c.pane(tail, .lin(even([fin, fin.k(0.8)]), P(-40, 0), P(-62, 0)))
    c.leadLine(line([(-42, 0), (-58, -14)]), 0.45); c.leadLine(line([(-42, 0), (-58, 14)]), 0.45)
    let dorsal = sm([(12, -20), (-2, -38), (-14, -36), (-28, -12)])
    c.pane(dorsal, .s(fin))
    c.pane(sm([(-6, 16), (-16, 30), (-26, 22), (-24, 10)]), .s(fin.k(0.92)))
    let bodyP = sm([(50, 2), (40, -13), (16, -22), (-12, -19), (-34, -8), (-41, 0), (-34, 8), (-12, 18), (16, 20), (40, 12)])
    c.pane(bodyP, .lin(even([body.k(1.1), body, belly]), P(0, -22), P(0, 20)), lw: 1.3)
    let headCut = CGMutablePath()
    headCut.move(to: P(20, -40)); headCut.addCurve(to: P(20, 40), control1: P(6, -12), control2: P(6, 12))
    headCut.addLine(to: P(80, 40)); headCut.addLine(to: P(80, -40)); headCut.closeSubpath()
    c.pane(bodyP.intersection(headCut), .lin(even([head.k(1.1), head]), P(30, -20), P(30, 20)))
    let bellyCut = bodyP.intersection(sm([(18, 4), (0, 10), (-30, 6), (-40, 40), (40, 40)]))
    c.pane(bellyCut, .s(belly), lw: 0.6)
    if stripes {
        for sx: F in [-4, -18] { c.pane(sm([(sx, -19), (sx + 7, -19), (sx + 6, 6), (sx - 1, 6)]), .s(body.k(0.55)), lw: 0.4) }
    } else {
        for row in 0..<3 { for col in 0..<4 {
            let sx = F(8 - col * 11) - F(row % 2) * 5, sy = F(-10 + row * 8)
            c.paintLine(sm([(sx, sy - 4), (sx - 4, sy), (sx, sy + 4)], closed: false), 0.9, 0.45)
        } }
    }
    c.pane(sm([(14, 4), (4, 12), (2, 4)]), .s(fin.k(1.05)), lw: 0.5)    // pectoral fin
    c.pane(circle(34, -4, 6.5), .s(RGB(0xFFF8DA)), lw: 0.7)
    c.paintFill(circle(35, -3.5, 3.4))
    c.glow(36.5, -6, 2.2, RGB(0xFFFFFF), 0.9)
    c.paintLine(sm([(48, 5), (43, 7)], closed: false), 1.2, 0.8)
    c.pop()
}

func snail(_ c: Canvas, _ x: F, _ y: F, _ s: F, flip: Bool = false, glow: Bool = false, shell: [RGB] = [RGB(0xF0A23A), RGB(0xFFD872), RGB(0xE07A26), RGB(0xFFEAA8)]) {
    c.push(CGAffineTransform(translationX: x, y: y).scaledBy(x: flip ? -s : s, y: s))
    let bodyC = RGB(0xEAD9AA)
    if glow { c.glow(-10, -50, 70, shell[1], 0.22) }
    for (sx, ex, ey) in [(F(58), F(66), F(-62)), (F(66), F(86), F(-54))] {
        c.pane(ribbon([P(sx, -30), P((sx + ex) / 2, (ey - 30) / 2 - 3), P(ex, ey)], w0: 6, w1: 5), .s(bodyC.k(0.92)), lw: 0.6)
        c.pane(circle(ex, ey, 6), .s(bodyC), lw: 0.6); c.paintFill(circle(ex + 1, ey, 2.6))
    }
    let foot = sm([(-78, 0), (-40, -8), (10, -10), (44, -18), (60, -38), (76, -34), (76, -12), (66, 2), (20, 5)])
    c.pane(foot, .lin(even([bodyC.k(1.08), bodyC.k(0.86)]), P(0, -30), P(0, 5)), lw: 1.1)
    c.paintLine(sm([(62, -18), (68, -15), (72, -18)], closed: false), 2.2, 0.8)
    c.paintFill(circle(70, -28, 2.4))
    let cx: F = -10, cy: F = -50
    for i in 0..<4 {
        let r = 46 - F(i) * 11.5
        c.pane(circle(cx + F(i) * 5, cy + F(i) * 3.5, r), .rad(even([shell[i].k(1.15), shell[i], shell[i].k(0.86)]), P(cx + F(i) * 5 - 6, cy - 12), r * 1.4), lw: i == 0 ? 1.3 : 0.7)
    }
    c.pop()
}

func lilyPad(_ c: Canvas, _ x: F, _ y: F, _ rx: F, _ ry: F, base: RGB = leafG, flower: Bool = false, gilded: Bool = false) {
    let notch: F = .pi / 2 + 0.25
    func pad(_ dy: F) -> CGPath {
        let p = CGMutablePath(); p.move(to: P(x, y + dy))
        for i in 0...60 {
            let a = notch + 0.32 + F(i) / 60 * (2 * .pi - 0.64)
            p.addLine(to: P(x + cos(a) * rx, y + dy + sin(a) * ry))
        }
        p.closeSubpath(); return p
    }
    c.pane(pad(7), .s(base.k(0.55)), lw: 1.2)
    let top = pad(0)
    c.pane(top, .lin(even([base.k(1.25), base, base.k(0.8)]), P(x, y - ry), P(x, y + ry)), lw: 1.2)
    if gilded { c.goldLine(top, 1.5) }
    for k in 0..<6 {
        let a = notch + 0.32 + (F(k) + 0.5) / 6 * (2 * .pi - 0.64)
        c.leadLine(line([(x, y), (x + cos(a) * rx * 0.96, y + sin(a) * ry * 0.96)]), 0.42)
    }
    if flower {
        let fx = x - rx * 0.35, fy = y - 4
        for i in 0..<7 {
            let a = -F.pi / 2 + (F(i) - 3) * 0.42
            c.pane(ellipse(fx + cos(a) * 20, fy + sin(a) * 22, 11, 24, a + .pi / 2), .lin(even([RGB(0xFFD3E6), RGB(0xE8669E)]), P(fx, fy - 46), P(fx, fy)), lw: 0.6)
        }
        for i in 0..<5 {
            let a = -F.pi / 2 + (F(i) - 2) * 0.5
            c.pane(ellipse(fx + cos(a) * 12, fy + sin(a) * 12, 7, 15, a + .pi / 2), .s(RGB(0xFFE7F1)), lw: 0.5)
        }
        c.pane(circle(fx, fy - 10, 8), .s(RGB(0xFFD24A)), lw: 0.6)
    }
}

/// A lit core and lead joints across a ribbon, so a stem reads as glass segments light passes through.
func glassStem(_ c: Canvas, _ pts: [CGPoint], w0: F, w1: F, _ col: RGB, joints: [Int]) {
    let a = pts[0], b = pts[1]
    let nx = -(b.y - a.y), ny = b.x - a.x, nl = max(0.001, sqrt(nx * nx + ny * ny))
    let side = P(a.x + nx / nl * w0 * 0.5, a.y + ny / nl * w0 * 0.5), other = P(a.x - nx / nl * w0 * 0.5, a.y - ny / nl * w0 * 0.5)
    c.pane(ribbon(pts, w0: w0, w1: w1), .lin([(0, col.k(0.86)), (0.45, col.k(1.24)), (1, col.k(0.9))], other, side), lw: 1.0)
    let n = pts.count
    for j in joints where j > 0 && j < n - 1 {
        let a = pts[j - 1], b = pts[j + 1]
        var nx = -(b.y - a.y), ny = b.x - a.x
        let l = max(0.001, sqrt(nx * nx + ny * ny)); nx /= l; ny /= l
        let hw = (w0 + (w1 - w0) * F(j) / F(n - 1)) * 0.5
        c.leadLine(line([(pts[j].x - nx * hw, pts[j].y - ny * hw), (pts[j].x + nx * hw, pts[j].y + ny * hw)]), 0.8)
    }
}

func plantRibbon(_ c: Canvas, _ bx: F, _ by: F, _ h: F, _ sway: F, _ w: F, _ col: RGB, phase: F = 0) {
    var pts: [CGPoint] = []
    for i in 0...8 {
        let t = F(i) / 8
        pts.append(P(bx + sway * sin(t * 2.6 + phase) * t, by - h * t))
    }
    glassStem(c, pts, w0: w, w1: w * 0.55, col, joints: [3, 6])
}

func leafyStem(_ c: Canvas, _ bx: F, _ by: F, _ h: F, _ sway: F, _ col: RGB, leafCol: RGB) {
    var pts: [CGPoint] = []
    for i in 0...10 { let t = F(i) / 10; pts.append(P(bx + sway * sin(t * 3) * t, by - h * t)) }
    glassStem(c, pts, w0: 13, w1: 9, col, joints: [3, 7])
    for i in 2...9 {
        let p = pts[i], side: F = i % 2 == 0 ? 1 : -1
        let a = side * (0.9 - F(i) * 0.04) - .pi / 2
        let len: F = 34 - F(i) * 1.4
        let cx = p.x + cos(a) * len * 0.55, cy = p.y + sin(a) * len * 0.55
        let leaf = ellipse(cx, cy, len * 0.55, 10.5, a)
        c.pane(leaf, .lin(even([leafCol.k(1.25), leafCol.k(0.95)]), P(cx, cy - 12), P(cx, cy + 12)), lw: 0.85)
        c.leadLine(line([(p.x + cos(a) * 10, p.y + sin(a) * 10), (p.x + cos(a) * len * 0.8, p.y + sin(a) * len * 0.8)]), 0.4)
    }
}

func cattail(_ c: Canvas, _ bx: F, _ by: F, _ h: F, _ lean: F) {
    let top = P(bx + lean, by - h)
    c.pane(ribbon([P(bx, by), P(bx + lean * 0.4, by - h * 0.5), top], w0: 11, w1: 8), .lin(even([RGB(0x7FB04A), RGB(0x4F7F32)]), P(bx - 6, 0), P(bx + 6, 0)), lw: 0.9)
    c.pane(ribbon([P(top.x, top.y - 20), P(top.x + lean * 0.04, top.y - 36), P(top.x + lean * 0.08, top.y - 52)], w0: 7, w1: 4), .s(RGB(0x7A9A3E)), lw: 0.7)
    let head = ellipse(top.x + lean * 0.04, top.y + 6, 11, 34, atan2(lean, h))
    c.pane(head, .lin(even([RGB(0xA0623A), RGB(0x6A3A20)]), P(top.x - 12, 0), P(top.x + 12, 0)), lw: 0.9)
    c.paintSoft(head, P(top.x + 8, top.y + 30), 30, 0.4)
}

func grassTuft(_ c: Canvas, _ bx: F, _ by: F, _ h: F, _ col: RGB, n: Int = 5, seed: Int = 0) {
    for i in 0..<n {
        let t = F(i) / F(max(1, n - 1)) - 0.5
        let hh = h * (0.7 + 0.3 * F((i * 7 + seed * 3) % 5) / 4)
        let pts = [P(bx + t * 30, by), P(bx + t * 40 + t * 18, by - hh * 0.5), P(bx + t * 90, by - hh)]
        c.pane(ribbon(pts, w0: 15, w1: 3), .lin(even([col.k(1.25), col.k(0.85)]), P(bx, by - hh), P(bx, by)), lw: 0.8)
    }
}

func iris(_ c: Canvas, _ x: F, _ y: F, _ s: F) {
    let petal = RGB(0x7A4FD0), light = RGB(0xB9A2F2)
    c.pane(ribbon([P(x, y + 60 * s), P(x + 2, y + 20 * s), P(x, y)], w0: 9, w1: 7), .s(RGB(0x4E8A3C)), lw: 0.8)
    for i in [-1, 1] as [F] {
        c.pane(ellipse(x + i * 14 * s, y + 8 * s, 9 * s, 20 * s, i * 0.6), .lin(even([light, petal]), P(x, y - 10), P(x, y + 30 * s)), lw: 0.6)
    }
    c.pane(ellipse(x, y - 14 * s, 9 * s, 21 * s), .lin(even([light.k(1.1), petal]), P(x, y - 36 * s), P(x, y)), lw: 0.6)
    c.pane(ellipse(x, y + 12 * s, 8 * s, 15 * s), .s(petal.k(0.8)), lw: 0.6)
    c.paintFill(ellipse(x, y + 6 * s, 2.5 * s, 7 * s), 0.6)
}

/// A small fish far back in the water (depth layer): painted onto the water glass in thin grisaille, no lead of its own.
func farFish(_ c: Canvas, _ x: F, _ y: F, _ L: F, flip: Bool, _ a: F = 0.32) {
    c.push(CGAffineTransform(translationX: x, y: y).scaledBy(x: (flip ? -L : L) * 0.01, y: L * 0.01))
    c.paintFill(sm([(-36, 0), (-62, -22), (-54, 0), (-62, 22)]), a * 0.85)
    c.paintFill(sm([(50, 2), (36, -15), (0, -21), (-34, -8), (-41, 0), (-34, 8), (0, 19), (36, 13)]), a)
    c.paintFill(sm([(10, -20), (-4, -34), (-16, -32), (-24, -12)]), a * 0.85)
    c.paintFill(circle(32, -4, 4), min(1, a * 2.2))
    c.pop()
}

let hudTeal = RGB(0x2A9690), hudAmber = RGB(0xD0892C), hudRuby = RGB(0xA62A3A)

func panel(_ c: Canvas, _ x: F, _ y: F, _ w: F, _ h: F, _ r: F, seams: [F] = [], tints: [RGB]) {
    let fw: F = 12
    let outer = rrect(x, y, w, h, r), inner = rrect(x + fw, y + fw, w - 2 * fw, h - 2 * fw, r - fw * 0.8)
    // frame: a ring of amber jewel segments
    let ring = outer.subtracting(inner)
    let cx = x + w / 2, cy = y + h / 2
    let nSeg = max(8, Int((w + h) * 2 / 150))
    let ambers = [RGB(0xF2B440), RGB(0xD98A22), RGB(0xE8A23A), RGB(0xC9741C)]
    for k in 0..<nSeg {
        let a0 = F(k) / F(nSeg) * 2 * .pi, a1 = F(k + 1) / F(nSeg) * 2 * .pi
        let wedge = line([(cx, cy), (cx + cos(a0) * w * 2, cy + sin(a0) * h * 2), (cx + cos((a0 + a1) / 2) * w * 2, cy + sin((a0 + a1) / 2) * h * 2), (cx + cos(a1) * w * 2, cy + sin(a1) * h * 2)])
        wedge.closeSubpath()
        let col = ambers[k % ambers.count]
        c.pane(ring.intersection(wedge), .lin(even([col.k(1.2), col, col.k(0.85)]), P(x, y), P(x, y + h)), lw: 1.1)
    }
    c.leadLine(outer, 1.7)
    // body: one sheet of jewel glass per item group, lit from behind (bright heart, deeper toward the lead)
    let xs = [x] + seams + [x + w]
    for k in 0..<(xs.count - 1) {
        let band = rect(xs[k], y - 10, xs[k + 1] - xs[k], h + 20)
        let t = tints[k % tints.count]
        c.pane(inner.intersection(band), .rad([(0, t.k(1.3)), (0.45, t.k(1.04)), (1, t.k(0.72))], P((xs[k] + xs[k + 1]) / 2 - 10, y + h * 0.4), max(h, xs[k + 1] - xs[k]) * 0.75), lw: 1.0)
    }
}

func jewelButton(_ c: Canvas, _ cx: F, _ cy: F, _ r: F, _ ring: RGB, _ inner: RGB, count: Int, selected: Bool, icon: () -> Void) {
    let lit: F = selected ? 1.2 : 1, ri: F = 0.72
    c.pane(circle(cx, cy, r), .rad(even([ring.k(1.35 * lit), ring.k(lit), ring.k(0.62 * lit)]), P(cx + r * 0.3, cy - r * 0.4), r * 1.3), lw: 1.5)
    // count: small gold roundels set into the lower arc of the ring, each leaded in like a jewel
    let pipA = (0..<count).map { F.pi / 2 + (F($0) - F(count - 1) / 2) * 0.37 }
    for k in 0..<8 {   // faceted ring (no facet lead through a roundel)
        let a = F(k) / 8 * 2 * .pi + 0.2
        if pipA.contains(where: { abs($0 - a) < 0.24 }) { continue }
        c.leadLine(line([(cx + cos(a) * r * ri, cy + sin(a) * r * ri), (cx + cos(a) * r, cy + sin(a) * r)]), 0.5)
    }
    c.pane(circle(cx, cy, r * ri), .rad(even([inner.k(1.12 * lit), inner.k(lit), inner.k(0.88)]), P(cx + r * 0.2, cy - r * 0.3), r), lw: 1.0, opal: !selected)
    icon()
    let pm = r * (1 + ri) / 2, pr = r * 0.105
    for a in pipA {
        let q = P(cx + cos(a) * pm, cy + sin(a) * pm)
        c.pane(circle(q.x, q.y, pr), .rad(even([RGB(0xFFF4C0), RGB(0xF4C14A), RGB(0xD08A1E)]), P(q.x - pr * 0.3, q.y - pr * 0.3), pr * 1.3), lw: 0.6)
    }
    if selected { c.goldLine(circle(cx, cy, r), 1.6); c.goldLine(circle(cx, cy, r * ri), 1.1) }
}

// MARK: - Scene

func dragonfly(_ c: Canvas, _ x: F, _ y: F, _ s: F, _ rot: F) {
    c.push(CGAffineTransform(translationX: x, y: y).rotated(by: rot).scaledBy(x: s, y: s))
    for (a, l) in [(F(-0.35), F(64)), (F(0.25), F(56))] {
        for sgn: F in [-1, 1] {
            let wx = sgn * cos(a) * l * 0.55, wy = -6 + sin(a) * l * 0.55 * sgn * 0.6 - 8
            c.pane(ellipse(wx, wy, l * 0.55, 12, sgn * a * 0.6), .lin(even([RGB(0xF2FDFF), RGB(0x9EDDF0), RGB(0xC9B8F2)]), P(wx - l * 0.5, 0), P(wx + l * 0.5, 0)), lw: 0.6, opal: true)
            c.leadLine(line([(wx - sgn * l * 0.45 * cos(a * 0.6), wy - sgn * l * 0.45 * sin(sgn * a * 0.6) * sgn), (wx + sgn * l * 0.4 * cos(a * 0.6), wy + l * 0.4 * sin(sgn * a * 0.6))]), 0.3)
        }
    }
    let body = ribbon([P(-2, -4), P(4, 40), P(12, 96)], w0: 13, w1: 6)
    c.pane(body, .lin(even([RGB(0x22C3CF), RGB(0x2A63D6), RGB(0x5A3FC0)]), P(0, 0), P(0, 96)), lw: 0.8)
    for t: F in [26, 44, 62, 78] { c.leadLine(line([(-6 + t * 0.1, t), (10 + t * 0.1, t)]), 0.3) }
    c.pane(circle(-2, -12, 11), .s(RGB(0x23A6E0)), lw: 0.7)
    c.pane(circle(-8, -19, 6.5), .rad(even([RGB(0xB8F5C8), RGB(0x3FBF77)]), P(-9, -21), 8), lw: 0.5)
    c.pane(circle(4, -19, 6.5), .rad(even([RGB(0xB8F5C8), RGB(0x3FBF77)]), P(3, -21), 8), lw: 0.5)
    c.pop()
}

func drop(_ c: Canvas, _ x: F, _ y: F, _ s: F, _ cols: [RGB]) -> CGPath {
    let d = sm([(x, y - 52 * s), (x + 26 * s, y - 12 * s), (x + 34 * s, y + 14 * s), (x + 20 * s, y + 38 * s), (x, y + 44 * s), (x - 20 * s, y + 38 * s), (x - 34 * s, y + 14 * s), (x - 26 * s, y - 12 * s)])
    c.pane(d, .rad(even(cols), P(x + 10 * s, y - 10 * s), 70 * s), lw: 1.2)
    return d
}

func drawScene(_ c: Canvas, phone: Bool) {
    let Wu = c.Wu
    // side inset: iPhone landscape keeps HUD cards >= 60 pt from the edges (Dynamic Island side)
    let inset: F = phone ? 156 : 44
    let sun = P(Wu * (phone ? 0.478 : 0.485), 104); c.sun = sun
    // iPhone: the water line sits a little higher so the water, not the earth, is the big area
    let surf: F = phone ? 404 : 432; c.surf = surf
    let dy = surf - 432

    // tray: iPhone tiles ~68 pt across, lifted clear of the home indicator (~22 pt); iPad tiles ~110 pt.
    // The tray is set into the earth under the pond bed: a strip of sand and gravel runs above it,
    // so stems, snails and plants all root on the bed and nothing hides behind the tray.
    let br: F = phone ? 86 : 66, gap: F = phone ? 28 : 32, pad: F = phone ? 24 : 30, vpad: F = phone ? 14 : 22
    let tw = 4 * 2 * br + 3 * gap + 2 * pad, th: F = 2 * br + 2 * vpad
    let tx = Wu / 2 - tw / 2, ty = 1000 - (phone ? 56 : 26) - th
    // iPhone keeps a clear band of earth between the pebble row and the tray
    let fl = ty - (phone ? 58 : 30)
    func bcx(_ i: Int) -> F { tx + pad + br + F(i) * (2 * br + gap) }
    let ik = br / 70
    // narrow earth banks at the sides, so the water is the dominant area
    let bk: F = phone ? 0.6 : 0.68
    func bx(_ f: F) -> F { f < 0.5 ? Wu * f * bk : Wu * (1 - (1 - f) * bk) }

    // Sky: sunburst cathedral glass (far layer: thinner leads)
    c.pane(rect(-10, -10, Wu + 20, 470 + dy), .rad([(0, RGB(0xFFE29A)), (0.07, RGB(0xFFD27A)), (0.17, RGB(0xFFBE5C)), (0.28, RGB(0xF4D08E)),
                                                    (0.40, RGB(0x9FDCCF)), (0.58, RGB(0x58B4DD)), (0.80, RGB(0x2F78C6)), (1, RGB(0x2A4C9E))], sun, 1150), lw: 0)
    var rings: [F] = [70]
    while rings.last! < 1800 { rings.append(rings.last! * 1.48 + 40) }
    for (i, r) in rings.enumerated() where i > 0 {
        var pts: [CGPoint] = []
        for k in 0..<72 { let a = F(k) / 72 * 2 * .pi; let rr = r * (1 + 0.035 * sin(5 * a + F(i) * 1.7)); pts.append(P(sun.x + cos(a) * rr, sun.y + sin(a) * rr)) }
        c.leadLine(smooth(pts), 0.6)
    }
    let nRays = 30
    for k in 0..<nRays {
        let a0 = F(k) / F(nRays) * 2 * .pi
        let startRing = k % 2 == 0 ? 0 : 1 + (k / 2) % 2
        var pts: [CGPoint] = []
        for j in 0...24 {
            let r = rings[startRing] + F(j) * 70
            let a = a0 + r * 0.00035
            pts.append(P(sun.x + cos(a) * r, sun.y + sin(a) * r))
        }
        c.leadLine(smooth(pts, closed: false), 0.6)
    }
    // sun: pale-gold glass, not a white glare; leads run through it like every other pane
    c.pane(circle(sun.x, sun.y, 70), .rad(even([RGB(0xFFE7A0), RGB(0xFFCF68), RGB(0xF2A436)]), sun, 74), lw: 1.2)
    c.pane(circle(sun.x, sun.y, 44), .rad(even([RGB(0xFFEDB4), RGB(0xFFD77E)]), P(sun.x - 8, sun.y - 10), 50), lw: 0.6)
    c.pane(circle(sun.x, sun.y, 18), .s(RGB(0xFFE9A8)), lw: 0.5)
    for k in 0..<8 { let a = F(k) / 8 * 2 * .pi + 0.2; c.leadLine(line([(sun.x + cos(a) * 44, sun.y + sin(a) * 44), (sun.x + cos(a) * 70, sun.y + sin(a) * 70)]), 0.5) }
    for k in 0..<5 { let a = F(k) / 5 * 2 * .pi + 0.6; c.leadLine(line([(sun.x + cos(a) * 18, sun.y + sin(a) * 18), (sun.x + cos(a) * 44, sun.y + sin(a) * 44)]), 0.45) }
    c.glow(sun.x, sun.y, 150, RGB(0xFFD27A), 0.12)

    // Clouds (opalescent glass), clear of the HUD, the hills and the dragonfly
    func cloud(_ x: F, _ y: F, _ s: F) {
        let base = rrect(x - 104 * s, y - 10 * s, 218 * s, 44 * s, 22 * s)
        var p: CGPath = base
        // puffs laid back to front, so the cames between them follow the curve of each puff
        let puffs: [(F, F, F)] = [(95, 12, 26), (-70, 0, 40), (50, -12, 44), (-15, -30, 56)]
        for (dx, dy, r) in puffs { p = p.union(circle(x + dx * s, y + dy * s, r * s)) }
        c.pane(p, .rad([(0, RGB(0xFFF2CC)), (0.5, RGB(0xFFE2A6)), (1, RGB(0xF4C08A))], P(x - 30 * s, y - 50 * s), 150 * s), lw: 1.1, opal: true)
        // a came drops from each crevice between two puffs, so every puff is its own sheet
        let order = [puffs[1], puffs[3], puffs[2], puffs[0]]   // left to right
        for k in 0..<3 {
            let (ax, ay, ar) = order[k], (bx2, by2, br2) = order[k + 1]
            let c1 = P(x + ax * s, y + ay * s), c2 = P(x + bx2 * s, y + by2 * s), r1 = ar * s, r2 = br2 * s
            let ddx = c2.x - c1.x, ddy = c2.y - c1.y, d = sqrt(ddx * ddx + ddy * ddy)
            let a = (r1 * r1 - r2 * r2 + d * d) / (2 * d), h = sqrt(max(0, r1 * r1 - a * a))
            let mx = c1.x + a * ddx / d, my = c1.y + a * ddy / d
            let ix = mx + h * ddy / d, iy = my - h * ddx / d   // the upper crossing (y down)
            c.leadLine(sm([(ix, iy), (ix + 5 * s, (iy + y + 14 * s) / 2), (ix + 2 * s, y + 14 * s)], closed: false), 0.8)
        }
        let low = p.intersection(sm([(x - 200 * s, y + 8 * s), (x - 40 * s, y + 18 * s), (x + 60 * s, y + 4 * s), (x + 200 * s, y + 14 * s), (x + 200 * s, y + 90 * s), (x - 200 * s, y + 90 * s)]))
        c.pane(low, .lin(even([RGB(0xF8D2A8), RGB(0xEEB28C)]), P(x, y), P(x, y + 40 * s)), lw: 1.0, opal: true)
    }
    // each cloud sits between two sunburst rings, so no ring lead pokes out under it like a stick
    // (iPhone: tucked low behind the hills, under the larger meter)
    if phone { cloud(sun.x + 770, 266, 0.48) } else { cloud(sun.x + 488, 212, 0.56) }

    // Far hills: emerald / teal sheets lit from behind, cut into panes like the fields
    func hill(_ base: F, _ amp: F, _ ph: F) -> CGMutablePath {
        var pts: [CGPoint] = [P(-20, 470 + dy)]
        for i in 0...24 { let x = -20 + (Wu + 40) * F(i) / 24; pts.append(P(x, base - amp * (0.5 + 0.5 * sin(x / 170 + ph)) - amp * 0.4 * sin(x / 61 + ph * 2))) }
        pts.append(P(Wu + 20, 470 + dy))
        let p = CGMutablePath(); p.move(to: pts[0])
        let curve = Array(pts.dropFirst().dropLast())
        p.addLine(to: curve[0])
        for e in smoothSegments(curve) { p.addCurve(to: e.2, control1: e.0, control2: e.1) }
        p.addLine(to: pts.last!); p.closeSubpath(); return p
    }
    let back = hill(318 + dy, 46, 0.6)
    let hillCols: [RGB] = [RGB(0x2E9A82), RGB(0x3FB08C), RGB(0x23847A), RGB(0x4CB596), RGB(0x2A8F6C)]
    let nB = Int(Wu / 200) + 2
    for i in 0..<nB {
        let x0 = F(i) * 200 - 80, x1 = x0 + 200
        let lean: F = i % 2 == 0 ? -60 : -20
        let strip = line([(x0, 200 + dy), (x1, 200 + dy), (x1 + lean - 20 * F(i % 3), 480 + dy), (x0 + (i % 2 == 0 ? -20 : -60) - 20 * F((i + 2) % 3), 480 + dy)])
        strip.closeSubpath()
        let col = hillCols[i % hillCols.count]
        c.pane(back.intersection(strip), .lin(even([col.k(1.14), col.k(0.84)]), P(0, 262 + dy), P(0, 380 + dy)), lw: 0.55)
    }
    // middle distance: patchwork fields, medium leads
    let frontHill = hill(372 + dy, 30, 2.1)
    let fields: [RGB] = [RGB(0x7CBA52), RGB(0xB4C85A), RGB(0x5FA65E), RGB(0xCDBE62), RGB(0x92C462)]
    let nF = Int(Wu / 150) + 1
    for i in 0..<nF {
        func skew(_ j: Int) -> F { j % 2 == 0 ? 55 : -35 }
        let x0 = F(i) * 150 - 40, x1 = x0 + 150
        let strip = line([(x0, 300 + dy), (x1, 300 + dy), (x1 + skew(i + 1), 480 + dy), (x0 + skew(i), 480 + dy)])
        strip.closeSubpath()
        let f = frontHill.intersection(strip)
        c.pane(f, .lin(even([fields[i % fields.count].k(1.08), fields[i % fields.count].k(0.88)]), P(0, 330 + dy), P(0, 440 + dy)), lw: 0.6)
        c.paintLine(line([(x0 + 20, 400 + dy), (x0 + 120, 392 + dy)]), 1.0, 0.15)
    }

    // Pond basin. Water is a touch murky in the deep: the clarity pointer sits at 4 of 5 and wears
    // the same teal-green as the upper water.
    let wallMid = (452 + dy + fl - 62) / 2 + 18
    let floorPts: [(F, F)] = [(-30, 392 + dy), (bx(0.06), 398 + dy), (bx(0.105), 452 + dy), (bx(0.125), wallMid), (bx(0.15), fl - 62), (bx(0.22), fl - 14),
                              (Wu * 0.5, fl), (bx(0.80), fl - 16), (bx(0.885), fl - 58), (bx(0.915), wallMid - 10), (bx(0.935), 455 + dy), (bx(0.965), 398 + dy), (Wu + 30, 392 + dy)]
    func floorAt(_ x: F) -> F {
        for k in 0..<(floorPts.count - 1) where x >= floorPts[k].0 && x <= floorPts[k + 1].0 {
            let t = (x - floorPts[k].0) / (floorPts[k + 1].0 - floorPts[k].0)
            return floorPts[k].1 + (floorPts[k + 1].1 - floorPts[k].1) * t
        }
        return fl
    }
    let water = rect(-10, surf - 6, Wu + 20, 1000 - surf + 20)
    c.pane(water, .lin([(0, RGB(0x96E6D2)), (0.2, RGB(0x6ACDBE)), (0.6, RGB(0x3A92A2)), (1, RGB(0x3F7F70))], P(0, surf), P(0, fl + 10)), lw: 1.0)
    let depth = fl - surf + 30
    for (i, x0) in [Wu * 0.36, Wu * 0.47, Wu * 0.585, Wu * 0.70].enumerated() {
        let w0: F = 46 + F(i % 2) * 22, slope: F = (x0 - sun.x) / (surf - sun.y) * 0.55 - 0.08
        let p = line([(x0, surf), (x0 + w0, surf), (x0 + w0 + 90 + slope * depth, surf + depth), (x0 + slope * depth - 24, surf + depth)]); p.closeSubpath()
        c.shaftFill(p, 1)   // no pane of its own: it lightens the water panes it passes through
    }
    // water leads: one detail weight; long swells, joined by a few gentle S-shaped cames (wave-shaped panes)
    var rowY: [F] = []
    var yy = surf + 78; while yy < fl + 40 { rowY.append(yy); yy += 84 }
    func rowAt(_ k: Int, _ x: F) -> F { k < 0 ? surf + 10 : (k >= rowY.count ? 1010 : rowY[k] + 15 * sin(x / 150 + F(k) * 1.3)) }
    for k in 0..<rowY.count {
        var pts: [CGPoint] = []
        for i in 0...60 { let x = -20 + (Wu + 40) * F(i) / 60; pts.append(P(x, rowAt(k, x))) }
        c.leadLine(smooth(pts, closed: false), 0.75)
    }
    var rng = UInt64(12345)
    func rnd() -> F { rng = rng &* 6364136223846793005 &+ 1442695040888963407; return F((rng >> 33) % 100000) / 100000 }
    for k in -1..<rowY.count {
        var x = rnd() * 160 + F((k + 2) % 2) * 120
        while x < Wu {
            let s: F = k % 2 == 0 ? 1 : -1
            let ya = rowAt(k, x), yb = rowAt(k + 1, x + 24 * s)
            c.leadLine(sm([(x, ya - 2), (x + 16 * s, (ya + yb) / 2), (x + 24 * s, yb + 2)], closed: false), 0.75)
            x += 150 + rnd() * 120
        }
    }
    // the waterline: a row of aqua highlight panes of uneven depth (warmer under the sun), not one pale band
    var sp: [CGPoint] = [P(-20, surf - 8)]
    for i in 0...40 { let x = -20 + (Wu + 40) * F(i) / 40; sp.append(P(x, surf + 10 + 5 * sin(x / 40) + 4 * sin(x / 13 + 1))) }
    sp.append(P(Wu + 20, surf - 8))
    let strip = smooth(sp, closed: true)
    var wx: F = -20, wk = 0
    while wx < Wu + 20 {
        let w = 110 + rnd() * 90
        let cut = line([(wx, surf - 30), (wx + w + 8, surf - 30), (wx + w - 8, surf + 30), (wx - 16, surf + 30)]); cut.closeSubpath()
        let warm = max(0, 1 - abs(wx + w / 2 - sun.x) / 420)
        let base = (wk % 2 == 0 ? RGB(0x9FE3D2) : RGB(0x86D6CB)).mix(RGB(0xF2E6A6), warm * 0.55)
        c.pane(strip.intersection(cut), .lin(even([base.k(1.12), base.k(0.9)]), P(0, surf - 8), P(0, surf + 16)), lw: 0.9)
        wx += w; wk += 1
    }

    // depth layer: dim far plants and small far fish behind everything else in the water
    for (fx, h, sw) in [(F(0.33), F(0.62), F(18)), (F(0.42), F(0.45), F(-14)), (F(0.62), F(0.55), F(16)), (F(0.69), F(0.38), F(-12))] {
        let x = Wu * fx, by = floorAt(x) + 10
        var pts: [CGPoint] = []
        for i in 0...6 { let t = F(i) / 6; pts.append(P(x + sw * sin(t * 2.4) * t, by - (fl - surf) * h * t)) }
        c.pane(ribbon(pts, w0: 18, w1: 11), .lin(even([RGB(0x4FA9A0), RGB(0x2F7E80)]), pts.last!, pts[0]), lw: 0.8)
    }
    if phone {
        farFish(c, Wu * 0.36, surf + 70, 62, flip: false)
        farFish(c, Wu * 0.66, surf + 150, 56, flip: true)
    } else {
        farFish(c, Wu * 0.30, surf + 80, 70, flip: false)
        farFish(c, Wu * 0.345, surf + 112, 54, flip: false, 0.26)
        farFish(c, Wu * 0.70, surf + 250, 64, flip: true)
    }

    // lily-pad stems: thin translucent glass with a lit core, a gentle curve and lead joints
    let padX: [F] = [Wu * 0.20, Wu * 0.365, Wu * 0.53, Wu * 0.73]
    let bend: [F] = [50, -60, -40, -55]
    for (i, x) in padX.enumerated() {
        var pts: [CGPoint] = []
        let y0 = surf + 8, y1 = floorAt(x + bend[i]) + 6
        for j in 0...12 { let t = F(j) / 12; pts.append(P(x + bend[i] * t * t + 14 * sin(t * 4.2 + F(i) * 2) * t, y0 + t * (y1 - y0))) }
        glassStem(c, pts, w0: 13, w1: 11, RGB(0x5DB85E), joints: [4, 8])
    }

    // underwater plants
    let plantSets: [(F, F)] = phone ? [(0.155, 1), (0.235, -1), (0.865, 1), (0.785, -1)] : [(0.155, 1), (0.855, -1)]
    let ph = (fl - surf) / (800 - surf)
    for (fx, dir) in plantSets {
        let bx = Wu * fx, by = floorAt(bx) + 14
        plantRibbon(c, bx - 30, by, 330 * ph, 46 * dir, 22, RGB(0x34A066), phase: 0.3)
        plantRibbon(c, bx + 6, by, 400 * ph, -40 * dir, 24, RGB(0x55BE68), phase: 1.2)
        plantRibbon(c, bx + 40, by, 280 * ph, 34 * dir, 20, RGB(0x3FAE7C), phase: 2.0)
        leafyStem(c, bx + 80 * dir, by + 4, 300 * ph, 24 * dir, RGB(0x5CAF52), leafCol: RGB(0x86CC60))
    }
    // cause and effect 1: the leafy plant breathes out oxygen bubbles that rise to the surface
    do {
        let (fx, dir) = plantSets[0]
        let bx = Wu * fx + 80 * dir + 18, top = floorAt(Wu * fx) + 18 - 300 * ph
        var y = top - 18, k = 0
        while y > surf + 26 {
            let r: F = 5 + F(k % 3) * 2.2
            let x = bx + 10 * sin(F(k) * 1.4)
            c.pane(circle(x, y, r), .rad(even([RGB(0xFFFFFF), RGB(0xBDEFF2)]), P(x - 2, y - 2), r * 1.3), lw: 0.45, opal: true)
            y -= 26 + F(k) * 3; k += 1
        }
    }

    // fish (placed clear of the stems); iPad fish are larger so the open water feels lived in
    let fsz: F = phone ? 1 : 1.25
    let ofx = Wu * 0.445, ofy: F = phone ? surf + 150 : surf + 160
    fish(c, ofx, ofy, 180 * fsz, flip: false, body: RGB(0xF08A2C), head: RGB(0xF7A443), fin: RGB(0xFFC96B), belly: RGB(0xFFE3A6), rot: -0.06)
    for b in [(F(8), F(-40), F(7)), (F(22), F(-80), F(10)), (F(12), F(-128), F(6))] {
        let bxp = ofx + 95 * fsz + b.0, byp = ofy - 10 + b.1 * (phone ? 0.8 : 1)
        c.pane(circle(bxp, byp, b.2), .rad(even([RGB(0xFFFFFF), RGB(0xBDEFF2)]), P(bxp - 3, byp - 3), b.2 * 1.2), lw: 0.5, opal: true)
    }
    fish(c, Wu * 0.645, phone ? surf + 92 : surf + 92, 128 * fsz, flip: true, body: RGB(0x3D86DA), head: RGB(0x5BA4EE), fin: RGB(0x9FD3FF), belly: RGB(0xDDF1FF), rot: 0.05)
    fish(c, phone ? Wu * 0.615 : Wu * 0.60, fl - (phone ? 58 : 72), 112 * fsz, flip: false, body: RGB(0xB9C93A), head: RGB(0xCFD85A), fin: RGB(0xF3884A), belly: RGB(0xF6F1B5), stripes: true, rot: 0.08)
    if phone {
        fish(c, Wu * 0.14 + 40, surf + 120, 104, flip: false, body: RGB(0xE0507A), head: RGB(0xF07898), fin: RGB(0xFFB3C8), belly: RGB(0xFFE1EA), rot: 0.04)
    }

    // earth: banks and floor, a calm mosaic of large irregular amber / sienna / garnet panes, lit from behind like the rest
    c.soilOn = true
    let g = CGMutablePath()
    g.addPath(sm(floorPts, closed: false))
    g.addLine(to: P(Wu + 30, 1020)); g.addLine(to: P(-30, 1020)); g.closeSubpath()
    c.pane(g, .s(RGB(0x8A4A2A)), lw: 1.2)
    let earth: [RGB] = [RGB(0x9A6030), RGB(0x84422C), RGB(0x9C7038), RGB(0x7C3A30), RGB(0x8E5634), RGB(0x926636)]
    let cw: F = 150, chh: F = 112
    let ncx = Int((Wu + 80) / cw) + 1, ncy = Int((1040 - 360) / chh) + 1
    var vt: [[CGPoint]] = []
    for j in 0...ncy {
        var row: [CGPoint] = []
        for i in 0...ncx {
            let jx = (i == 0 || i == ncx) ? 0 : (rnd() - 0.5) * cw * 0.62
            row.append(P(-40 + F(i) * cw + jx, 360 + dy + F(j) * chh + (rnd() - 0.5) * chh * 0.6))
        }
        vt.append(row)
    }
    for j in 0..<ncy { for i in 0..<ncx {
        let q = CGMutablePath(); q.addLines(between: [vt[j][i], vt[j][i + 1], vt[j + 1][i + 1], vt[j + 1][i]]); q.closeSubpath()
        let piece = g.intersection(q)
        if piece.isEmpty || piece.boundingBoxOfPath.width < 2 { continue }
        let cxp = (vt[j][i].x + vt[j + 1][i + 1].x) / 2, cyp = (vt[j][i].y + vt[j + 1][i + 1].y) / 2
        let deep = min(1, max(0, (cyp - floorAt(cxp) - 30) / 220))
        let col = earth[Int(rnd() * F(earth.count)) % earth.count]
        let v = (0.88 + rnd() * 0.18) * (1 - 0.10 * deep)
        c.pane(piece, .rad([(0, col.k(v * 1.3).mix(RGB(0xF2B45A), 0.1)), (0.5, col.k(v)), (1, col.k(v * 0.8))], P(cxp - 10, cyp - 12), cw * 0.8), lw: 0.9)
    } }
    // a few pebbles set into the lead junctions
    let stones: [RGB] = [RGB(0xC89452), RGB(0xA8624A), RGB(0x7AA08C), RGB(0xD2B072)]
    var si = 0
    for j in 1..<ncy { for i in 1..<ncx {
        let v = vt[j][i]
        let r = 10 + rnd() * 7
        guard rnd() < 0.22, g.contains(P(v.x, v.y - r - 14)), g.contains(P(v.x - r - 12, v.y)), g.contains(P(v.x + r + 12, v.y)) else { continue }
        let st = stones[si % stones.count]; si += 1
        c.pane(ellipse(v.x, v.y, r * 1.25, r * 0.95, (rnd() - 0.5) * 0.8), .rad(even([st.k(1.2), st.k(0.9), st.k(0.65)]), P(v.x - 3, v.y - 5), r * 1.5), lw: 0.9)
    } }
    // three leaded roots hanging from each bank, and a big agate set low in the earth
    func root(_ pts: [CGPoint], _ w: F) {
        glassStem(c, pts, w0: w, w1: w * 0.35, RGB(0x6E3424), joints: pts.count > 3 ? [1, 2] : [1])
    }
    for side: F in [0, 1] {
        func X(_ f: F) -> F { side == 0 ? Wu * f * bk : Wu - Wu * f * bk }
        let sg: F = side == 0 ? 1 : -1
        root([P(X(0.03), 404 + dy), P(X(0.036), 450 + dy), P(X(0.026), 500 + dy), P(X(0.034), 548 + dy)], 19)
        root([P(X(0.062), 410 + dy), P(X(0.068), 444 + dy), P(X(0.082) - sg * 4, 476 + dy)], 15)
        root([P(X(0.012), 420 + dy), P(X(0.010), 470 + dy), P(X(0.016), 512 + dy)], 12)
        // a little cluster of river stones low in the earth: irregular, each with a lit cap facet
        let r: F = phone ? 36 : 42, sx = X(0.095), sy = min(phone ? 884 : 872, 1000 - r * 1.2)
        if g.contains(P(sx, sy - r * 1.1)) {
            for (ox, oy, rr, col) in [(F(-1.25), F(0.45), F(0.5), RGB(0x6E9A86)), (F(1.3), F(0.5), F(0.6), RGB(0xA23C34)), (F(0), F(0), F(1), RGB(0xC8873E))] {
                let x0 = sx + ox * r * sg, y0 = sy + oy * r, R = r * rr
                var pts: [CGPoint] = []
                for k in 0..<8 { let a = F(k) / 8 * 2 * .pi; let q = R * (0.86 + 0.26 * rnd()); pts.append(P(x0 + cos(a) * q * 1.3, y0 + sin(a) * q * 0.9)) }
                let st = smooth(pts)
                c.pane(st, .rad(even([col.k(1.15), col, col.k(0.72)]), P(x0 - R * 0.3, y0 - R * 0.3), R * 1.6), lw: 1.1)
                c.pane(st.intersection(ellipse(x0 - R * 0.5, y0 - R * 0.38, R * 0.6, R * 0.34, -0.45)), .rad(even([col.k(1.5), col.k(1.2)]), P(x0 - R * 0.55, y0 - R * 0.45), R * 0.6), lw: 0.6)
            }
        }
    }
    // sand bed in strips with gravel resting on it: the strip above the tray where everything roots
    let sandBand = g.intersection(sm(floorPts.map { ($0.0, $0.1 + 26) } + [(Wu + 30, 300), (-30, 300)]))
    var sx0: F = -30, sk = 0
    let sands = [RGB(0xF1CF7E), RGB(0xE4B865), RGB(0xF5DB98)]
    while sx0 < Wu + 30 {
        let w = 70 + rnd() * 70
        let strip = line([(sx0, 300), (sx0 + w, 300), (sx0 + w + 10, 1000), (sx0 + 10, 1000)]); strip.closeSubpath()
        let piece = sandBand.intersection(strip)
        if !piece.isEmpty { c.pane(piece, .lin(even([sands[sk % 3].k(1.08), sands[sk % 3].k(0.86)]), P(0, fl - 40), P(0, fl + 30)), lw: 0.7) }
        sx0 += w; sk += 1
    }
    var px0 = Wu * 0.14
    while px0 < Wu * 0.9 {
        let fy = floorAt(px0)
        let r = 11 + rnd() * 11
        c.pane(ellipse(px0, fy + 4, r * 1.3, r * 0.78, (rnd() - 0.5) * 0.5), .rad(even([stones[si % 4].k(1.2), stones[si % 4].k(0.8)]), P(px0 + 6, fy - 4), r * 1.6), lw: 0.8)
        px0 += r * 2.4 + rnd() * 40; si += 1
    }
    c.soilOn = false
    // cause and effect 2: a snail grazing the algae off a rock leaves it sparkling clean
    let rkx = Wu * 0.865, rb = floorAt(rkx) - 6
    let rock = sm([(Wu * 0.825, rb + 4), (Wu * 0.84, rb - 40), (Wu * 0.88, rb - 50), (Wu * 0.905, rb - 14), (Wu * 0.9, rb + 12), (Wu * 0.84, rb + 16)])
    c.pane(rock, .rad(even([RGB(0x9C93C0), RGB(0x5C5680)]), P(Wu * 0.87, rb - 54), 90), lw: 1.0)
    let algae = rock.intersection(sm([(Wu * 0.80, rb - 60), (Wu * 0.858, rb - 64), (Wu * 0.852, rb - 20), (Wu * 0.866, rb + 30), (Wu * 0.80, rb + 30)]))
    c.pane(algae, .lin(even([RGB(0x9DA53A), RGB(0x5E6E2A)]), P(0, rb - 50), P(0, rb + 20)), lw: 0.7)
    for k in 0..<3 {
        let ax = Wu * 0.836 + F(k) * 9, ay = rb - 30 + F(k) * 6
        c.pane(ribbon([P(ax, ay), P(ax - 8, ay - 16), P(ax - 4, ay - 30)], w0: 7, w1: 4), .s(RGB(0x86962E)), lw: 0.45)
    }
    snail(c, Wu * 0.878, rb - 40, 0.58, flip: true, glow: true)
    c.sparkle(Wu * 0.9, rb - 28, 11, 0.9); c.sparkle(Wu * 0.888, rb - 2, 8, 0.8)
    let lsx = Wu * 0.19
    snail(c, lsx, floorAt(lsx) - 2, 0.58, glow: true, shell: [RGB(0xF27BA8), RGB(0xFFC4DA), RGB(0xE0558C), RGB(0xFFE5EF)])
    if phone { snail(c, Wu * 0.262, floorAt(Wu * 0.262) - 2, 0.52, glow: true, shell: [RGB(0xF5B23E), RGB(0xFFE08A), RGB(0xE8892E), RGB(0xFFF0C0)]) }

    // banks: grass top, irises left, cattails right (kept below the HUD)
    let leftTop = sm([(-30, 402 + dy), (-30, 372 + dy), (bx(0.03), 366 + dy), (bx(0.075), 380 + dy), (bx(0.105), 408 + dy), (bx(0.08), 414 + dy), (bx(0.02), 410 + dy)])
    c.pane(leftTop, .lin(even([RGB(0x8DD05A), RGB(0x4E9A3E)]), P(0, 366 + dy), P(0, 412 + dy)), lw: 1.0)
    let rightTop = sm([(Wu + 30, 402 + dy), (Wu + 30, 370 + dy), (bx(0.97), 364 + dy), (bx(0.93), 380 + dy), (bx(0.905), 408 + dy), (bx(0.93), 414 + dy), (bx(0.98), 410 + dy)])
    c.pane(rightTop, .lin(even([RGB(0x8DD05A), RGB(0x4E9A3E)]), P(0, 366 + dy), P(0, 412 + dy)), lw: 1.0)
    grassTuft(c, bx(0.02), 380 + dy, 90, RGB(0x5DAE4A), n: 6, seed: 1)
    iris(c, bx(0.045), 300 + dy, 1.15)
    iris(c, bx(0.085), 318 + dy, 0.95)
    grassTuft(c, bx(0.07), 396 + dy, 70, RGB(0x4E9A3E), n: 5, seed: 2)
    cattail(c, bx(0.912), 404 + dy, 104, -16)
    cattail(c, bx(0.938), 394 + dy, 122, -5)
    cattail(c, bx(0.962), 396 + dy, 96, 6)
    grassTuft(c, bx(0.95), 400 + dy, 90, RGB(0x5DAE4A), n: 6, seed: 3)

    // dragonfly: bigger, jewel-bright, against open sun-ray glass
    dragonfly(c, Wu * (phone ? 0.385 : 0.392), phone ? 292 : 262, phone ? 1.05 : 1.15, 1.25)

    // lily pads + resident frogs (foreground: heavier leads)
    lilyPad(c, padX[0], surf, 92, 25)
    frog(c, padX[0] + 4, surf - 4, 0.8, body: RGB(0x56B947), belly: RGB(0xE4EE9A), toes: RGB(0x9BD86A))
    lilyPad(c, padX[1], surf + 2, 62, 18, base: RGB(0x4BA857), flower: true)
    if phone { lilyPad(c, Wu * 0.86, surf + 2, 58, 17, base: RGB(0x4BA857), flower: true) }
    lilyPad(c, padX[3], surf, 88, 24, base: RGB(0x46A25A))
    frog(c, padX[3] - 2, surf - 4, 0.76, body: RGB(0x2FB5A0), belly: RGB(0xD7F4D2), toes: RGB(0xF59A3E))
    // the landing pad: a brighter, back-lit sheet with a gold came round its rim (no glow)
    lilyPad(c, padX[2], surf, 98, 26, base: RGB(0x74D060), gilded: true)
    c.paintSoft(ellipse(padX[2], surf, 98, 26), P(padX[2] + 10, surf - 2), 70, 0.3)

    // ---- foreground: UI (the HUD floats a little in front of the window and casts a soft shadow) ----
    c.frontOn = true

    // tray
    panel(c, tx, ty, tw, th, 44, seams: (0..<3).map { bcx($0) + br + gap / 2 }, tints: [hudRuby, hudTeal, hudAmber, hudTeal])
    let bcy = ty + th / 2
    jewelButton(c, bcx(0), bcy, br, RGB(0x2E9E58), RGB(0xD3EEC4), count: 5, selected: false) {
        c.push(CGAffineTransform(translationX: bcx(0), y: bcy).scaledBy(x: 0.9 * ik, y: 0.9 * ik))
        c.pane(ribbon([P(0, 40), P(4, 0), P(-2, -40)], w0: 8, w1: 5), .s(RGB(0x3E8E3E)), lw: 0.6)
        for (dx, dy, a) in [(F(-18), F(12), F(-2.4)), (F(20), F(-4), F(-0.7)), (F(-16), F(-22), F(-2.3)), (F(14), F(-34), F(-0.9))] {
            c.pane(ellipse(dx, dy, 20, 10, a), .lin(even([RGB(0x9FE07A), RGB(0x4FAE4A)]), P(0, -40), P(0, 30)), lw: 0.6)
        }
        c.pop()
    }
    jewelButton(c, bcx(1), bcy, br, RGB(0xD98A1E), RGB(0xF8E2B6), count: 2, selected: false) {
        snail(c, bcx(1) + 6 * ik, bcy + 30 * ik, 0.54 * ik)
    }
    jewelButton(c, bcx(2), bcy, br, RGB(0x2E66D0), RGB(0xC6DDF7), count: 3, selected: false) {
        fish(c, bcx(2), bcy + 2 * ik, 88 * ik, flip: false, body: RGB(0xF08A2C), head: RGB(0xF7A443), fin: RGB(0xFFC96B), belly: RGB(0xFFE3A6))
    }
    jewelButton(c, bcx(3), bcy, br, RGB(0xD8435C), RGB(0xF9D3D8), count: 1, selected: true) {
        frogFace(c, bcx(3), bcy + 4 * ik, 0.86 * ik, RGB(0x56B947))
    }

    // quest card: goal (one bold house = a home for frogs) | progress slots. Larger on iPhone.
    let qx = inset, qy: F = 24, qs: F = phone ? 1.3 : 1
    c.push(CGAffineTransform(translationX: qx, y: qy).scaledBy(x: qs, y: qs).translatedBy(x: -qx, y: -qy))
    let gr: F = phone ? 62 : 58, sr: F = phone ? 60 : 42, qp: F = phone ? 18 : 22, fk = sr / 42
    let qh = 2 * gr + 2 * qp, hy = qy + qh / 2
    let goalX = qx + qp + gr, divX = goalX + gr + 26
    let s0 = divX + 30 + sr, sStep = 2 * sr + 12
    let qw = s0 + 2 * sStep + sr + qp - qx
    panel(c, qx, qy, qw, qh, 36, seams: [divX], tints: [hudAmber, hudRuby])
    c.pane(circle(goalX, hy, gr), .rad(even([RGB(0x9BE6DA), RGB(0x3EA7C4), RGB(0x2A7FB0)]), P(goalX + 16, hy - 26), gr * 1.3), lw: 1.4)
    let house = line([(goalX - 30, hy + 38), (goalX - 30, hy - 2), (goalX + 30, hy - 2), (goalX + 30, hy + 38)]); house.closeSubpath()
    c.pane(house, .lin(even([RGB(0xFFF2C4), RGB(0xF2C86A)]), P(0, hy - 2), P(0, hy + 38)), lw: 1.1)
    let roof = line([(goalX - 46, hy + 2), (goalX, hy - 42), (goalX + 46, hy + 2)]); roof.closeSubpath()
    c.pane(roof, .lin(even([RGB(0xF27A5A), RGB(0xC2402E)]), P(0, hy - 42), P(0, hy + 2)), lw: 1.1)
    let door = CGMutablePath()
    door.move(to: P(goalX - 11, hy + 38)); door.addLine(to: P(goalX - 11, hy + 18))
    door.addArc(center: P(goalX, hy + 18), radius: 11, startAngle: .pi, endAngle: 0, clockwise: false)
    door.addLine(to: P(goalX + 11, hy + 38)); door.closeSubpath()
    c.pane(door, .lin(even([RGB(0x6FCB58), RGB(0x3E9A3E)]), P(0, hy + 8), P(0, hy + 38)), lw: 0.8)
    // arrow on the seam: goal -> progress
    let arrow = line([(divX - 12, hy - 30), (divX + 20, hy), (divX - 12, hy + 30)]); arrow.closeSubpath()
    c.pane(arrow, .lin(even([RGB(0xFFE9A0), RGB(0xE7A93A)]), P(divX, hy - 30), P(divX, hy + 30)), lw: 1.0)
    for i in 0..<3 {
        let sxp = s0 + F(i) * sStep
        if i < 2 {
            c.pane(circle(sxp, hy, sr), .rad(even([RGB(0xFFF4C6), RGB(0xF1C75E)]), P(sxp + 10, hy - 16), sr * 1.2), lw: 1.1)
            frogFace(c, sxp, hy + 5 * fk, 0.62 * fk, i == 0 ? RGB(0x56B947) : RGB(0x2FB5A0))
        } else {
            c.pane(circle(sxp, hy, sr), .rad(even([RGB(0xFFF6D8), RGB(0xF2E2B4)]), P(sxp, hy), sr), lw: 1.1, opal: true)
            c.push(CGAffineTransform(translationX: sxp, y: hy + 5 * fk).scaledBy(x: 0.62 * fk, y: 0.62 * fk))
            let ghost = ellipse(0, 6, 46, 30).union(circle(-25, -20, 16)).union(circle(25, -20, 16))
            c.pane(ghost, .lin(even([RGB(0xD5EEDB), RGB(0xB3D9BF)]), P(0, -36), P(0, 36)), lw: 1.0, opal: true)
            c.pop()
            c.goldLine(circle(sxp, hy, sr), 1.5)
        }
    }
    c.pop()

    // water clarity meter: murky drop | five steps from muddy to clear | clear drop. The pond is at 4 of 5:
    // that step is the brightest sheet and wears a gold came; the step still to come is dim glass.
    // iPhone: scaled so each drop section is a >= 60 pt target.
    let ms: F = phone ? 1.6 : 1
    let barW: F = phone ? 190 : 232, gh: F = 116, gp: F = 18, dw: F = 72
    let gw = gp + dw + 12 + barW + 12 + dw + gp
    let gx = Wu - inset - gw * ms, gy: F = 24
    c.push(CGAffineTransform(translationX: gx, y: gy).scaledBy(x: ms, y: ms).translatedBy(x: -gx, y: -gy))
    let gcy = gy + gh / 2
    let s1 = gx + gp + dw + 12, s2 = s1 + barW + 12
    panel(c, gx, gy, gw, gh, 34, seams: [s1 - 6, s2 - 6], tints: [hudTeal, hudRuby, hudAmber])
    _ = drop(c, gx + gp + dw / 2, gcy + 4, 0.92, [RGB(0xC4A86A), RGB(0x8A6A34), RGB(0x5A4422)])
    for (dx, dy) in [(F(-9), F(6)), (F(10), F(18)), (F(-2), F(27)), (F(13), F(-2))] { c.paintFill(circle(gx + gp + dw / 2 + dx, gcy + 4 + dy, 3.2), 0.55) }
    let cd = gx + gw - gp - dw / 2
    _ = drop(c, cd, gcy + 4, 0.92, [RGB(0xC8F7FF), RGB(0x3AA4E8), RGB(0x1F5FBF)])
    let barH: F = 58, barY = gcy - barH / 2
    let bar = rrect(s1, barY, barW, barH, 18)
    let steps = [RGB(0x7A4E22), RGB(0x9A8E26), RGB(0x3FA048), RGB(0x1FB8B0), RGB(0x8FEAF6)]
    let level = 3
    for i in 0..<5 {
        let x0 = s1 + F(i) * barW / 5
        let seg = bar.intersection(rect(x0, barY - 5, barW / 5, barH + 10))
        let k: F = i == level ? 1.25 : (i > level ? 0.55 : 1)
        let col = steps[i]
        c.pane(seg, .rad(even([col.k(1.3 * k), col.k(k), col.k(0.75 * k)]), P(x0 + barW / 10, barY + barH * 0.4), barH * 0.8), lw: 1.0, opal: i > level)
        if i == level { c.goldLine(seg, 1.5) }
    }
    c.pop()

    c.frontOn = false

    // the leap: the frog picked in the tray (glowing tile) is in mid-air above the glowing pad.
    // One short arc of gold beads, small near the frog and growing toward the pad, says where it lands.
    let fx = padX[2] + (phone ? 112 : 124), fy: F = phone ? 300 : 302, fs: F = 0.95, frot: F = -0.16
    let l0 = P(fx - 46, fy + 74), l2 = P(padX[2] + 12, surf - 18), l1 = P(l2.x + 30, l0.y - 6)
    func arc(_ t: F) -> CGPoint { P((1 - t) * (1 - t) * l0.x + 2 * (1 - t) * t * l1.x + t * t * l2.x, (1 - t) * (1 - t) * l0.y + 2 * (1 - t) * t * l1.y + t * t * l2.y) }
    for k in 0..<5 {
        let t = 0.06 + F(k) / 4 * 0.86, q = arc(t), r: F = 4.5 + t * 6.5
        c.pane(circle(q.x, q.y, r), .rad(even([RGB(0xFFF3B8), RGB(0xF0A626)]), P(q.x, q.y), r * 1.1), lw: 0.5)
        c.glow(q.x, q.y, r * 2.6, RGB(0xFFD978), 0.28)
    }
    // the leaping frog (focal action): a pane of the window like the others, lit through, no cast shadow
    frog(c, fx, fy, fs, body: RGB(0x4AA846), belly: RGB(0xE8F2AC), toes: RGB(0x8ACB62), rot: frot, leaping: true)
    for (x, y, s) in [(fx - 120, fy - 40, F(14)), (padX[2] - 120, surf - 46, F(16))] {
        c.sparkle(x, y, s)
    }
    c.leadLine(rect(0, 0, Wu, 1000), 2.2)
}

// MARK: - Light-through-glass pass

@inline(__always) func hash(_ x: Int32, _ y: Int32, _ s: Int32) -> Float {
    var h = UInt32(bitPattern: x &* 374761393 &+ y &* 668265263 &+ s &* 1442695041)
    h = (h ^ (h >> 13)) &* 1274126177
    h ^= h >> 16
    return Float(h & 0xFFFFFF) / Float(0xFFFFFF)
}
@inline(__always) func vnoise(_ x: Float, _ y: Float, _ s: Int32) -> Float {
    let xi = Int32(floor(x)), yi = Int32(floor(y))
    let fx = x - floor(x), fy = y - floor(y)
    let ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy)
    let a = hash(xi, yi, s), b = hash(xi + 1, yi, s), c = hash(xi, yi + 1, s), d = hash(xi + 1, yi + 1, s)
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy
}
@inline(__always) func fbm(_ x: Float, _ y: Float, _ s: Int32, _ oct: Int = 4) -> Float {
    var v: Float = 0, amp: Float = 0.5, f: Float = 1, norm: Float = 0
    for o in 0..<oct { v += amp * vnoise(x * f, y * f, s &+ Int32(o) &* 17); norm += amp; amp *= 0.5; f *= 2.03 }
    return v / norm
}

func boxBlur(_ a: inout [Float], _ W: Int, _ H: Int, _ r: Int, passes: Int) {
    if r < 1 { return }
    var tmp = [Float](repeating: 0, count: W * H)
    let inv = 1 / Float(2 * r + 1)
    a.withUnsafeMutableBufferPointer { A in
        tmp.withUnsafeMutableBufferPointer { B in
            for _ in 0..<passes {
                for y in 0..<H {
                    let row = y * W
                    var acc: Float = 0
                    for k in -r...r { acc += A[row + min(max(k, 0), W - 1)] }
                    for x in 0..<W {
                        B[row + x] = acc * inv
                        acc += A[row + min(x + r + 1, W - 1)] - A[row + max(x - r, 0)]
                    }
                }
                for x in 0..<W {
                    var acc: Float = 0
                    for k in -r...r { acc += B[min(max(k, 0), H - 1) * W + x] }
                    for y in 0..<H {
                        A[y * W + x] = acc * inv
                        acc += B[min(y + r + 1, H - 1) * W + x] - B[max(y - r, 0) * W + x]
                    }
                }
            }
        }
    }
}

func render(_ W: Int, _ H: Int, phone: Bool, out: String) {
    let c = Canvas(W, H)
    drawScene(c, phone: phone)
    let N = W * H, u = Float(c.u)
    func bytes(_ ctx: CGContext, _ n: Int) -> UnsafeMutablePointer<UInt8> { ctx.data!.bindMemory(to: UInt8.self, capacity: n) }
    let col = bytes(c.color, N * 4), ld = bytes(c.lead, N), pt = bytes(c.paint, N), mt = bytes(c.mat, N), fr = bytes(c.front, N), em = bytes(c.emit, N * 4)
    let gd = bytes(c.gold, N), shm = bytes(c.shaft, N), so = bytes(c.soil, N)

    // 0. float planes, lightly smoothed (CoreGraphics dithers 8-bit gradients; the grain would bloat the JPEG)
    func plane(_ src: UnsafeMutablePointer<UInt8>, _ stride: Int, _ off: Int, unpremul: Bool) -> [Float] {
        var a = [Float](repeating: 0, count: N)
        for i in 0..<N {
            let v = Float(src[i * stride + off]) / 255
            if unpremul { let al = Float(src[i * stride + 3]) / 255; a[i] = al > 0 ? v / al : 0 } else { a[i] = v }
        }
        boxBlur(&a, W, H, 1, passes: 2); return a
    }
    let cR = plane(col, 4, 0, unpremul: true), cG = plane(col, 4, 1, unpremul: true), cB = plane(col, 4, 2, unpremul: true)
    let eR = plane(em, 4, 0, unpremul: false), eG = plane(em, 4, 1, unpremul: false), eB = plane(em, 4, 2, unpremul: false)
    let pF = plane(pt, 1, 0, unpremul: false)

    // 1. label glass regions separated by lead
    var label = [Int32](repeating: -1, count: N)
    var nLabels: Int32 = 0
    var stack: [Int] = []; stack.reserveCapacity(1 << 16)
    for i in 0..<N where label[i] == -1 && ld[i] < 120 {
        label[i] = nLabels; stack.append(i)
        while let j = stack.popLast() {
            let x = j % W, y = j / W
            if x > 0, label[j - 1] == -1, ld[j - 1] < 120 { label[j - 1] = nLabels; stack.append(j - 1) }
            if x < W - 1, label[j + 1] == -1, ld[j + 1] < 120 { label[j + 1] = nLabels; stack.append(j + 1) }
            if y > 0, label[j - W] == -1, ld[j - W] < 120 { label[j - W] = nLabels; stack.append(j - W) }
            if y < H - 1, label[j + W] == -1, ld[j + W] < 120 { label[j + W] = nLabels; stack.append(j + W) }
        }
        nLabels += 1
    }
    // light shafts: each pane they cross is lit as a whole (a lighter sheet), so the shaft steps along the came grid
    var shSum = [Float](repeating: 0, count: Int(nLabels)), shCnt = shSum
    for i in 0..<N where label[i] >= 0 { shSum[Int(label[i])] += Float(shm[i]) / 255; shCnt[Int(label[i])] += 1 }
    let shaftOf = (0..<Int(nLabels)).map { k -> Float in let a = shSum[k] / max(1, shCnt[k]); let t = min(1, max(0, (a - 0.10) / 0.35)); return t * t * (3 - 2 * t) }
    var goldF = [Float](repeating: 0, count: N)
    for i in 0..<N { goldF[i] = Float(gd[i]) / 255 }
    boxBlur(&goldF, W, H, max(1, Int(1.2 * u)), passes: 2)

    // 2. lead fields
    var leadF = [Float](repeating: 0, count: N)
    for i in 0..<N { leadF[i] = Float(ld[i]) / 255 }
    var bevel = leadF; boxBlur(&bevel, W, H, max(1, Int(1.6 * u)), passes: 2)
    var near = leadF; boxBlur(&near, W, H, max(2, Int(4.5 * u)), passes: 2)
    var shadow = [Float](repeating: 0, count: N)
    let sdx = Int(-10 * u), sdy = Int(18 * u)
    for y in 0..<H { for x in 0..<W {
        let sx = x - sdx, sy = y - sdy
        if sx >= 0, sx < W, sy >= 0, sy < H { shadow[y * W + x] = Float(fr[sy * W + sx]) / 255 }
    } }
    boxBlur(&shadow, W, H, Int(9 * u), passes: 3)

    let sunX = Float(c.sun.x) * u, sunY = Float(c.sun.y) * u, surfY = Float(c.surf) * u
    var outR = [Float](repeating: 0, count: N), outG = outR, outB = outR

    for y in 0..<H {
        for x in 0..<W {
            let i = y * W + x
            let lab = label[i]
            let lr = Float(lab == -1 ? 0 : lab)
            let rj = hash(Int32(lr), 3, 99), rh = hash(Int32(lr), 7, 99), rs = hash(Int32(lr), 11, 99), ra = hash(Int32(lr), 13, 99)
            // each sheet of glass has its own make: 0 streaky cathedral, 1 hammered, 2 seedy, 3 wispy opalescent streaks
            let kind = Int(hash(Int32(lr), 17, 99) * 4)
            let dens = 0.90 + 0.20 * hash(Int32(lr), 19, 99)          // per-sheet density (how much light passes)
            let freq = 0.08 + 0.16 * hash(Int32(lr), 23, 99)
            let xu = Float(x) / u, yu = Float(y) / u
            // refraction: the colour inside a sheet is seen through uneven glass, so its gradient wobbles
            var r = cR[i], g = cG[i], b = cB[i]
            if lab >= 0 {
                let amp: Float = (kind == 1 ? 7 : 3.5) * u
                let ox = Int((fbm(xu / 18 + 3.1, yu / 18, 51, 2) - 0.5) * amp), oy = Int((fbm(xu / 18, yu / 18 + 7.7, 52, 2) - 0.5) * amp)
                let sx = min(max(x + ox, 0), W - 1), sy = min(max(y + oy, 0), H - 1), j = sy * W + sx
                if label[j] == lab { r = cR[j]; g = cG[j]; b = cB[j] }
            }

            let isFront = fr[i] > 127
            let opal = Float(mt[i]) / 255
            let jit: Float = isFront ? 0.75 : 1
            // per-piece hue / brightness / saturation jitter (each piece is its own sheet of glass)
            var Y = 0.299 * r + 0.587 * g + 0.114 * b
            var I = 0.596 * r - 0.274 * g - 0.322 * b
            var Q = 0.211 * r - 0.523 * g + 0.312 * b
            let th = (rh - 0.5) * 0.22 * jit, cs = cos(th), sn = sin(th)
            let sat = 1 + (rs - 0.45) * 0.35 * jit
            (I, Q) = ((I * cs - Q * sn) * sat, (I * sn + Q * cs) * sat)
            Y *= 1 + (rj - 0.5) * 0.20 * jit
            r = Y + 0.956 * I + 0.621 * Q; g = Y - 0.272 * I - 0.647 * Q; b = Y - 1.106 * I + 1.703 * Q

            // key light: the sun behind the window; deeper water receives less
            let dx = (Float(x) - sunX) / Float(H), dy = (Float(y) - sunY) / Float(H)
            let d2 = dx * dx + dy * dy
            var L: Float = 0.82 + 0.26 * exp(-d2 / 0.10)
            let isSoil = so[i] > 127
            if isSoil {
                // earth is back-lit too: a warm, even light, a little stronger toward the middle of the window
                let cx = (Float(x) / Float(W) - 0.5) * 2
                L = 0.80 + 0.08 * (1 - cx * cx) - 0.10 * max(0, Float(y) / Float(H) - 0.6)
            } else if Float(y) > surfY { L *= 1 - 0.30 * min(1, (Float(y) - surfY) / (Float(H) - surfY)) }
            if isFront { L = 0.98 }
            if lab >= 0 {
                let sa = shaftOf[Int(lab)]
                if sa > 0 { r += (0.86 - r) * sa * 0.30; g += (0.97 - g) * sa * 0.30; b += (0.90 - b) * sa * 0.30; L *= 1 + 0.10 * sa }
            }

            var T: Float = 1
            do {
                let tex: Float = isFront ? 0.9 : 1   // HUD glass has the same texture as the scene panes
                T = isFront ? 1 : dens
                let ang = ra * 3.1416
                let ca = cos(ang), sa = sin(ang)
                let warp = fbm(xu / 60, yu / 60, Int32(lab & 63), 3)
                let mott = fbm(xu / 30 + lr * 3.1, yu / 30, 5, 3) - 0.5
                T += mott * (0.10 - opal * 0.05) * tex
                switch kind {
                case 0:   // streaky cathedral: strong directional streaks + ripples
                    let streak = sin((xu * ca + yu * sa) * freq + warp * 9)
                    T += streak * 0.085 * (1 - opal) * tex
                    let rip = 1 - abs(sin((xu * sa - yu * ca) * 0.09 + fbm(xu / 28, yu / 28, 9, 3) * 8))
                    T += rip * rip * rip * 0.08 * (1 - opal) * L * tex
                case 1:   // hammered: small dimples catching light
                    let hm = fbm(xu / 11 + lr, yu / 11, 31, 2)
                    T += (hm - 0.5) * 0.20 * (1 - opal * 0.5) * tex
                case 2:   // seedy: calm sheet, many bubbles (added below)
                    T += (fbm(xu / 45, yu / 45, 61, 2) - 0.5) * 0.08 * tex
                default:  // wispy: pale streaks of white glass swirled through the colour
                    let w = max(0, sin((xu * ca + yu * sa) * freq * 0.7 + warp * 12))
                    let wk = w * w * w * 0.10 * tex
                    r += (1 - r) * wk; g += (1 - g) * wk; b += (1 - b) * wk
                }
                // seeds (tiny bubbles in the glass)
                let seedP: Float = kind == 2 ? 0.26 : 0.04
                let gx = Int32(floor(xu / 9)), gy = Int32(floor(yu / 9))
                if hash(gx, gy, 41) < seedP && opal < 0.5 {
                    let bxp = (Float(gx) + 0.2 + 0.6 * hash(gx, gy, 42)) * 9, byp = (Float(gy) + 0.2 + 0.6 * hash(gx, gy, 43)) * 9
                    let dd = sqrt((xu - bxp) * (xu - bxp) + (yu - byp) * (yu - byp))
                    let rr = 0.6 + hash(gx, gy, 44) * (kind == 2 ? 1.3 : 0.9)
                    if dd < rr { T += 0.22 * (1 - dd / rr) }
                }
                // opal: milky swirl
                if opal > 0 {
                    let sw = fbm(xu / 34 + warp * 2, yu / 34, 21, 3)
                    r += (1 - r) * opal * sw * 0.18; g += (1 - g) * opal * sw * 0.18; b += (1 - b) * opal * sw * 0.18
                }
            }
            // matting: glass darkens softly toward its lead; the bevelled edge facing the light glints
            let n = near[i]
            var matte: Float = 1 - 0.40 * min(1, n * 1.5) * (1 - opal * 0.4)
            if n > 0.04 && leadF[i] < 0.3 {
                let gnx = near[min(i + 1, N - 1)] - near[max(i - 1, 0)], gny = near[min(i + W, N - 1)] - near[max(i - W, 0)]
                let gl = sqrt(gnx * gnx + gny * gny) + 1e-5
                let lx = -dx, ly = -dy, ll = sqrt(lx * lx + ly * ly) + 1e-5
                let facing = max(0, (gnx * lx + gny * ly) / (gl * ll))       // lead lies toward the light: the edge beyond it is lit
                let band = max(0, 1 - abs(n - 0.32) / 0.22)
                matte += facing * facing * band * 0.12   // faint: panes glow from within, they are not glossy
            }

            var lit = L * T * matte
            if isFront { lit = min(lit, 1.14) }
            func tone(_ v: Float) -> Float { v < 0.78 ? v : 0.78 + 0.22 * (1 - exp(-(v - 0.78) / 0.22)) }
            var R = tone(max(0, r) * lit), G = tone(max(0, g) * lit), B = tone(max(0, b) * lit)
            // grisaille paint
            let p = pF[i]
            if p > 0 {
                R = R * (1 - p) + (R * 0.10 + 0.045) * p
                G = G * (1 - p) + (G * 0.08 + 0.030) * p
                B = B * (1 - p) + (B * 0.07 + 0.025) * p
            }
            // beveled lead
            let thr = 0.40 + 0.20 * fbm(xu / 46, yu / 46, 88, 2)
            let wide = min(1, max(0, (bevel[i] - thr + 0.07) / 0.14))
            let lm = max(leadF[i], wide * wide * (3 - 2 * wide))
            if lm > 0.01 {
                let hx = bevel[min(i + 1, N - 1)] - bevel[max(i - 1, 0)]
                let hy = bevel[min(i + W, N - 1)] - bevel[max(i - W, 0)]
                var nx = -hx * 1.7, ny = -hy * 1.7, nz: Float = 1
                let nl = sqrt(nx * nx + ny * ny + nz * nz); nx /= nl; ny /= nl; nz /= nl
                var lx = -dx, ly = -dy, lz: Float = 0.9
                let ll = sqrt(lx * lx + ly * ly + lz * lz); lx /= ll; ly /= ll; lz /= ll
                let diff = max(0, nx * lx + ny * ly + nz * lz)
                let spec = pow(max(0, (nx * lx + ny * ly + nz * (lz + 1)) / sqrt(lx * lx + ly * ly + (lz + 1) * (lz + 1))), 30)
                let pat = (fbm(xu / 4, yu / 4, 77, 3) - 0.5) * 0.09
                let base: Float = 0.085 + pat
                var lR = base * (0.7 + 0.45 * diff) + spec * 0.20, lG = base * (0.7 + 0.45 * diff) + spec * 0.19, lB = (base + 0.012) * (0.7 + 0.45 * diff) + spec * 0.17
                let gm = min(1, goldF[i] * 1.2)
                if gm > 0.01 {   // gilded came: old gold, darker in the groove, a sheen on the light-facing side
                    let sh = 0.40 + 0.48 * diff + pat * 2
                    lR += (0.80 * sh + spec * 0.40 - lR) * gm; lG += (0.60 * sh + spec * 0.34 - lG) * gm; lB += (0.26 * sh + spec * 0.20 - lB) * gm
                }
                let w = min(1, max(0, (lm - 0.25) / 0.5))
                let ww = w * w * (3 - 2 * w)
                // thin bright line on the light-facing flange of the came
                let gl = sqrt(hx * hx + hy * hy) + 1e-5, ll2 = sqrt(dx * dx + dy * dy) + 1e-5
                let face = max(0, (hx * dx + hy * dy) / (gl * ll2))
                let edge = min(1, gl * 3.5) * max(0, 1 - abs(bevel[i] - 0.45) / 0.3)
                let hl = face * edge * 0.40
                R = R * (1 - ww) + (lR + hl * 0.95) * ww; G = G * (1 - ww) + (lG + hl * 0.90) * ww; B = B * (1 - ww) + (lB + hl * 0.78) * ww
            }
            // soft shadow from foreground pieces
            if !isFront {
                let s = 1 - 0.62 * shadow[i]
                R *= s; G *= s; B *= s
            }
            outR[i] = R; outG[i] = G; outB[i] = B
        }
    }

    // 3. emissive light + bloom (light bleeding over the lead)
    var bR = [Float](repeating: 0, count: N), bG = bR, bB = bR
    for i in 0..<N {
        let er = eR[i], eg = eG[i], eb = eB[i]
        outR[i] += er * 0.6; outG[i] += eg * 0.6; outB[i] += eb * 0.6
        let lum = 0.3 * outR[i] + 0.59 * outG[i] + 0.11 * outB[i]
        let k = max(0, lum - 0.72) / 0.3
        bR[i] = outR[i] * k + er * 0.35; bG[i] = outG[i] * k + eg * 0.35; bB[i] = outB[i] * k + eb * 0.35
    }
    var wR = bR, wG = bG, wB = bB
    let r1 = Int(5 * u), r2 = Int(22 * u)
    boxBlur(&bR, W, H, r1, passes: 3); boxBlur(&bG, W, H, r1, passes: 3); boxBlur(&bB, W, H, r1, passes: 3)
    boxBlur(&wR, W, H, r2, passes: 3); boxBlur(&wG, W, H, r2, passes: 3); boxBlur(&wB, W, H, r2, passes: 3)

    // 4. compose, vignette, write JPEG
    var px = [UInt8](repeating: 255, count: N * 4)
    for y in 0..<H { for x in 0..<W {
        let i = y * W + x
        let vx = (Float(x) / Float(W) - 0.5) * 2, vy = (Float(y) / Float(H) - 0.5) * 2
        let vig = 1 - 0.16 * pow(min(1, (vx * vx * 0.6 + vy * vy) / 1.6), 1.6)
        func sh(_ v: Float) -> Float { v < 0.86 ? v : 0.86 + 0.14 * (1 - exp(-(v - 0.86) / 0.14)) }
        var R = (outR[i] + bR[i] * 0.35 + wR[i] * 0.30) * vig
        var G = (outG[i] + bG[i] * 0.35 + wG[i] * 0.28) * vig
        var B = (outB[i] + bB[i] * 0.35 + wB[i] * 0.24) * vig
        let Yl = 0.299 * R + 0.587 * G + 0.114 * B
        R = Yl + (R - Yl) * 1.16; G = Yl + (G - Yl) * 1.16; B = Yl + (B - Yl) * 1.16
        R = sh(max(0, (R - 0.5) * 1.06 + 0.5)); G = sh(max(0, (G - 0.5) * 1.06 + 0.5)); B = sh(max(0, (B - 0.5) * 1.06 + 0.5))
        px[i * 4] = UInt8(max(0, min(255, R * 255)))
        px[i * 4 + 1] = UInt8(max(0, min(255, G * 255)))
        px[i * 4 + 2] = UInt8(max(0, min(255, B * 255)))
    } }
    // JPEG-friendly chroma: smooth Cb/Cr over 2x2-ish (ImageIO keeps full-res chroma)
    var cb = [Float](repeating: 0, count: N), cr = cb
    for i in 0..<N {
        let R = Float(px[i * 4]), G = Float(px[i * 4 + 1]), B = Float(px[i * 4 + 2])
        cb[i] = -0.1687 * R - 0.3313 * G + 0.5 * B; cr[i] = 0.5 * R - 0.4187 * G - 0.0813 * B
    }
    boxBlur(&cb, W, H, 1, passes: 1); boxBlur(&cr, W, H, 1, passes: 1)
    for i in 0..<N {
        let Y = 0.299 * Float(px[i * 4]) + 0.587 * Float(px[i * 4 + 1]) + 0.114 * Float(px[i * 4 + 2])
        px[i * 4] = UInt8(max(0, min(255, Y + 1.402 * cr[i])))
        px[i * 4 + 1] = UInt8(max(0, min(255, Y - 0.344136 * cb[i] - 0.714136 * cr[i])))
        px[i * 4 + 2] = UInt8(max(0, min(255, Y + 1.772 * cb[i])))
    }
    let provider = CGDataProvider(data: Data(px) as CFData)!
    let img = CGImage(width: W, height: H, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: W * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, [kCGImageDestinationLossyCompressionQuality: jpegQ] as CFDictionary)
    CGImageDestinationFinalize(dest)
    print("wrote \(out)  regions=\(nLabels)")
}

// ImageIO switches to 4:2:0 chroma below ~0.6; 0.49 looks close to libjpeg ~85 here and keeps files < 700 KB
// (the leaded earth mosaic adds a lot of edges, so this sits a little lower than a flat scene would need).
let jpegQ = Double(ProcessInfo.processInfo.environment["Q"] ?? "0.49") ?? 0.49
let dir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let which = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "both"
if which != "iphone" { render(2388, 1668, phone: false, out: dir + "/ipad.jpg") }
if which != "ipad" { render(2556, 1179, phone: true, out: dir + "/iphone.jpg") }
