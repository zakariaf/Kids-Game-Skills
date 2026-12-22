// Little Pond - concept mockup renderer (stained-glass style).
// Everything is drawn by code: CoreGraphics paths into several masks,
// then a per-pixel "light through glass" pass (region jitter, a different glass make
// per pane - streaky, hammered, seedy, wispy - refraction, matting near the lead,
// beveled lead with a lit edge, bloom, soft shadows). Numerals go on a crisp late layer.
//
//   swiftc -O render.swift -o render && ./render <output-dir>
//
// Writes ipad.jpg (2388x1668) and iphone.jpg (2556x1179).

import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import AppKit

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
    let ink: CGContext, clean: CGContext   // crisp late-composited numerals; panes with no matting/texture
    var T = CGAffineTransform.identity
    var stack: [CGAffineTransform] = []
    var frontOn = false
    var cleanOn = false
    var sun = CGPoint.zero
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
        ink = make(true); clean = make(true)
        emit.setBlendMode(.plusLighter)
    }

    var sc: F { sqrt(abs(T.a * T.d - T.b * T.c)) }
    func push(_ t: CGAffineTransform) { stack.append(T); T = t.concatenating(T) }
    func pop() { T = stack.removeLast() }
    func pt(_ p: CGPoint) -> CGPoint { p.applying(T) }

    func pane(_ p0: CGPath, _ fill: Fill, lw: F = 1, opal: Bool = false) {
        let p = tf(p0, T)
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
        clean.addPath(p); clean.setFillColor(gray: cleanOn ? 1 : 0, alpha: 1); clean.fillPath()
        if lw > 0 { lead.addPath(p); lead.setStrokeColor(gray: 1, alpha: 1); lead.setLineWidth(LW * lw); lead.strokePath() }
        if frontOn { emit.saveGState(); emit.setBlendMode(.clear); emit.addPath(p); emit.fillPath(); emit.restoreGState() }
    }
    func leadLine(_ p: CGPath, _ lw: F = 0.7) {
        lead.addPath(tf(p, T)); lead.setStrokeColor(gray: 1, alpha: 1); lead.setLineWidth(LW * lw); lead.strokePath()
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
    func emitStroke(_ p: CGPath, _ c: RGB, _ a: F, _ w: F, blur: F = 0) {
        emit.saveGState()
        if blur > 0 { emit.setShadow(offset: .zero, blur: blur * sc * u, color: CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: a)) }
        emit.addPath(tf(p, T)); emit.setStrokeColor(CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: a)); emit.setLineWidth(w * sc); emit.strokePath()
        emit.restoreGState()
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
    /// Crisp numeral (composited after bloom, never blurred) centred at x, y.
    func number(_ s: String, _ x: F, _ y: F, _ size: F) {
        let base = NSFont.systemFont(ofSize: size * sc * u, weight: .black)
        let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: size * sc * u) ?? base
        let attr = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: NSColor.white])
        let ln = CTLineCreateWithAttributedString(attr)
        let b = CTLineGetBoundsWithOptions(ln, .useGlyphPathBounds)
        let c = pt(P(x, y))
        ink.saveGState()
        ink.scaleBy(x: 1 / u, y: -1 / u)          // back to device pixels, y up
        ink.setShouldSmoothFonts(false)
        ink.textPosition = CGPoint(x: c.x * u - b.midX, y: -c.y * u - b.midY)
        CTLineDraw(ln, ink)
        ink.restoreGState()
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

func snail(_ c: Canvas, _ x: F, _ y: F, _ s: F, flip: Bool = false, rim: Bool = false, shell: [RGB] = [RGB(0xD9822B), RGB(0xF4C35E), RGB(0xB5561F), RGB(0xF9DE95)]) {
    c.push(CGAffineTransform(translationX: x, y: y).scaledBy(x: flip ? -s : s, y: s))
    let bodyC = RGB(0xCDBB92)
    if rim {
        // a pale halo pane behind the whole snail so it never sinks into the brown bank
        let base = circle(-10, -50, 46).union(sm([(-78, 0), (-40, -8), (10, -10), (44, -18), (60, -38), (76, -34), (76, -12), (66, 2), (20, 5)]))
            .union(circle(66, -62, 6)).union(circle(86, -54, 6))
        let halo = base.copy(strokingWithWidth: 26, lineCap: .round, lineJoin: .round, miterLimit: 2).union(base)
        c.pane(halo, .lin(even([RGB(0xF2FBF8), RGB(0xCFE9EC)]), P(0, -100), P(0, 10)), lw: 0.9, opal: true)
    }
    for (sx, ex, ey) in [(F(58), F(66), F(-62)), (F(66), F(86), F(-54))] {
        c.pane(ribbon([P(sx, -30), P((sx + ex) / 2, (ey - 30) / 2 - 3), P(ex, ey)], w0: 6, w1: 5), .s(bodyC.k(0.9)), lw: 0.5)
        c.pane(circle(ex, ey, 6), .s(bodyC), lw: 0.5); c.paintFill(circle(ex + 1, ey, 2.6))
    }
    let foot = sm([(-78, 0), (-40, -8), (10, -10), (44, -18), (60, -38), (76, -34), (76, -12), (66, 2), (20, 5)])
    c.pane(foot, .lin(even([bodyC.k(1.08), bodyC.k(0.82)]), P(0, -30), P(0, 5)))
    c.paintLine(sm([(62, -18), (68, -15), (72, -18)], closed: false), 2.2, 0.8)
    c.paintFill(circle(70, -28, 2.4))
    let cx: F = -10, cy: F = -50
    for i in 0..<4 {
        let r = 46 - F(i) * 11.5
        c.pane(circle(cx + F(i) * 5, cy + F(i) * 3.5, r), .rad(even([shell[i].k(1.12), shell[i].k(0.85)]), P(cx + F(i) * 5 - 6, cy - 12), r * 1.4), lw: i == 0 ? 1.0 : 0.6)
    }
    c.paintSoft(circle(cx, cy, 46), P(cx - 20, cy + 30), 50, 0.35)
    c.pop()
}

func lilyPad(_ c: Canvas, _ x: F, _ y: F, _ rx: F, _ ry: F, base: RGB = leafG, flower: Bool = false) {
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

func plantRibbon(_ c: Canvas, _ bx: F, _ by: F, _ h: F, _ sway: F, _ w: F, _ col: RGB, phase: F = 0) {
    var pts: [CGPoint] = []
    for i in 0...8 {
        let t = F(i) / 8
        pts.append(P(bx + sway * sin(t * 2.6 + phase) * t, by - h * t))
    }
    c.pane(ribbon(pts, w0: w, w1: w * 0.55), .lin(even([col.k(1.2), col.k(0.8)]), P(bx, by - h), P(bx, by)), lw: 0.8)
    c.paintLine(smooth(pts.dropLast(2).map { $0 }, closed: false), 1.2, 0.3)
}

func leafyStem(_ c: Canvas, _ bx: F, _ by: F, _ h: F, _ sway: F, _ col: RGB, leafCol: RGB) {
    var pts: [CGPoint] = []
    for i in 0...10 { let t = F(i) / 10; pts.append(P(bx + sway * sin(t * 3) * t, by - h * t)) }
    c.pane(ribbon(pts, w0: 8, w1: 5), .s(col), lw: 0.6)
    for i in 2...9 {
        let p = pts[i], side: F = i % 2 == 0 ? 1 : -1
        let a = side * (0.9 - F(i) * 0.04) - .pi / 2
        let len: F = 34 - F(i) * 1.4
        let cx = p.x + cos(a) * len * 0.55, cy = p.y + sin(a) * len * 0.55
        let leaf = ellipse(cx, cy, len * 0.55, 10.5, a)
        c.pane(leaf, .lin(even([leafCol.k(1.2), leafCol.k(0.85)]), P(cx, cy - 12), P(cx, cy + 12)), lw: 0.6)
        c.paintLine(line([(p.x + cos(a) * 6, p.y + sin(a) * 6), (p.x + cos(a) * len * 0.95, p.y + sin(a) * len * 0.95)]), 1.3, 0.45)
    }
}

func cattail(_ c: Canvas, _ bx: F, _ by: F, _ h: F, _ lean: F) {
    let top = P(bx + lean, by - h)
    c.pane(ribbon([P(bx, by), P(bx + lean * 0.4, by - h * 0.5), top], w0: 7, w1: 5), .s(RGB(0x5F8F3A)), lw: 0.6)
    c.leadLine(line([(top.x, top.y), (top.x + lean * 0.08, top.y - 46)]), 0.55)
    let head = ellipse(top.x + lean * 0.04, top.y + 6, 11, 34, atan2(lean, h))
    c.pane(head, .lin(even([RGB(0xA0623A), RGB(0x6A3A20)]), P(top.x - 12, 0), P(top.x + 12, 0)), lw: 0.9)
    c.paintSoft(head, P(top.x + 8, top.y + 30), 30, 0.4)
}

func grassTuft(_ c: Canvas, _ bx: F, _ by: F, _ h: F, _ col: RGB, n: Int = 5, seed: Int = 0) {
    for i in 0..<n {
        let t = F(i) / F(max(1, n - 1)) - 0.5
        let hh = h * (0.7 + 0.3 * F((i * 7 + seed * 3) % 5) / 4)
        let pts = [P(bx + t * 30, by), P(bx + t * 40 + t * 18, by - hh * 0.5), P(bx + t * 90, by - hh)]
        c.pane(ribbon(pts, w0: 13, w1: 2), .lin(even([col.k(1.25), col.k(0.85)]), P(bx, by - hh), P(bx, by)), lw: 0.6)
    }
}

func iris(_ c: Canvas, _ x: F, _ y: F, _ s: F) {
    let petal = RGB(0x7A4FD0), light = RGB(0xB9A2F2)
    c.pane(ribbon([P(x, y + 60 * s), P(x + 2, y + 20 * s), P(x, y)], w0: 5, w1: 4), .s(RGB(0x4E8A3C)), lw: 0.5)
    for i in [-1, 1] as [F] {
        c.pane(ellipse(x + i * 14 * s, y + 8 * s, 9 * s, 20 * s, i * 0.6), .lin(even([light, petal]), P(x, y - 10), P(x, y + 30 * s)), lw: 0.6)
    }
    c.pane(ellipse(x, y - 14 * s, 9 * s, 21 * s), .lin(even([light.k(1.1), petal]), P(x, y - 36 * s), P(x, y)), lw: 0.6)
    c.pane(ellipse(x, y + 12 * s, 8 * s, 15 * s), .s(petal.k(0.8)), lw: 0.6)
    c.paintFill(ellipse(x, y + 6 * s, 2.5 * s, 7 * s), 0.6)
}

func tree(_ c: Canvas, _ x: F, _ y: F, _ r: F, _ col: RGB, poplar: Bool = false) {
    // tapered trunk with a fork, so it is not a plain stick
    let trunk = sm([(x - r * 0.16, y + r * 0.12), (x - r * 0.07, y - r * 0.55), (x - r * 0.2, y - r * 0.95), (x + r * 0.2, y - r * 0.95), (x + r * 0.07, y - r * 0.55), (x + r * 0.16, y + r * 0.12)])
    c.pane(trunk, .lin(even([RGB(0x9A8066), RGB(0x6F5A46)]), P(x - r * 0.2, 0), P(x + r * 0.2, 0)), lw: 0.4)
    // crown: a clump of 3-4 leaded panes in neighbouring greens, the sun side (left, toward the rosette) lighter
    let lobes: [(F, F, F)] = poplar
        ? [(0, -2.05, 0.46), (-0.1, -1.45, 0.56), (0.12, -0.95, 0.52)]
        : [(-0.5, -1.05, 0.62), (0.5, -1.1, 0.6), (0.02, -1.6, 0.72), (0.0, -0.95, 0.5)]
    var crown: CGPath = circle(x + lobes[0].0 * r, y + lobes[0].1 * r, lobes[0].2 * r)
    for l in lobes.dropFirst() { crown = crown.union(poplar ? ellipse(x + l.0 * r, y + l.1 * r, l.2 * r * 0.95, l.2 * r * 1.25) : circle(x + l.0 * r, y + l.1 * r, l.2 * r)) }
    let cx = x + (poplar ? 0 : r * 0.08), cy = y - r * (poplar ? 1.5 : 1.2)
    // split from a hub with three leaning leads, like the veins of one leaf
    let angles: [F] = poplar ? [-1.75, 0.15, 2.6] : [-2.1, -0.35, 1.75]
    let tones: [F] = poplar ? [1.18, 0.86, 1.0] : [1.2, 0.86, 1.02]
    for (k, a0) in angles.enumerated() {
        let a1 = k + 1 < angles.count ? angles[k + 1] : angles[0] + 2 * .pi
        let wedge = CGMutablePath(); wedge.move(to: P(cx, cy))
        for j in 0...6 { let a = a0 + (a1 - a0) * F(j) / 6; wedge.addLine(to: P(cx + cos(a) * r * 4, cy + sin(a) * r * 4)) }
        wedge.closeSubpath()
        let t = col.k(tones[k])
        c.pane(crown.intersection(wedge), .rad(even([t.k(1.12), t, t.k(0.86)]), P(cx - r * 0.2, cy - r * 0.3), r * 1.4), lw: 0.45)
    }
}

func panel(_ c: Canvas, _ x: F, _ y: F, _ w: F, _ h: F, _ r: F, seams: [F] = []) {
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
    // body: pale opalescent glass, one pane per item group
    let tints = [RGB(0xA9DCCB), RGB(0xC9BCEB), RGB(0xA8CDEE), RGB(0xEED39A)]   // opalescent, faintly tinted (not milk-white)
    let xs = [x] + seams + [x + w]
    for k in 0..<(xs.count - 1) {
        let band = rect(xs[k], y - 10, xs[k + 1] - xs[k], h + 20)
        let t = tints[k % tints.count]
        c.pane(inner.intersection(band), .rad(even([t.k(1.12), t, t.k(0.84)]), P((xs[k] + xs[k + 1]) / 2 - 10, y + h * 0.35), max(h, xs[k + 1] - xs[k]) * 0.85), lw: 1.0, opal: true)
    }
}

func jewelButton(_ c: Canvas, _ cx: F, _ cy: F, _ r: F, _ ring: RGB, _ inner: RGB, badge: String, selected: Bool, icon: () -> Void) {
    if selected {
        c.glow(cx, cy, r * 1.5, RGB(0xFFE79A), 0.22)
        c.emitStroke(circle(cx, cy, r + 9), RGB(0xFFF2B0), 0.6, 5, blur: 14)
    }
    c.pane(circle(cx, cy, r), .rad(even([ring.k(1.35), ring, ring.k(0.6)]), P(cx + r * 0.3, cy - r * 0.4), r * 1.3), lw: 1.5)
    for k in 0..<8 {   // faceted ring
        let a = F(k) / 8 * 2 * .pi + 0.2
        c.leadLine(line([(cx + cos(a) * r * 0.8, cy + sin(a) * r * 0.8), (cx + cos(a) * r, cy + sin(a) * r)]), 0.5)
    }
    c.pane(circle(cx, cy, r * 0.78), .rad(even([inner.k(1.12), inner, inner.k(0.88)]), P(cx + r * 0.2, cy - r * 0.3), r), lw: 1.0, opal: true)
    icon()
    c.emitFill(ellipse(cx + r * 0.42, cy - r * 0.62, r * 0.2, r * 0.08, 0.6), RGB(0xFFFFFF), 0.55)
    let bx = cx + r * 0.74, by = cy - r * 0.7
    c.cleanOn = true
    c.pane(circle(bx, by, r * 0.36), .s(RGB(0xFFF9EA)), lw: 1.0)
    c.cleanOn = false
    c.number(badge, bx, by + 0.5, r * 0.44)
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
    let sun = P(Wu * 0.525, 104); c.sun = sun
    let surf: F = 432

    // tray: iPhone tiles ~76 pt across, lifted clear of the home indicator (~22 pt); iPad tiles ~110 pt.
    // The tray floats over the pond bed (a HUD), so the pond stays deep and there is no soil strip under it.
    let br: F = phone ? 97 : 66, gap: F = 32, pad: F = 30, vpad: F = phone ? 18 : 22
    let tw = 4 * 2 * br + 3 * gap + 2 * pad, th: F = 2 * br + 2 * vpad
    let tx = Wu / 2 - tw / 2, ty = 1000 - (phone ? 56 : 26) - th
    let fl = ty + (phone ? 48 : 58)
    func bcx(_ i: Int) -> F { tx + pad + br + F(i) * (2 * br + gap) }
    let ik = br / 70
    // iPad banks are pulled outward (thinner earth at the sides); iPhone keeps its proportions
    let bk: F = phone ? 1 : 0.72
    func bx(_ f: F) -> F { f < 0.5 ? Wu * f * bk : Wu * (1 - (1 - f) * bk) }

    // Sky: sunburst cathedral glass (far layer: thinner leads)
    c.pane(rect(-10, -10, Wu + 20, 470), .rad([(0, RGB(0xFFF7D6)), (0.07, RGB(0xFFE08A)), (0.17, RGB(0xFFC764)), (0.28, RGB(0xF6D99A)),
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
    c.pane(circle(sun.x, sun.y, 70), .rad(even([RGB(0xFFFFF4), RGB(0xFFF1B8), RGB(0xFFD978)]), sun, 72), lw: 1.2)
    c.leadLine(circle(sun.x, sun.y, 44), 0.5)
    for k in 0..<8 { let a = F(k) / 8 * 2 * .pi + 0.2; c.leadLine(line([(sun.x + cos(a) * 44, sun.y + sin(a) * 44), (sun.x + cos(a) * 70, sun.y + sin(a) * 70)]), 0.5) }
    c.glow(sun.x, sun.y, 230, RGB(0xFFE7A8), 0.26)
    c.glow(sun.x, sun.y, 90, RGB(0xFFFBE8), 0.45)

    // Clouds (opalescent glass), kept clear of the HUD
    func cloud(_ x: F, _ y: F, _ s: F) {
        var p: CGPath = rrect(x - 120 * s, y - 10 * s, 240 * s, 46 * s, 23 * s)
        for (dx, dy, r) in [(F(-70), F(0), F(40)), (F(-15), F(-30), F(56)), (F(50), F(-12), F(44)), (F(95), F(12), F(26))] {
            p = p.union(circle(x + dx * s, y + dy * s, r * s))
        }
        c.pane(p, .lin(even([RGB(0xFFFFFF), RGB(0xF1ECFF)]), P(x, y - 80 * s), P(x, y + 30 * s)), lw: 0.8, opal: true)
        let low = p.intersection(sm([(x - 200 * s, y + 8 * s), (x - 40 * s, y + 18 * s), (x + 60 * s, y + 4 * s), (x + 200 * s, y + 14 * s), (x + 200 * s, y + 90 * s), (x - 200 * s, y + 90 * s)]))
        c.pane(low, .s(RGB(0xD9D3F3)), lw: 0.6, opal: true)
        c.leadLine(sm([(x - 30 * s, y - 50 * s), (x - 5 * s, y - 20 * s), (x + 30 * s, y - 8 * s)], closed: false), 0.4)
    }
    // raised clear of the hill band on iPad (no flat bottom cut by the horizon, no tree over it)
    if phone { cloud(Wu * 0.80, 250, 0.62) } else { cloud(Wu * 0.80, 208, 0.54) }
    if phone { cloud(Wu * 0.33, 150, 0.7) }

    // Far hills: thin leads, cool pale glass (aerial perspective)
    func hill(_ base: F, _ amp: F, _ ph: F) -> CGMutablePath {
        var pts: [CGPoint] = [P(-20, 470)]
        for i in 0...24 { let x = -20 + (Wu + 40) * F(i) / 24; pts.append(P(x, base - amp * (0.5 + 0.5 * sin(x / 170 + ph)) - amp * 0.4 * sin(x / 61 + ph * 2))) }
        pts.append(P(Wu + 20, 470))
        let p = CGMutablePath(); p.move(to: pts[0])
        let curve = Array(pts.dropFirst().dropLast())
        p.addLine(to: curve[0])
        for e in smoothSegments(curve) { p.addCurve(to: e.2, control1: e.0, control2: e.1) }
        p.addLine(to: pts.last!); p.closeSubpath(); return p
    }
    let back = hill(318, 46, 0.6)
    c.pane(back, .lin(even([RGB(0xBFE2DA), RGB(0x9CCBC0)]), P(0, 260), P(0, 400)), lw: 0.4)
    let treeA = RGB(0x76B79E), treeB = RGB(0x88C3A6)
    tree(c, Wu * 0.25, 320, 24, treeA, poplar: true)
    tree(c, Wu * 0.295, 326, 19, treeB)
    tree(c, Wu * 0.79, 314, 24, treeA, poplar: true)
    tree(c, Wu * 0.845, 322, 19, treeB)
    if phone { tree(c, Wu * 0.155, 324, 22, treeB); tree(c, Wu * 0.72, 318, 22, treeA, poplar: true) }
    // middle distance: patchwork fields, medium leads
    let frontHill = hill(372, 30, 2.1)
    let fields: [RGB] = [RGB(0x8CC25E), RGB(0xBCD068), RGB(0x6DAF68), RGB(0xD5C772), RGB(0x9FCB6E)]
    let nF = Int(Wu / 150) + 1
    for i in 0..<nF {
        func skew(_ j: Int) -> F { j % 2 == 0 ? 55 : -35 }
        let x0 = F(i) * 150 - 40, x1 = x0 + 150
        let strip = line([(x0, 300), (x1, 300), (x1 + skew(i + 1), 480), (x0 + skew(i), 480)])
        strip.closeSubpath()
        let f = frontHill.intersection(strip)
        c.pane(f, .lin(even([fields[i % fields.count].k(1.08), fields[i % fields.count].k(0.88)]), P(0, 330), P(0, 440)), lw: 0.6)
        c.paintLine(line([(x0 + 20, 400), (x0 + 120, 392)]), 1.0, 0.15)
    }

    // Pond basin. Water is a touch murky in the deep: the clarity meter reads 4 of 5 and the
    // deep water takes the same teal-green as that 4th segment.
    let floorPts: [(F, F)] = [(-30, 392), (bx(0.06), 398), (bx(0.105), 452), (bx(0.125), 590), (bx(0.15), fl - 62), (bx(0.22), fl - 14),
                              (Wu * 0.5, fl), (bx(0.80), fl - 16), (bx(0.885), fl - 58), (bx(0.915), 580), (bx(0.935), 455), (bx(0.965), 398), (Wu + 30, 392)]
    func floorAt(_ x: F) -> F {
        for k in 0..<(floorPts.count - 1) where x >= floorPts[k].0 && x <= floorPts[k + 1].0 {
            let t = (x - floorPts[k].0) / (floorPts[k + 1].0 - floorPts[k].0)
            return floorPts[k].1 + (floorPts[k + 1].1 - floorPts[k].1) * t
        }
        return fl
    }
    let water = rect(-10, surf - 6, Wu + 20, 1000 - surf + 20)
    c.pane(water, .lin([(0, RGB(0x96E6D2)), (0.2, RGB(0x6ACDBE)), (0.6, RGB(0x3A92A2)), (1, RGB(0x4F7A5E))], P(0, surf), P(0, fl + 10)), lw: 1.0)
    let depth = fl - surf + 30
    for (i, x0) in [Wu * 0.36, Wu * 0.47, Wu * 0.585, Wu * 0.70].enumerated() {
        let w0: F = 46 + F(i % 2) * 22, slope: F = (x0 - sun.x) / (surf - sun.y) * 0.55 - 0.08
        let p = line([(x0, surf), (x0 + w0, surf), (x0 + w0 + 90 + slope * depth, surf + depth), (x0 + slope * depth - 24, surf + depth)]); p.closeSubpath()
        c.pane(p, .lin([(0, RGB(0xC2F2E4)), (0.5, RGB(0x6CC9D3)), (1, RGB(0x3A92C2))], P(0, surf), P(0, surf + depth)), lw: 0.7)
    }
    var rowY: [F] = []
    var yy = surf + 84; while yy < 1000 { rowY.append(yy); yy += 92 }
    func rowAt(_ k: Int, _ x: F) -> F { k < 0 ? surf + 10 : (k >= rowY.count ? 1010 : rowY[k] + 18 * sin(x / 130 + F(k) * 1.3) + 7 * sin(x / 47 + F(k))) }
    for k in 0..<rowY.count {
        var pts: [CGPoint] = []
        for i in 0...60 { let x = -20 + (Wu + 40) * F(i) / 60; pts.append(P(x, rowAt(k, x))) }
        c.leadLine(smooth(pts, closed: false), 0.6)
    }
    var rng = UInt64(12345)
    func rnd() -> F { rng = rng &* 6364136223846793005 &+ 1442695040888963407; return F((rng >> 33) % 100000) / 100000 }
    for k in -1..<rowY.count {
        var x = rnd() * 120 + F((k + 2) % 2) * 90
        while x < Wu {
            let s: F = rnd() < 0.5 ? 1 : -1
            let ya = rowAt(k, x), yb = rowAt(k + 1, x + 6 * s)
            c.leadLine(sm([(x, ya - 2), (x + 14 * s, ya + (yb - ya) * 0.35), (x - 8 * s, ya + (yb - ya) * 0.7), (x + 6 * s, yb + 2)], closed: false), 0.55)
            x += 190 + rnd() * 170
        }
    }
    var sp: [CGPoint] = [P(-20, surf - 8)]
    for i in 0...30 { let x = -20 + (Wu + 40) * F(i) / 30; sp.append(P(x, surf + 9 + 4 * sin(x / 40))) }
    sp.append(P(Wu + 20, surf - 8))
    c.pane(smooth(sp, closed: true), .lin(even([RGB(0xE6FFF6), RGB(0xA8EDE0)]), P(0, surf - 8), P(0, surf + 12)), lw: 0.9)

    // lily-pad stems: soft curves that bend away from the fish
    let padX: [F] = [Wu * 0.20, Wu * 0.365, Wu * 0.53, Wu * 0.73]
    let bend: [F] = [60, -80, -50, -70]
    for (i, x) in padX.enumerated() {
        var pts: [CGPoint] = []
        let y0 = surf + 8, y1 = floorAt(x + bend[i]) + 4
        for j in 0...12 { let t = F(j) / 12; pts.append(P(x + bend[i] * t * t + 9 * sin(t * 5.5 + F(i) * 2) * t, y0 + t * (y1 - y0))) }
        c.pane(ribbon(pts, w0: 10, w1: 8), .lin(even([RGB(0x5BAE5E), RGB(0x2F7A45)]), P(x - 8, 0), P(x + 8, 0)), lw: 0.55)
    }

    // underwater plants
    let plantSets: [(F, F)] = phone ? [(0.16, 1), (0.25, -1), (0.86, 1), (0.77, -1)] : [(0.155, 1), (0.855, -1)]
    let ph = (fl - surf) / (880 - surf)
    for (fx, dir) in plantSets {
        let bx = Wu * fx, by = floorAt(bx) + 14
        plantRibbon(c, bx - 30, by, 330 * ph, 46 * dir, 24, RGB(0x2E8A57), phase: 0.3)
        plantRibbon(c, bx + 6, by, 400 * ph, -40 * dir, 26, RGB(0x4DB060), phase: 1.2)
        plantRibbon(c, bx + 40, by, 280 * ph, 34 * dir, 22, RGB(0x3B9C6B), phase: 2.0)
        leafyStem(c, bx + 80 * dir, by + 4, 300 * ph, 24 * dir, RGB(0x4E9A47), leafCol: RGB(0x7CC35A))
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

    // fish (placed clear of the stems)
    let ofx = Wu * 0.445, ofy: F = 600
    fish(c, ofx, ofy, 180, flip: false, body: RGB(0xF08A2C), head: RGB(0xF7A443), fin: RGB(0xFFC96B), belly: RGB(0xFFE3A6), rot: -0.06)
    for b in [(F(8), F(-40), F(7)), (F(22), F(-80), F(10)), (F(12), F(-128), F(6))] {
        c.pane(circle(ofx + 95 + b.0, ofy - 10 + b.1, b.2), .rad(even([RGB(0xFFFFFF), RGB(0xBDEFF2)]), P(ofx + 92 + b.0, ofy - 13 + b.1), b.2 * 1.2), lw: 0.5, opal: true)
    }
    fish(c, Wu * 0.635, 528, 128, flip: true, body: RGB(0x3D86DA), head: RGB(0x5BA4EE), fin: RGB(0x9FD3FF), belly: RGB(0xDDF1FF), rot: 0.05)
    fish(c, phone ? Wu * 0.60 : Wu * 0.575, phone ? ty - 50 : ty - 58, 112, flip: false, body: RGB(0xB9C93A), head: RGB(0xCFD85A), fin: RGB(0xF3884A), belly: RGB(0xF6F1B5), stripes: true, rot: 0.08)
    if phone {
        fish(c, Wu * 0.14 + 40, 560, 104, flip: false, body: RGB(0xE0507A), head: RGB(0xF07898), fin: RGB(0xFFB3C8), belly: RGB(0xFFE1EA), rot: 0.04)
    }

    // earth: banks and floor, a mosaic of amber / ochre / umber panes lit from behind
    let g = CGMutablePath()
    g.addPath(sm(floorPts, closed: false))
    g.addLine(to: P(Wu + 30, 1020)); g.addLine(to: P(-30, 1020)); g.closeSubpath()
    c.pane(g, .s(RGB(0x8A5532)), lw: 1.2)
    let earth: [RGB] = [RGB(0xC98A3A), RGB(0xA8642E), RGB(0xDDA64C), RGB(0x8E5530), RGB(0xB9743A), RGB(0xE3BC62), RGB(0x9C4E2C), RGB(0xC7903F)]
    let coolEarth: [RGB] = [RGB(0x667183), RGB(0x55776A), RGB(0x6E6478), RGB(0x7F6E58), RGB(0x5E7684), RGB(0x6F7A55)]
    let cw: F = 66, chh: F = 54
    let ncx = Int((Wu + 80) / cw) + 1, ncy = Int((1040 - 380) / chh) + 1
    var vt: [[CGPoint]] = []
    for j in 0...ncy {
        var row: [CGPoint] = []
        for i in 0...ncx {
            let jx = (i == 0 || i == ncx) ? 0 : (rnd() - 0.5) * cw * 0.55
            row.append(P(-40 + F(i) * cw + jx + F(j % 2) * cw * 0.35, 380 + F(j) * chh + (rnd() - 0.5) * chh * 0.5))
        }
        vt.append(row)
    }
    for j in 0..<ncy { for i in 0..<ncx {
        let q = CGMutablePath(); q.addLines(between: [vt[j][i], vt[j][i + 1], vt[j + 1][i + 1], vt[j + 1][i]]); q.closeSubpath()
        let piece = g.intersection(q)
        if piece.isEmpty || piece.boundingBoxOfPath.width < 2 { continue }
        let cxp = (vt[j][i].x + vt[j + 1][i + 1].x) / 2, cyp = (vt[j][i].y + vt[j + 1][i + 1].y) / 2
        // warm amber only near the water line; deeper soil turns to cool slate, moss and plum panes
        let deep = min(1, max(0, (cyp - floorAt(cxp) - 30) / 200)) * 0.6 + min(1, max(0, (cyp - 560) / 400)) * 0.4
        let warm = earth[Int(rnd() * F(earth.count)) % earth.count]
        let cool = coolEarth[Int(rnd() * F(coolEarth.count)) % coolEarth.count]
        let col = rnd() < deep * 0.9 ? cool : warm
        let v = (0.86 + rnd() * 0.3) * (1 - 0.26 * deep)
        c.pane(piece, .rad([(0, col.k(v * 1.35)), (0.45, col.k(v)), (1, col.k(v * 0.74))], P(cxp - 6, cyp - 8), cw * 0.75), lw: 0.75)
    } }
    // pebbles set into the lead junctions
    let stones: [RGB] = [RGB(0x8C8FB8), RGB(0xC46A4A), RGB(0xD9B25C), RGB(0x6E9C8E), RGB(0x9A6AA6), RGB(0xB8B4A6)]
    var si = 0
    for j in 1..<ncy { for i in 1..<ncx {
        let v = vt[j][i]
        let r = 9 + rnd() * 8
        guard rnd() < 0.16, g.contains(P(v.x, v.y - r - 14)), g.contains(P(v.x - r - 12, v.y)), g.contains(P(v.x + r + 12, v.y)) else { continue }
        let st = stones[si % stones.count]; si += 1
        c.pane(ellipse(v.x, v.y, r * 1.25, r * 0.95, (rnd() - 0.5) * 0.8), .rad(even([st.k(1.3), st.k(0.95), st.k(0.65)]), P(v.x - 3, v.y - 5), r * 1.5), lw: 0.95)
    } }
    // roots hanging from the banks, and a few big two-pane stones, so the soil is not one repeated tile
    func root(_ pts: [CGPoint], _ w: F) {
        c.pane(ribbon(pts, w0: w, w1: w * 0.25), .lin(even([RGB(0x9C6A42), RGB(0x5E3A24)]), pts[0], pts.last!), lw: 0.6)
    }
    for side: F in [0, 1] {
        func X(_ f: F) -> F { side == 0 ? Wu * f * bk : Wu - Wu * f * bk }
        let sg: F = side == 0 ? 1 : -1
        root([P(X(0.02), 406), P(X(0.035), 470), P(X(0.025), 540), P(X(0.045), 610), P(X(0.04), 680)], 15)
        root([P(X(0.075), 412), P(X(0.065), 470), P(X(0.08), 520), P(X(0.07), 575)], 11)
        root([P(X(0.035), 520), P(X(0.035) + sg * 18, 545), P(X(0.035) + sg * 30, 590)], 8)
        for (f, yy, r, a) in [(F(0.045), F(800), F(44), F(0.2)), (F(0.11), F(940), F(36), F(-0.3))] {
            let sx = X(f), sy = min(yy, 1000 - r * 0.6)
            guard g.contains(P(sx, sy - r * 0.8)) else { continue }
            let st = ellipse(sx, sy, r * 1.3, r * 0.9, a)
            let half = line([(sx - r * 3, sy - r * 3), (sx + r * 0.25, sy - r * 3), (sx - r * 0.2, sy + r * 3), (sx - r * 3, sy + r * 3)]); half.closeSubpath()
            c.pane(st.intersection(half), .rad(even([RGB(0xB7BEDA), RGB(0x7C84AA)]), P(sx - r * 0.5, sy - r * 0.4), r * 1.6), lw: 1.0)
            c.pane(st.subtracting(half), .rad(even([RGB(0x9BA4C6), RGB(0x5E6688)]), P(sx, sy - r * 0.3), r * 1.6), lw: 1.0)
        }
    }
    // sand bed in strips, gravel resting on it
    let sandBand = g.intersection(sm(floorPts.map { ($0.0, $0.1 + 24) } + [(Wu + 30, 300), (-30, 300)]))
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
        let r = 12 + rnd() * 13
        c.pane(ellipse(px0, fy + 4, r * 1.3, r * 0.78, (rnd() - 0.5) * 0.5), .rad(even([stones[si % 6].k(1.25), stones[si % 6].k(0.8)]), P(px0 + 6, fy - 4), r * 1.6), lw: 0.8)
        px0 += r * 2.2 + rnd() * 30; si += 1
    }
    // cause and effect 2: a snail grazing the algae off a rock leaves it sparkling clean
    let rkx = Wu * 0.865, rb = floorAt(rkx) - 6
    let rock = sm([(Wu * 0.825, rb + 4), (Wu * 0.84, rb - 40), (Wu * 0.88, rb - 50), (Wu * 0.905, rb - 14), (Wu * 0.9, rb + 12), (Wu * 0.84, rb + 16)])
    c.pane(rock, .rad(even([RGB(0xB3AED0), RGB(0x6C6890)]), P(Wu * 0.87, rb - 54), 90), lw: 1.0)
    let algae = rock.intersection(sm([(Wu * 0.80, rb - 60), (Wu * 0.858, rb - 64), (Wu * 0.852, rb - 20), (Wu * 0.866, rb + 30), (Wu * 0.80, rb + 30)]))
    c.pane(algae, .lin(even([RGB(0x9DA53A), RGB(0x5E6E2A)]), P(0, rb - 50), P(0, rb + 20)), lw: 0.7)
    for k in 0..<3 {
        let ax = Wu * 0.836 + F(k) * 9, ay = rb - 30 + F(k) * 6
        c.pane(ribbon([P(ax, ay), P(ax - 8, ay - 16), P(ax - 4, ay - 30)], w0: 7, w1: 4), .s(RGB(0x86962E)), lw: 0.45)
    }
    snail(c, Wu * 0.878, rb - 40, 0.56, flip: true, rim: true)
    c.sparkle(Wu * 0.9, rb - 28, 11, 0.9); c.sparkle(Wu * 0.888, rb - 2, 8, 0.8)
    let lsx = Wu * 0.175
    snail(c, lsx, floorAt(lsx) - 4, 0.56, rim: true, shell: [RGB(0xC55A8C), RGB(0xF2B6CF), RGB(0x8E3D6A), RGB(0xFBE0EA)])
    if phone { snail(c, Wu * 0.245, floorAt(Wu * 0.245) - 2, 0.5, rim: true, shell: [RGB(0x4E9AC9), RGB(0xBDE3F5), RGB(0x2F6E9A), RGB(0xE5F5FC)]) }

    // banks: grass top, irises left, cattails right (kept below the HUD)
    let leftTop = sm([(-30, 402), (-30, 372), (bx(0.03), 366), (bx(0.075), 380), (bx(0.105), 408), (bx(0.08), 414), (bx(0.02), 410)])
    c.pane(leftTop, .lin(even([RGB(0x8DD05A), RGB(0x4E9A3E)]), P(0, 366), P(0, 412)), lw: 1.0)
    let rightTop = sm([(Wu + 30, 402), (Wu + 30, 370), (bx(0.97), 364), (bx(0.93), 380), (bx(0.905), 408), (bx(0.93), 414), (bx(0.98), 410)])
    c.pane(rightTop, .lin(even([RGB(0x8DD05A), RGB(0x4E9A3E)]), P(0, 366), P(0, 412)), lw: 1.0)
    grassTuft(c, bx(0.02), 380, 90, RGB(0x5DAE4A), n: 6, seed: 1)
    iris(c, bx(0.045), 300, 1.15)
    iris(c, bx(0.085), 318, 0.95)
    grassTuft(c, bx(0.07), 396, 70, RGB(0x4E9A3E), n: 5, seed: 2)
    cattail(c, bx(0.925), 404, 150, -22)
    cattail(c, bx(0.952), 392, 166, 6)
    cattail(c, bx(0.982), 392, 136, 22)
    grassTuft(c, bx(0.95), 400, 96, RGB(0x5DAE4A), n: 6, seed: 3)

    // dragonfly: bigger, jewel-bright, against open sun-ray glass
    dragonfly(c, Wu * (phone ? 0.43 : 0.44), 236, 1.2, -1.2)

    // lily pads + resident frogs (foreground: heavier leads)
    lilyPad(c, padX[0], surf, 92, 25)
    frog(c, padX[0] + 4, surf - 4, 0.8, body: RGB(0x56B947), belly: RGB(0xE4EE9A), toes: RGB(0x9BD86A))
    lilyPad(c, padX[1], surf + 2, 62, 18, base: RGB(0x4BA857), flower: true)
    if phone { lilyPad(c, Wu * 0.86, surf + 2, 58, 17, base: RGB(0x4BA857), flower: true) }
    lilyPad(c, padX[3], surf, 88, 24, base: RGB(0x46A25A))
    frog(c, padX[3] - 2, surf - 4, 0.76, body: RGB(0x2FB5A0), belly: RGB(0xD7F4D2), toes: RGB(0xF59A3E))
    lilyPad(c, padX[2], surf, 98, 26, base: RGB(0x5DBB55))
    c.emitStroke(ellipse(padX[2], surf - 2, 118, 34), RGB(0xFFF0A0), 0.6, 4, blur: 14)
    c.glow(padX[2], surf - 6, 150, RGB(0xFFE8A0), 0.16)
    c.paintSoft(ellipse(padX[2], surf, 98, 26), P(padX[2] + 10, surf - 2), 70, 0.38)

    // ---- foreground: UI (the HUD floats a little in front of the window and casts a soft shadow) ----
    c.frontOn = true

    // tray
    panel(c, tx, ty, tw, th, 44, seams: (0..<3).map { bcx($0) + br + gap / 2 })
    let bcy = ty + th / 2
    jewelButton(c, bcx(0), bcy, br, RGB(0x2E9E58), RGB(0xD3EEC4), badge: "5", selected: false) {
        c.push(CGAffineTransform(translationX: bcx(0), y: bcy).scaledBy(x: 0.9 * ik, y: 0.9 * ik))
        c.pane(ribbon([P(0, 40), P(4, 0), P(-2, -40)], w0: 8, w1: 5), .s(RGB(0x3E8E3E)), lw: 0.6)
        for (dx, dy, a) in [(F(-18), F(12), F(-2.4)), (F(20), F(-4), F(-0.7)), (F(-16), F(-22), F(-2.3)), (F(14), F(-34), F(-0.9))] {
            c.pane(ellipse(dx, dy, 20, 10, a), .lin(even([RGB(0x9FE07A), RGB(0x4FAE4A)]), P(0, -40), P(0, 30)), lw: 0.6)
        }
        c.pop()
    }
    jewelButton(c, bcx(1), bcy, br, RGB(0xD98A1E), RGB(0xF8E2B6), badge: "2", selected: false) {
        snail(c, bcx(1) + 6 * ik, bcy + 30 * ik, 0.54 * ik)
    }
    jewelButton(c, bcx(2), bcy, br, RGB(0x2E66D0), RGB(0xC6DDF7), badge: "3", selected: false) {
        fish(c, bcx(2), bcy + 2 * ik, 88 * ik, flip: false, body: RGB(0xF08A2C), head: RGB(0xF7A443), fin: RGB(0xFFC96B), belly: RGB(0xFFE3A6))
    }
    jewelButton(c, bcx(3), bcy, br, RGB(0xD8435C), RGB(0xF9D3D8), badge: "1", selected: true) {
        frogFace(c, bcx(3), bcy + 4 * ik, 0.86 * ik, RGB(0x56B947))
    }

    // quest card: goal (a home for frogs) | progress slots
    let qx = inset, qy: F = 24
    let gr: F = 58, sr: F = 42, qp: F = 22
    let qh = 2 * gr + 2 * qp, hy = qy + qh / 2
    let goalX = qx + qp + gr, divX = goalX + gr + 24
    let s0 = divX + 26 + sr, sStep = 2 * sr + 12
    let qw = s0 + 2 * sStep + sr + qp - qx
    panel(c, qx, qy, qw, qh, 36, seams: [divX])
    c.pane(circle(goalX, hy, gr), .rad(even([RGB(0x9BE6DA), RGB(0x3EA7C4), RGB(0x2A7FB0)]), P(goalX + 16, hy - 26), gr * 1.3), lw: 1.4)
    lilyPad(c, goalX, hy + 30, 44, 12)
    let house = line([(goalX - 30, hy + 26), (goalX - 30, hy - 8), (goalX + 30, hy - 8), (goalX + 30, hy + 26)]); house.closeSubpath()
    c.pane(house, .lin(even([RGB(0xFFF2C4), RGB(0xF2C86A)]), P(0, hy - 8), P(0, hy + 26)), lw: 1.0)
    let roof = line([(goalX - 42, hy - 6), (goalX, hy - 44), (goalX + 42, hy - 6)]); roof.closeSubpath()
    c.pane(roof, .lin(even([RGB(0xF27A5A), RGB(0xC2402E)]), P(0, hy - 44), P(0, hy - 6)), lw: 1.0)
    frogFace(c, goalX, hy + 12, 0.46, RGB(0x56B947))
    // arrow on the seam: goal -> progress
    let arrow = line([(divX - 9, hy - 18), (divX + 13, hy), (divX - 9, hy + 18)]); arrow.closeSubpath()
    c.pane(arrow, .lin(even([RGB(0xFFE9A0), RGB(0xE7A93A)]), P(divX, hy - 18), P(divX, hy + 18)), lw: 0.9)
    for i in 0..<3 {
        let sxp = s0 + F(i) * sStep
        if i < 2 {
            c.pane(circle(sxp, hy, sr), .rad(even([RGB(0xFFF4C6), RGB(0xF1C75E)]), P(sxp + 10, hy - 16), sr * 1.2), lw: 1.1)
            frogFace(c, sxp, hy + 5, 0.62, i == 0 ? RGB(0x56B947) : RGB(0x2FB5A0))
        } else {
            c.pane(circle(sxp, hy, sr), .rad(even([RGB(0xF6F3EA), RGB(0xE1DCCD)]), P(sxp, hy), sr), lw: 1.1, opal: true)
            c.push(CGAffineTransform(translationX: sxp, y: hy + 5).scaledBy(x: 0.62, y: 0.62))
            let ghost = ellipse(0, 6, 46, 30).union(circle(-25, -20, 16)).union(circle(25, -20, 16))
            c.pane(ghost, .lin(even([RGB(0xD5EEDB), RGB(0xB3D9BF)]), P(0, -36), P(0, 36)), lw: 1.0, opal: true)
            c.pop()
            c.emitStroke(circle(sxp, hy, sr + 3), RGB(0xFFE9A0), 0.6, 4, blur: 10)
        }
    }

    // water clarity meter: murky drop | 5 segments, murky -> clear | clear drop
    let segW: F = 38, segG: F = 9, gh: F = 124, gp: F = 26
    let gw = gp + 64 + 14 + 5 * segW + 4 * segG + 14 + 64 + gp
    let gx = Wu - inset - gw, gy: F = 24, gcy = gy + gh / 2
    let s1 = gx + gp + 64 + 14, s2 = s1 + 5 * segW + 4 * segG + 14
    panel(c, gx, gy, gw, gh, 36, seams: [s1 - 7, s2 - 7])
    let murk = RGB(0x8C8A46), clear = RGB(0x5FE3E6)   // segment 4 = murk.mix(clear, 0.75) = the deep-water teal
    _ = drop(c, gx + gp + 32, gcy + 2, 0.82, [RGB(0xC4BE7A), RGB(0x8C8A46), RGB(0x5A5A2E)])
    for (dx, dy) in [(F(-8), F(6)), (F(9), F(16)), (F(-2), F(24)), (F(12), F(-2))] { c.paintFill(circle(gx + gp + 32 + dx, gcy + 2 + dy, 3), 0.55) }
    let cd = gx + gw - gp - 32
    _ = drop(c, cd, gcy + 2, 0.82, [RGB(0xC8F7FF), RGB(0x3AA4E8), RGB(0x1F5FBF)])
    c.emitFill(ellipse(cd + 10, gcy - 4, 5, 10, 0.4), RGB(0xFFFFFF), 0.7)
    c.sparkle(cd + 26, gcy - 32, 12, 0.9)
    // level 4 of 5: segments up to the current one are lit glass, the rest is dim unlit glass;
    // the current segment glows, wears a gold ring and has a gold bead under it
    let level = 4, segH: F = 60
    for i in 0..<5 {
        let bx = s1 + F(i) * (segW + segG), by = gy + 22
        let col = murk.mix(clear, F(i) / 4)
        if i < level {
            c.pane(rrect(bx, by, segW, segH, 15), .rad(even([col.k(1.3), col, col.k(0.8)]), P(bx + segW / 2, by + segH * 0.45), segH * 0.7), lw: 1.0)
        } else {
            c.pane(rrect(bx, by, segW, segH, 15), .lin(even([RGB(0x6B7680), RGB(0x4C5560)]), P(bx, by), P(bx, by + segH)), lw: 1.0)
        }
        if i == level - 1 {
            c.glow(bx + segW / 2, by + segH / 2, 54, RGB(0xA0FFF0), 0.30)
            c.emitStroke(rrect(bx - 5, by - 5, segW + 10, segH + 10, 19), RGB(0xFFE79A), 0.85, 3.5, blur: 9)
            let bead = line([(bx + segW / 2, by + segH + 7), (bx + segW / 2 + 9, by + segH + 16), (bx + segW / 2, by + segH + 25), (bx + segW / 2 - 9, by + segH + 16)]); bead.closeSubpath()
            c.pane(bead, .rad(even([RGB(0xFFF4C0), RGB(0xF2B53A)]), P(bx + segW / 2, by + segH + 14), 14), lw: 0.8)
            c.glow(bx + segW / 2, by + segH + 16, 18, RGB(0xFFE08A), 0.35)
        }
    }

    c.frontOn = false

    // the leap: the frog picked in the tray (glowing tile) is in mid-air above the glowing pad.
    // One short arc of gold beads, small near the frog and growing toward the pad, says where it lands.
    let fx = padX[2] + 121, fy: F = 292, fs: F = 0.95, frot: F = -0.2
    let l0 = P(fx - 46, fy + 74), l2 = P(padX[2] + 12, surf - 18), l1 = P(l2.x + 30, l0.y - 6)
    func arc(_ t: F) -> CGPoint { P((1 - t) * (1 - t) * l0.x + 2 * (1 - t) * t * l1.x + t * t * l2.x, (1 - t) * (1 - t) * l0.y + 2 * (1 - t) * t * l1.y + t * t * l2.y) }
    for k in 0..<5 {
        let t = 0.06 + F(k) / 4 * 0.86, q = arc(t), r: F = 4.5 + t * 6.5
        c.pane(circle(q.x, q.y, r), .rad(even([RGB(0xFFF3B8), RGB(0xF0A626)]), P(q.x, q.y), r * 1.1), lw: 0.5)
        c.glow(q.x, q.y, r * 2.6, RGB(0xFFD978), 0.28)
    }
    // the leaping frog (focal action): a pane of the window like the others, lit through, no cast shadow
    frog(c, fx, fy, fs, body: RGB(0x5CC63F), belly: RGB(0xEAF2A0), toes: RGB(0xA6E070), rot: frot, leaping: true)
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
    let cl = bytes(c.clean, N), ik = bytes(c.ink, N)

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

    let sunX = Float(c.sun.x) * u, sunY = Float(c.sun.y) * u, surfY = 432 * u
    var outR = [Float](repeating: 0, count: N), outG = outR, outB = outR

    for y in 0..<H {
        for x in 0..<W {
            let i = y * W + x
            let lab = label[i]
            let lr = Float(lab == -1 ? 0 : lab)
            let rj = hash(Int32(lr), 3, 99), rh = hash(Int32(lr), 7, 99), rs = hash(Int32(lr), 11, 99), ra = hash(Int32(lr), 13, 99)
            let isClean = cl[i] > 127
            // each sheet of glass has its own make: 0 streaky cathedral, 1 hammered, 2 seedy, 3 wispy opalescent streaks
            let kind = Int(hash(Int32(lr), 17, 99) * 4)
            let dens = 0.90 + 0.20 * hash(Int32(lr), 19, 99)          // per-sheet density (how much light passes)
            let freq = 0.08 + 0.16 * hash(Int32(lr), 23, 99)
            let xu = Float(x) / u, yu = Float(y) / u
            // refraction: the colour inside a sheet is seen through uneven glass, so its gradient wobbles
            var r = cR[i], g = cG[i], b = cB[i]
            if !isClean && lab >= 0 {
                let amp: Float = (kind == 1 ? 7 : 3.5) * u
                let ox = Int((fbm(xu / 18 + 3.1, yu / 18, 51, 2) - 0.5) * amp), oy = Int((fbm(xu / 18, yu / 18 + 7.7, 52, 2) - 0.5) * amp)
                let sx = min(max(x + ox, 0), W - 1), sy = min(max(y + oy, 0), H - 1), j = sy * W + sx
                if label[j] == lab { r = cR[j]; g = cG[j]; b = cB[j] }
            }

            let isFront = fr[i] > 127
            let opal = Float(mt[i]) / 255
            let jit: Float = isClean ? 0 : (isFront ? 0.75 : 1)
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
            var L: Float = 0.80 + 0.40 * exp(-d2 / 0.12)
            if Float(y) > surfY { L *= 1 - 0.30 * min(1, (Float(y) - surfY) / (Float(H) - surfY)) }
            if isFront { L = 0.98 }

            var T: Float = 1
            if !isClean {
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
            var matte: Float = isClean ? 1 : 1 - 0.40 * min(1, n * 1.5) * (1 - opal * 0.4)
            if !isClean && n > 0.04 && leadF[i] < 0.3 {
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
            let lm = leadF[i]
            if lm > 0.01 {
                let hx = bevel[min(i + 1, N - 1)] - bevel[max(i - 1, 0)]
                let hy = bevel[min(i + W, N - 1)] - bevel[max(i - W, 0)]
                var nx = -hx * 3.2, ny = -hy * 3.2, nz: Float = 1
                let nl = sqrt(nx * nx + ny * ny + nz * nz); nx /= nl; ny /= nl; nz /= nl
                var lx = -dx, ly = -dy, lz: Float = 0.9
                let ll = sqrt(lx * lx + ly * ly + lz * lz); lx /= ll; ly /= ll; lz /= ll
                let diff = max(0, nx * lx + ny * ly + nz * lz)
                let spec = pow(max(0, (nx * lx + ny * ly + nz * (lz + 1)) / sqrt(lx * lx + ly * ly + (lz + 1) * (lz + 1))), 30)
                let pat = (fbm(xu / 6, yu / 6, 77, 2) - 0.5) * 0.05
                let base: Float = 0.085 + pat
                let lR = base * (0.55 + 0.7 * diff) + spec * 0.42, lG = base * (0.55 + 0.7 * diff) + spec * 0.40, lB = (base + 0.012) * (0.55 + 0.7 * diff) + spec * 0.36
                let w = min(1, max(0, (lm - 0.25) / 0.5))
                let ww = w * w * (3 - 2 * w)
                // thin bright line on the light-facing flange of the came
                let gl = sqrt(hx * hx + hy * hy) + 1e-5, ll2 = sqrt(dx * dx + dy * dy) + 1e-5
                let face = max(0, (hx * dx + hy * dy) / (gl * ll2))
                let edge = min(1, gl * 3.5) * max(0, 1 - abs(bevel[i] - 0.45) / 0.3)
                let hl = face * edge * 0.85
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
        let ia = Float(ik[i]) / 255
        if ia > 0 { R = R * (1 - ia) + 0.13 * ia; G = G * (1 - ia) + 0.10 * ia; B = B * (1 - ia) + 0.09 * ia }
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
