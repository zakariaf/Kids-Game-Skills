// Singing Garden — concept mockup renderer (game not built).
// Style: watercolour and ink. Every pixel is made by this file: a cold-press paper height field made
// from gradient noise at native resolution, transparent glazes composited subtractively
// (paper * pigment^density), wobbly wet edges with a darker dried rim, granulation that depends on the
// pigment (heavy in ultramarine and violet, almost none in yellow) and settles in drifts, dry-brush
// sparkle of bare paper inside the washes, wet-in-wet blooms and cauliflower back-runs, reserved paper
// (clouds are bare sheet with a hard tide line on top and a soft, bloomed underside; the sun sits in a
// lemon bleed with a dry edge), a torn, unpainted paper border with fibres, and a sepia/indigo pen line that swells, tapers, lifts off and sits a little off the colour,
// used loosely across the whole scene. One key light from the upper left.
//
// Build:  swiftc -O render.swift -o render
// Run:    ./render <output-dir>      (writes ipad.jpg 2388x1668 and iphone.jpg 2556x1179)

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// MARK: - Noise

@inline(__always) func hashU(_ x: Int32, _ y: Int32, _ s: Int32) -> UInt32 {
    var h = UInt32(bitPattern: x &* 374761393 &+ y &* 668265263 &+ s &* 1442695041)
    h = (h ^ (h >> 13)) &* 1274126177
    return h ^ (h >> 16)
}

@inline(__always) func hash2(_ x: Int32, _ y: Int32, _ s: Int32) -> Double {
    Double(hashU(x, y, s) & 0xffffff) / Double(0xffffff)
}

/// 1D value noise (for stroke tremor and edge wobble along a line).
@inline(__always) func vnoise(_ x: Double, _ y: Double, _ s: Int32) -> Double {
    let xf = floor(x), yf = floor(y)
    let fx = x - xf, fy = y - yf
    let ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy)
    let ix = Int32(truncatingIfNeeded: Int(xf)), iy = Int32(truncatingIfNeeded: Int(yf))
    let a = hash2(ix, iy, s), b = hash2(ix &+ 1, iy, s)
    let c = hash2(ix, iy &+ 1, s), d = hash2(ix &+ 1, iy &+ 1, s)
    let top = a + (b - a) * ux, bot = c + (d - c) * ux
    return top + (bot - top) * uy
}

@inline(__always) func gdot(_ h: UInt32, _ x: Double, _ y: Double) -> Double {
    switch h & 7 {
    case 0: return x
    case 1: return -x
    case 2: return y
    case 3: return -y
    case 4: return (x + y) * 0.7071
    case 5: return (-x + y) * 0.7071
    case 6: return (x - y) * 0.7071
    default: return (-x - y) * 0.7071
    }
}

/// 2D gradient (Perlin) noise, about -0.7...0.7. No square cells, unlike value noise.
@inline(__always) func gnoise(_ x: Double, _ y: Double, _ s: Int32) -> Double {
    let xf = floor(x), yf = floor(y)
    let fx = x - xf, fy = y - yf
    let ix = Int32(truncatingIfNeeded: Int(xf)), iy = Int32(truncatingIfNeeded: Int(yf))
    let a = gdot(hashU(ix, iy, s), fx, fy)
    let b = gdot(hashU(ix &+ 1, iy, s), fx - 1, fy)
    let c = gdot(hashU(ix, iy &+ 1, s), fx, fy - 1)
    let d = gdot(hashU(ix &+ 1, iy &+ 1, s), fx - 1, fy - 1)
    let ux = fx * fx * fx * (fx * (fx * 6 - 15) + 10), uy = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    let top = a + (b - a) * ux, bot = c + (d - c) * ux
    return top + (bot - top) * uy
}

/// Fractal gradient noise mapped to about 0...1 around 0.5.
@inline(__always) func fbm(_ x: Double, _ y: Double, _ s: Int32, _ oct: Int) -> Double {
    var sum = 0.0, amp = 0.5, f = 1.0, norm = 0.0
    for o in 0..<oct {
        sum += amp * gnoise(x * f + Double(o) * 17.3, y * f - Double(o) * 9.1, s &+ Int32(o) &* 17)
        norm += amp; amp *= 0.5; f *= 2.03
    }
    return 0.5 + 1.1 * sum / norm
}

@inline(__always) func clamp01(_ v: Double) -> Double { min(1, max(0, v)) }
@inline(__always) func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = clamp01((x - a) / (b - a)); return t * t * (3 - 2 * t)
}
func n1(_ t: Double, _ s: Int32) -> Double { vnoise(t, 0.5, s) }

// MARK: - Colour

struct RGB { var r, g, b: Double
    init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    func mix(_ o: RGB, _ t: Double) -> RGB { RGB(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
}

// Pigments: the colour each one makes on white paper at density 1.
let PAPER      = RGB(0.992, 0.982, 0.958)
let ULTRA      = RGB(0.50, 0.60, 0.90)
let CERULEAN   = RGB(0.66, 0.84, 0.95)
let PEACH      = RGB(1.00, 0.90, 0.76)
let OCHRE      = RGB(0.95, 0.78, 0.44)
let SAP        = RGB(0.64, 0.80, 0.38)
let LEAFLIGHT  = RGB(0.86, 0.92, 0.56)
let HOOKER     = RGB(0.44, 0.64, 0.38)
let SHADOW     = RGB(0.82, 0.82, 0.93)
let SEPIA      = RGB(0.34, 0.23, 0.18)     // the pen: warm sepia ...
let INDIGO     = RGB(0.26, 0.27, 0.44)     // ... and indigo for the UI, the trail and the notes
let SOIL       = RGB(0.80, 0.62, 0.48)

// Instrument colours (colour = instrument = flower), at transparent-wash strength
let RED    = RGB(0.95, 0.48, 0.42)   // tulip    - drum
let BLUE   = RGB(0.52, 0.64, 0.95)   // bluebell - bell
let YELLOW = RGB(1.00, 0.86, 0.42)   // daffodil - trumpet
let VIOLET = RGB(0.74, 0.60, 0.90)   // aster    - xylophone
let ORANGE = RGB(0.99, 0.66, 0.34)
let CRIMSON = RGB(0.88, 0.38, 0.46)
let PINK   = RGB(0.99, 0.76, 0.76)

// Key light direction (towards the light, y down): upper left.
let LX = -0.55, LY = -0.83

// MARK: - Geometry helpers (y-down coordinates everywhere)

var GS: CGFloat = 1             // pixel scale of the frame being drawn (1 = iPad height)
var FS: CGFloat = 1.25          // flower scale

func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

func cubic(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint, _ n: Int = 40) -> [CGPoint] {
    (0...n).map { i in
        let t = CGFloat(i) / CGFloat(n), u = 1 - t
        let x = u*u*u*a.x + 3*u*u*t*b.x + 3*u*t*t*c.x + t*t*t*d.x
        let y = u*u*u*a.y + 3*u*u*t*b.y + 3*u*t*t*c.y + t*t*t*d.y
        return P(x, y)
    }
}

func catmull(_ p: [CGPoint], _ n: Int = 16) -> [CGPoint] {
    guard p.count > 1 else { return p }
    var out: [CGPoint] = []
    for i in 0..<(p.count - 1) {
        let p0 = p[max(0, i - 1)], p1 = p[i], p2 = p[i + 1], p3 = p[min(p.count - 1, i + 2)]
        for k in 0..<n {
            let t = CGFloat(k) / CGFloat(n), t2 = t * t, t3 = t2 * t
            let x = 0.5 * ((2*p1.x) + (-p0.x + p2.x)*t + (2*p0.x - 5*p1.x + 4*p2.x - p3.x)*t2 + (-p0.x + 3*p1.x - 3*p2.x + p3.x)*t3)
            let y = 0.5 * ((2*p1.y) + (-p0.y + p2.y)*t + (2*p0.y - 5*p1.y + 4*p2.y - p3.y)*t2 + (-p0.y + 3*p1.y - 3*p2.y + p3.y)*t3)
            out.append(P(x, y))
        }
    }
    out.append(p.last!)
    return out
}

/// Points round an ellipse, with a hand-drawn radius wobble.
func ellipsePts(_ c: CGPoint, _ rx: CGFloat, _ ry: CGFloat, rot: CGFloat = 0, a0: CGFloat = 0, a1: CGFloat = 2 * .pi,
                n: Int = 64, wob: CGFloat = 0, seed: Int32 = 0) -> [CGPoint] {
    (0...n).map { i in
        let a = a0 + (a1 - a0) * CGFloat(i) / CGFloat(n)
        let k = 1 + wob * CGFloat(n1(Double(a) * 1.7, seed) - 0.5)
        let x = cos(a) * rx * k, y = sin(a) * ry * k
        return P(c.x + x * cos(rot) - y * sin(rot), c.y + x * sin(rot) + y * cos(rot))
    }
}

func poly(_ pts: [CGPoint]) -> CGPath {
    let p = CGMutablePath(); p.addLines(between: pts); p.closeSubpath(); return p
}

func blob(_ c: CGPoint, _ rx: CGFloat, _ ry: CGFloat, wob: CGFloat = 0.12, rot: CGFloat = 0, seed: Int32 = 0) -> CGPath {
    poly(ellipsePts(c, rx, ry, rot: rot, n: 72, wob: wob, seed: seed))
}

func circle(_ c: CGPoint, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2*r, height: 2*r), transform: nil) }

func rotPt(_ p: CGPoint, _ c: CGPoint, _ a: CGFloat) -> CGPoint {
    let dx = p.x - c.x, dy = p.y - c.y
    return P(c.x + dx * cos(a) - dy * sin(a), c.y + dx * sin(a) + dy * cos(a))
}

/// A brush stroke: a filled outline whose width follows pen pressure (taper in, swell, taper out)
/// with hand tremor. `vary` is how much the pressure wanders along the stroke.
func brush(_ pts: [CGPoint], _ w: CGFloat, t0: CGFloat = 0.2, t1: CGFloat = 0.35, minW: CGFloat = 0.18, seed: Int32 = 0,
           vary: CGFloat = 0.36, wStart: CGFloat = 1, wave: Double = 45) -> CGPath {
    guard pts.count > 1 else { return CGMutablePath() }
    var len: [CGFloat] = [0]
    for i in 1..<pts.count { len.append(len[i-1] + hypot(pts[i].x - pts[i-1].x, pts[i].y - pts[i-1].y)) }
    let L = max(len.last!, 1)
    var left: [CGPoint] = [], right: [CGPoint] = []
    for i in 0..<pts.count {
        let a = pts[max(0, i - 1)], b = pts[min(pts.count - 1, i + 1)]
        var nx = -(b.y - a.y), ny = b.x - a.x
        let nl = max(hypot(nx, ny), 0.0001); nx /= nl; ny /= nl
        let t = len[i] / L
        let pin = t0 > 0 ? min(1, t / t0) : 1, pout = t1 > 0 ? min(1, (1 - t) / t1) : 1
        let prof = max(minW, pow(pin, 0.7) * pow(pout, 0.8))
        let trem = (1 - vary * 0.5) + vary * CGFloat(n1(Double(len[i]) / (wave * Double(GS)), seed))
        let hw = w * 0.5 * prof * trem * (wStart + (1 - wStart) * t)
        left.append(P(pts[i].x + nx * hw, pts[i].y + ny * hw))
        right.append(P(pts[i].x - nx * hw, pts[i].y - ny * hw))
    }
    let p = CGMutablePath(); p.addLines(between: left + right.reversed()); p.closeSubpath(); return p
}

/// A pen line: thin-to-thick pressure, tapered ends, and breaks where the nib lifted off the paper.
func pen(_ pts: [CGPoint], _ w: CGFloat, t0: CGFloat = 0.2, t1: CGFloat = 0.35, minW: CGFloat = 0.1, seed: Int32 = 0,
         breaks: Bool = true, wave: Double = 45) -> CGPath {
    let out = CGMutablePath()
    guard pts.count > 1 else { return out }
    var len: [CGFloat] = [0]
    for i in 1..<pts.count { len.append(len[i-1] + hypot(pts[i].x - pts[i-1].x, pts[i].y - pts[i-1].y)) }
    let L = len.last!
    let ww = w * 0.8
    if !breaks || L < 110 * GS || pts.count < 8 {
        out.addPath(brush(pts, ww, t0: t0, t1: t1, minW: minW, seed: seed, vary: 0.85, wave: wave)); return out
    }
    var start = 0; var k: Int32 = 0
    while start < pts.count - 1 {
        let segLen = (70 + 160 * CGFloat(hash2(seed, k, 61))) * GS
        var end = start + 1
        while end < pts.count - 1 && len[end] - len[start] < segLen { end += 1 }
        if pts.count - 1 - end < 4 { end = pts.count - 1 }
        let seg = Array(pts[start...end])
        let first = start == 0, last = end == pts.count - 1
        out.addPath(brush(seg, ww, t0: first ? t0 : 0.16, t1: last ? t1 : 0.2, minW: minW, seed: seed &+ k, vary: 0.85, wave: wave))
        if last { break }
        let gap = hash2(seed, k, 62) < 0.65 ? (5 + 10 * CGFloat(hash2(seed, k, 63))) * GS : 0
        var ns = end
        while ns < pts.count - 1 && len[ns] - len[end] < gap { ns += 1 }
        start = ns; k += 1
    }
    return out
}

/// A loose contour: the pen follows a form in runs of different length and pressure, lifts off for a while,
/// comes back down a little off the line. `keep` is the share of the line that gets drawn.
func loose(_ pts: [CGPoint], _ w: CGFloat, seed: Int32, keep: Double = 0.7, off: CGFloat = 0) -> CGPath {
    let out = CGMutablePath()
    guard pts.count > 2 else { return out }
    var len: [CGFloat] = [0]
    for i in 1..<pts.count { len.append(len[i-1] + hypot(pts[i].x - pts[i-1].x, pts[i].y - pts[i-1].y)) }
    var a = 0; var k: Int32 = 0
    while a < pts.count - 2 {
        let run = (60 + 200 * CGFloat(hash2(seed, k, 71))) * GS
        var b = a + 1
        while b < pts.count - 1 && len[b] - len[a] < run { b += 1 }
        if hash2(seed, k, 72) < keep && b - a >= 2 {
            let dx = (CGFloat(hash2(seed, k, 73)) - 0.5) * 2 * off, dy = (CGFloat(hash2(seed, k, 74)) - 0.5) * 2 * off
            let ww = w * (0.55 + 0.9 * CGFloat(hash2(seed, k, 75)))
            out.addPath(brush(pts[a...b].map { P($0.x + dx, $0.y + dy) }, ww, t0: 0.25 + 0.3 * CGFloat(hash2(seed, k, 76)),
                              t1: 0.3 + 0.4 * CGFloat(hash2(seed, k, 77)), minW: 0.06, seed: seed &+ k, vary: 0.9))
        }
        let gap = (14 + 70 * CGFloat(hash2(seed, k, 78))) * GS
        var c = b
        while c < pts.count - 1 && len[c] - len[b] < gap { c += 1 }
        a = c; k += 1
    }
    return out
}

// MARK: - Painter (float canvas, subtractive glazes)

struct Wash {
    var pig: RGB
    var pig2: RGB? = nil          // second pigment dropped in wet-in-wet
    var mixScale: Double = 220
    var density: Double = 1
    var edge: Double = 0.7        // pigment pooling at the drying edge
    var edgeR: Double = 9
    var soft: Double = 0          // wet edge: blur radius of the coverage
    var wobble: Double = 3.5      // edge wander in px
    var wobbleScale: Double = 40
    var gran: Double = 0.35       // granulation into paper valleys (only where the wash is dark); scaled per pigment
    var bloom: Double = 0.35      // low-frequency density variation
    var bloomScale: Double = 140
    var backrun: Double = 0       // cauliflower blooms
    var backrunScale: Double = 260
    var shade: Double = 0.35      // darker away from the key light, across the shape
    var seed: Int32 = 1
    var sparkle: Double = 0.55    // dry patches where the brush skipped the tops of the tooth: bare paper inside the shape
    var densityFn: ((Double, Double) -> Double)? = nil
    var pigFn: ((Double, Double) -> RGB)? = nil
}

final class Painter {
    let w: Int, h: Int
    let S: Double                   // scale (1 = iPad height)
    var R: [Float], G: [Float], B: [Float]
    var paper: [Float]
    var inkCount: Int32 = 0

    init(_ w: Int, _ h: Int) {
        self.w = w; self.h = h; S = Double(h) / 1668.0
        let n = w * h
        R = [Float](repeating: Float(PAPER.r), count: n)
        G = [Float](repeating: Float(PAPER.g), count: n)
        B = [Float](repeating: Float(PAPER.b), count: n)
        paper = [Float](repeating: 0.5, count: n)
        paper.withUnsafeMutableBufferPointer { pp in
            DispatchQueue.concurrentPerform(iterations: h) { y in
                let yd = Double(y)
                for x in 0..<w {
                    let xd = Double(x)
                    // cold-press tooth at native resolution: four octaves of gradient noise, no cells
                    let t = 0.30 * gnoise(xd / 2.3, yd / 2.3, 101) + 0.34 * gnoise(xd / 5.1, yd / 5.1, 102)
                          + 0.22 * gnoise(xd / 11.0, yd / 11.0, 103) + 0.14 * gnoise(xd / 31.0, yd / 31.0, 104)
                    pp[y * w + x] = Float(0.5 + t)
                }
            }
        }
    }

    func clipRect(_ r: CGRect) -> (Int, Int, Int, Int)? {
        let x0 = max(0, Int(floor(r.minX))), y0 = max(0, Int(floor(r.minY)))
        let x1 = min(w, Int(ceil(r.maxX))), y1 = min(h, Int(ceil(r.maxY)))
        if x1 <= x0 || y1 <= y0 { return nil }
        return (x0, y0, x1 - x0, y1 - y0)
    }

    /// Renders a coverage mask for a rect of the canvas. The closure draws white on black in canvas coords.
    func mask(_ x0: Int, _ y0: Int, _ bw: Int, _ bh: Int, _ draw: (CGContext) -> Void) -> [Float] {
        let ctx = CGContext(data: nil, width: bw, height: bh, bitsPerComponent: 8, bytesPerRow: bw,
                            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        ctx.setFillColor(gray: 0, alpha: 1); ctx.fill(CGRect(x: 0, y: 0, width: bw, height: bh))
        ctx.translateBy(x: 0, y: CGFloat(bh)); ctx.scaleBy(x: 1, y: -1)
        ctx.translateBy(x: -CGFloat(x0), y: -CGFloat(y0))
        ctx.setFillColor(gray: 1, alpha: 1); ctx.setStrokeColor(gray: 1, alpha: 1)
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        draw(ctx)
        let data = ctx.data!.bindMemory(to: UInt8.self, capacity: bw * bh)
        var m = [Float](repeating: 0, count: bw * bh)
        for i in 0..<(bw * bh) { m[i] = Float(data[i]) / 255 }
        return m
    }

    func blur(_ a: [Float], _ bw: Int, _ bh: Int, _ r: Int, passes: Int = 2) -> [Float] {
        if r < 1 { return a }
        var src = a, tmp = [Float](repeating: 0, count: a.count)
        let inv = 1 / Float(2 * r + 1)
        for _ in 0..<passes {
            src.withUnsafeBufferPointer { s in tmp.withUnsafeMutableBufferPointer { t in
                DispatchQueue.concurrentPerform(iterations: bh) { y in
                    var acc: Float = 0
                    let row = y * bw
                    for k in -r...r { let xx = min(bw - 1, max(0, k)); acc += s[row + xx] }
                    for x in 0..<bw {
                        t[row + x] = acc * inv
                        let xa = min(bw - 1, x + r + 1), xs = max(0, x - r)
                        acc += s[row + xa] - s[row + xs]
                    }
                }
            }}
            tmp.withUnsafeBufferPointer { s in src.withUnsafeMutableBufferPointer { t in
                DispatchQueue.concurrentPerform(iterations: bw) { x in
                    var acc: Float = 0
                    for k in -r...r { let yy = min(bh - 1, max(0, k)); acc += s[yy * bw + x] }
                    for y in 0..<bh {
                        t[y * bw + x] = acc * inv
                        let ya = min(bh - 1, y + r + 1), ys = max(0, y - r)
                        acc += s[ya * bw + x] - s[ys * bw + x]
                    }
                }
            }}
        }
        return src
    }

    /// A transparent watercolour glaze.
    func wash(_ rect: CGRect, _ s: Wash, _ draw: (CGContext) -> Void) {
        let pad = CGFloat(max(s.wobble * 1.5, s.edgeR * 2.5, s.soft * 3) + 6)
        guard let (x0, y0, bw, bh) = clipRect(rect.insetBy(dx: -pad, dy: -pad)) else { return }
        let raw = mask(x0, y0, bw, bh, draw)
        // wobble the edge: resample the mask through a smooth displacement field
        var m = raw
        if s.wobble > 0 {
            raw.withUnsafeBufferPointer { src in m.withUnsafeMutableBufferPointer { dst in
                DispatchQueue.concurrentPerform(iterations: bh) { y in
                    for x in 0..<bw {
                        let gx = Double(x + x0), gy = Double(y + y0)
                        let dx = (fbm(gx / s.wobbleScale, gy / s.wobbleScale, s.seed &+ 11, 3) - 0.5) * 2 * s.wobble
                        let dy = (fbm(gx / s.wobbleScale, gy / s.wobbleScale, s.seed &+ 29, 3) - 0.5) * 2 * s.wobble
                        let sx = min(Double(bw - 1), max(0, Double(x) + dx)), sy = min(Double(bh - 1), max(0, Double(y) + dy))
                        let ix = min(bw - 2, Int(sx)), iy = min(bh - 2, Int(sy))
                        let fx = Float(sx - Double(ix)), fy = Float(sy - Double(iy))
                        let a = src[iy * bw + ix], b = src[iy * bw + ix + 1]
                        let c = src[(iy + 1) * bw + ix], d = src[(iy + 1) * bw + ix + 1]
                        dst[y * bw + x] = (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy
                    }
                }
            }}
        }
        let cov = s.soft > 0 ? blur(m, bw, bh, Int(s.soft)) : m
        let eb = s.edge > 0 ? blur(m, bw, bh, max(1, Int(s.edgeR))) : m
        let rcx = Double(rect.midX), rcy = Double(rect.midY)
        let rhw = Double(max(rect.width, 1)) / 2, rhh = Double(max(rect.height, 1)) / 2
        let w = self.w
        R.withUnsafeMutableBufferPointer { Rp in G.withUnsafeMutableBufferPointer { Gp in B.withUnsafeMutableBufferPointer { Bp in
        paper.withUnsafeBufferPointer { pp in
            DispatchQueue.concurrentPerform(iterations: bh) { y in
                for x in 0..<bw {
                    let li = y * bw + x
                    let c = Double(cov[li])
                    if c < 0.003 { continue }
                    let gx = Double(x + x0), gy = Double(y + y0)
                    let gi = (y + y0) * w + (x + x0)
                    var d = s.density * c
                    if s.bloom > 0 {
                        d *= max(0.05, 1 + s.bloom * (fbm(gx / s.bloomScale, gy / s.bloomScale, s.seed &+ 41, 3) - 0.5) * 2.0)
                    }
                    if s.edge > 0 {
                        let e = max(0, Double(m[li] - eb[li]))
                        d *= 1 + s.edge * e * 2.6
                    }
                    if s.backrun > 0 {
                        let wx = gx + (fbm(gx / 60, gy / 60, s.seed &+ 5, 3) - 0.5) * 70
                        let wy = gy + (fbm(gx / 60, gy / 60, s.seed &+ 7, 3) - 0.5) * 70
                        let b = fbm(wx / s.backrunScale, wy / s.backrunScale, s.seed &+ 53, 4)
                        let th = 0.62
                        let inside = smooth(th - 0.01, th + 0.01, b)
                        let rimT = (b - th) / 0.016
                        let rim = exp(-rimT * rimT)
                        d *= (1 - s.backrun * 0.55 * inside) * (1 + s.backrun * 1.2 * rim)
                    }
                    if s.shade != 0 {
                        let u = (gx - rcx) / rhw, v = (gy - rcy) / rhh
                        d *= max(0.2, 1 + s.shade * -(u * LX + v * LY) * 0.6)
                    }
                    if let f = s.densityFn { d *= f(gx, gy) }
                    var col = s.pig
                    if let f = s.pigFn { col = f(gx, gy) }
                    if let p2 = s.pig2 {
                        let t = smooth(0.36, 0.64, fbm(gx / s.mixScale, gy / s.mixScale, s.seed &+ 77, 3))
                        col = col.mix(p2, t)
                    }
                    if s.gran > 0 {
                        // pigment settles into the valleys of the tooth, only where there is enough of it, and by pigment:
                        // ultramarine and violets granulate heavily, earths a little, yellows and greens hardly at all.
                        // It clumps in drifts, not as an even filter.
                        let lum = (col.r + col.g + col.b) / 3
                        let gk = min(1.7, 0.08 + 3.2 * max(0, col.b - (col.r + col.g) * 0.5) + 1.1 * max(0, 0.80 - lum)
                                     - 0.6 * max(0, (col.r + col.g) * 0.5 - col.b - 0.25))
                        let valley = 0.5 - Double(pp[gi])
                        let clump = gnoise(gx / 3.4, gy / 3.4, s.seed &+ 91)
                        let drift = smooth(0.32, 0.68, fbm(gx / 120, gy / 120, s.seed &+ 93, 2))
                        let settle = smooth(0.12, 0.8, d)
                        var g = valley * 2.6 + clump * 0.9
                        if g < 0 { g *= 0.35 }          // it darkens the valleys far more than it clears the peaks
                        d *= max(0, 1 + s.gran * max(0, gk) * g * settle * (0.25 + 1.2 * drift))
                    }
                    if s.sparkle > 0 {
                        // the brush skated over the tops of the tooth in places: genuine white paper inside the wash
                        let tooth = Double(pp[gi]) - 0.5
                        let patch = fbm(gx / 70, gy / 70, s.seed &+ 97, 2)
                        let k = smooth(0.215, 0.25, tooth + 0.12 * (patch - 0.5)) * smooth(0.63, 0.73, patch)
                        d *= 1 - min(0.97, s.sparkle * k * 1.8)
                    }
                    if d <= 0 { continue }
                    Rp[gi] *= Float(pow(max(col.r, 0.002), d))
                    Gp[gi] *= Float(pow(max(col.g, 0.002), d))
                    Bp[gi] *= Float(pow(max(col.b, 0.002), d))
                }
            }
        }}}}
    }

    func washPath(_ path: CGPath, _ s: Wash) {
        wash(path.boundingBoxOfPath, s) { c in c.addPath(path); c.fillPath() }
    }

    /// Lifting: scrub back towards white paper.
    func lift(_ path: CGPath, _ amount: Double, soft: Int = 2, fn: ((Double, Double) -> Double)? = nil) {
        let rect = path.boundingBoxOfPath.insetBy(dx: -CGFloat(soft * 3 + 4), dy: -CGFloat(soft * 3 + 4))
        guard let (x0, y0, bw, bh) = clipRect(rect) else { return }
        let m = blur(mask(x0, y0, bw, bh) { c in c.addPath(path); c.fillPath() }, bw, bh, soft)
        let w = self.w
        for y in 0..<bh { for x in 0..<bw {
            var k = Float(amount) * m[y * bw + x]
            if k > 0, let f = fn { k *= Float(f(Double(x + x0), Double(y + y0))) }
            if k <= 0 { continue }
            let gi = (y + y0) * w + x + x0
            R[gi] += (Float(PAPER.r) - R[gi]) * k
            G[gi] += (Float(PAPER.g) - G[gi]) * k
            B[gi] += (Float(PAPER.b) - B[gi]) * k
        }}
    }

    /// Ink: hard-edged, pooled unevenly, a little dry-brush break-up from the paper tooth.
    /// Each call is shifted a few pixels off the colour, the way a pen line never quite registers.
    func ink(_ rect: CGRect? = nil, col: RGB = SEPIA, density: Double = 1.0, dry: Double = 0.35, shift: Bool = true,
             fn: ((Double, Double) -> Double)? = nil, _ draw: (CGContext) -> Void) {
        inkCount &+= 1
        let k = inkCount
        let sx = shift ? CGFloat(hash2(k, 1, 909) - 0.5) * 7 * GS : 0
        let sy = shift ? CGFloat(hash2(k, 2, 909) - 0.5) * 6 * GS : 0
        let r = (rect ?? CGRect(x: 0, y: 0, width: w, height: h)).insetBy(dx: -8, dy: -8)
        guard let (x0, y0, bw, bh) = clipRect(r) else { return }
        let m = mask(x0, y0, bw, bh) { c in c.translateBy(x: sx, y: sy); draw(c) }
        let w = self.w
        R.withUnsafeMutableBufferPointer { Rp in G.withUnsafeMutableBufferPointer { Gp in B.withUnsafeMutableBufferPointer { Bp in
        paper.withUnsafeBufferPointer { pp in
            DispatchQueue.concurrentPerform(iterations: bh) { y in
                for x in 0..<bw {
                    let c = Double(m[y * bw + x]); if c < 0.004 { continue }
                    let gi = (y + y0) * w + x + x0
                    let tooth = Double(pp[gi]) - 0.5
                    let pool = 0.75 + 0.5 * fbm(Double(x + x0) / 26, Double(y + y0) / 26, k, 2)
                    var d = density * c * pool * max(0.3, 1 + dry * tooth * 2.4) * 1.25
                    if let f = fn { d *= f(Double(x + x0), Double(y + y0)); if d <= 0 { continue } }
                    Rp[gi] *= Float(pow(col.r, d)); Gp[gi] *= Float(pow(col.g, d)); Bp[gi] *= Float(pow(col.b, d))
                }
            }
        }}}}
    }

    /// The painting stops short of the sheet's edge: an irregular border of bare paper. The edge is calm in some
    /// stretches and ragged in others, now and then torn back in a big bay; a few paper fibres carried pigment out
    /// past it, and the wash pooled darker, unevenly, where it dried against the dry paper.
    func paperBorder(seed: Int32) {
        let w = self.w, h = self.h, Sd = S
        let R0 = 260 * Sd
        let reach = 170 * Sd
        func th(_ x: Double, _ y: Double) -> Double {
            let low = fbm(x / (210 * Sd), y / (210 * Sd), seed, 3)
            let bay = smooth(0.66, 0.86, fbm(x / (620 * Sd) + 3.1, y / (620 * Sd) - 1.7, seed &+ 9, 2))
            let rough = smooth(0.35, 0.72, fbm(x / (320 * Sd), y / (320 * Sd), seed &+ 5, 2))
            let mid = fbm(x / (48 * Sd), y / (48 * Sd), seed &+ 7, 2) - 0.5
            let hi = fbm(x / (13 * Sd), y / (13 * Sd), seed &+ 3, 2) - 0.5
            return (14 + 28 * smooth(0.25, 0.8, low) + 58 * bay + (3 + 24 * rough) * mid + (1 + 9 * rough) * hi) * Sd
        }
        func dist(_ x: Double, _ y: Double) -> Double {
            let ex = min(x, Double(w - 1) - x), ey = min(y, Double(h - 1) - y)
            if ex < R0 && ey < R0 { return R0 - hypot(R0 - ex, R0 - ey) }
            return min(ex, ey)
        }
        // fibres: short curling hairs that start inside the wash and run out across the bare edge
        let fib = mask(0, 0, w, h) { c in
            for i in 0..<18 {
                let u = hash2(Int32(i), 1, seed), side = Int(hash2(Int32(i), 2, seed) * 4) % 4
                let len = (18 + 30 * hash2(Int32(i), 3, seed)) * Sd
                var px: Double, py: Double, nx: Double, ny: Double
                switch side {
                case 0: px = Double(w) * (0.15 + 0.7 * u); py = 0; nx = 0; ny = 1
                case 1: px = Double(w - 1); py = Double(h) * (0.15 + 0.7 * u); nx = -1; ny = 0
                case 2: px = Double(w) * (0.15 + 0.7 * u); py = Double(h - 1); nx = 0; ny = -1
                default: px = 0; py = Double(h) * (0.15 + 0.7 * u); nx = 1; ny = 0
                }
                let t0 = th(px + nx * 40 * Sd, py + ny * 40 * Sd)
                let a = P(CGFloat(px + nx * (t0 + 5 * Sd)), CGFloat(py + ny * (t0 + 5 * Sd)))
                let bend = (hash2(Int32(i), 4, seed) - 0.5) * 2 * len * 0.7
                let tx = -ny, ty = nx
                let m = P(CGFloat(px + nx * (t0 - len * 0.4) + tx * bend * 0.6), CGFloat(py + ny * (t0 - len * 0.4) + ty * bend * 0.6))
                let e = P(CGFloat(px + nx * (t0 - len) + tx * bend), CGFloat(py + ny * (t0 - len) + ty * bend))
                c.addPath(brush(cubic(a, m, m, e, 16), CGFloat(1.6 * Sd), t0: 0.05, t1: 0.7, minW: 0.2, seed: Int32(i), vary: 0.5))
            }
            c.fillPath()
        }
        R.withUnsafeMutableBufferPointer { Rp in G.withUnsafeMutableBufferPointer { Gp in B.withUnsafeMutableBufferPointer { Bp in
            DispatchQueue.concurrentPerform(iterations: h) { y in
                for x in 0..<w {
                    let ex = Double(min(x, w - 1 - x)), ey = Double(min(y, h - 1 - y))
                    if ex > reach && ey > reach && (ex > R0 || ey > R0) { continue }
                    let xd = Double(x), yd = Double(y)
                    let d = dist(xd, yd)
                    let tk = th(xd, yd)
                    var t = smooth(tk - 1.2, tk + 1.2, d)
                    let i = y * w + x
                    if t >= 1 {
                        // the tide line: pooled pigment right at the edge, its strength wandering along the edge, and a
                        // broader, fainter darkening just inside it
                        let rt = (d - tk) / (4 * Sd), rt2 = (d - tk) / (16 * Sd)
                        let pool = 0.45 + 0.75 * fbm(xd / (80 * Sd), yd / (80 * Sd), seed &+ 11, 2)
                        let rim = Float(0.85 * pool * exp(-rt * rt) + 0.22 * exp(-rt2 * rt2))
                        if rim > 0.01 {
                            Rp[i] *= pow(Rp[i] / Float(PAPER.r), rim)
                            Gp[i] *= pow(Gp[i] / Float(PAPER.g), rim)
                            Bp[i] *= pow(Bp[i] / Float(PAPER.b), rim)
                        }
                        continue
                    }
                    t = max(t, 0.8 * Double(fib[i]))
                    let k = Float(t)
                    Rp[i] = Float(PAPER.r) + (Rp[i] - Float(PAPER.r)) * k
                    Gp[i] = Float(PAPER.g) + (Gp[i] - Float(PAPER.g)) * k
                    Bp[i] = Float(PAPER.b) + (Bp[i] - Float(PAPER.b)) * k
                }
            }
        }}}
    }

    func finish(_ path: String, quality: Double) {
        var px = [UInt8](repeating: 255, count: w * h * 4)
        let w = self.w, h = self.h
        px.withUnsafeMutableBufferPointer { o in
            DispatchQueue.concurrentPerform(iterations: h) { y in
                for x in 0..<w {
                    let i = y * w + x
                    // paper tooth catches the key light from the upper left
                    let pl = (paper[max(0, i - w - 1)] - paper[i]) * 0.05
                    let k: Float = 1 + (paper[i] - 0.5) * 0.035 + pl
                    // gentle fall-off like light on a sheet on a desk
                    let ux = Double(x) / Double(w) - 0.45, uy = Double(y) / Double(h) - 0.4
                    let vig = Float(1 - 0.05 * smooth(0.2, 0.8, (ux * ux + uy * uy * 1.3)))
                    func q(_ v: Float) -> UInt8 {
                        let c = max(0, min(1, v * k * vig))
                        return UInt8(c * 255 + 0.5)
                    }
                    o[i * 4] = q(R[i]); o[i * 4 + 1] = q(G[i]); o[i * 4 + 2] = q(B[i]); o[i * 4 + 3] = 255
                }
            }
        }
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let provider = CGDataProvider(data: Data(px) as CFData)!
        let img = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: cs,
                          bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                          provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        let url = URL(fileURLWithPath: path)
        let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, img, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        CGImageDestinationFinalize(dest)
    }
}

// MARK: - Scene description

enum Kind { case tulip, bell, daffodil, aster }
func colour(_ k: Kind) -> RGB { switch k { case .tulip: return RED; case .bell: return BLUE; case .daffodil: return YELLOW; case .aster: return VIOLET } }

/// One flower per column: its column is when it sings, its height is its pitch.
struct Plant { var col: Int; var level: Int; var kind: Kind }

struct Layout {
    let W: CGFloat, H: CGFloat
    let phone: Bool
    let cols: [CGFloat]
    let levels: [CGFloat]           // y of each pitch rung; index 0 = lowest pitch
    let playCol: Int
    let plants: [Plant]
    let emptyCol: Int
    let ui: CGFloat                 // button radius
    let padX: CGFloat, padTop: CGFloat, padBottom: CGFloat   // safe-area margins
    let sun: CGPoint
    let clouds: [(CGPoint, CGFloat)]
    let crestBase: Double           // where the hill's crest sits, as a share of the height
    func crest(_ x: CGFloat) -> CGFloat {
        let u = Double(x / W)
        let hill = crestBase + 0.10 * pow((u - 0.54) / 0.6, 2) + 0.010 * sin(u * 9.0 + 0.7)
        return H * CGFloat(hill)
    }
    func plant(at col: Int) -> Plant? { plants.first { $0.col == col } }
}

func S(_ p: Painter) -> CGFloat { CGFloat(p.S) }

// MARK: - Sky

func cloudPath(_ c: CGPoint, _ r: CGFloat, seed: Int32) -> CGPath {
    let m = CGMutablePath()
    let bumps: [(CGFloat, CGFloat, CGFloat)] = [(-1.9, 0.2, 0.85), (-0.9, -0.3, 1.2), (0.25, -0.5, 1.45), (1.35, -0.15, 1.1), (2.2, 0.2, 0.8)]
    for (i, (bx, by, br)) in bumps.enumerated() {
        let j = CGFloat(hash2(seed, Int32(i), 3) - 0.5)
        m.addPath(blob(P(c.x + (bx + j * 0.3) * r, c.y + by * r), br * r * (1 + j * 0.2), br * r * 0.9, wob: 0.14, seed: seed &+ Int32(i)))
    }
    m.addPath(blob(P(c.x + 0.15 * r, c.y + 0.25 * r), 2.4 * r, 0.55 * r, wob: 0.08, seed: seed &+ 9))
    return m
}

func paintSky(_ p: Painter, _ L: Layout) {
    let W = L.W, H = L.H, s = S(p)
    let Hd = Double(H)
    let cloudR: CGFloat = 64 * s * (L.phone ? 1.15 : 1)
    let sunR: CGFloat = 70 * s * (L.phone ? 1.05 : 1)
    // 1. warm underwash near the horizon, wet-in-wet
    p.wash(CGRect(x: 0, y: 0, width: W, height: H * 0.8),
           Wash(pig: PEACH, pig2: RGB(1.0, 0.92, 0.84), mixScale: 400, density: 0.5, edge: 0, wobble: 0, gran: 0.1,
                bloom: 0.3, bloomScale: 300, shade: 0, seed: 3,
                densityFn: { _, y in smooth(Hd * 0.1, Hd * 0.55, y) * (1 - smooth(Hd * 0.64, Hd * 0.76, y)) })) { c in
        c.fill(CGRect(x: 0, y: 0, width: W, height: H * 0.8))
    }
    // 2. one graded blue wash over the whole sky, wet: ultramarine at the top, cerulean lower, fading to nothing
    //    at the horizon; a few back-runs. Nothing is masked out, so nothing has a cut edge.
    //    The wet front is never level: it sags and climbs across the sheet, and where wetter water crept back into
    //    the drying blue it left cauliflower back-runs with hard, darker rims.
    let Wd = Double(W), sd0 = Double(s)
    p.wash(CGRect(x: 0, y: 0, width: W, height: H * 0.72),
           Wash(pig: CERULEAN, density: 0.62, edge: 1.0, edgeR: 7, soft: 0, wobble: 7, wobbleScale: 34,
                gran: 0.7, bloom: 0.5, bloomScale: 380 * sd0, backrun: 0.6, backrunScale: 300 * sd0, shade: 0, seed: 7, sparkle: 0.2,
                densityFn: { x, y in
                    let yw = y + (fbm(x / (420 * sd0), y / (300 * sd0), 8, 3) - 0.5) * Hd * 0.2
                    let t = 1 - smooth(0, Hd * 0.58, yw)
                    return (0.10 + 0.85 * t * t) * (1 - smooth(Hd * 0.46, Hd * 0.64, yw))
                },
                pigFn: { x, y in ULTRA.mix(CERULEAN, smooth(Hd * 0.02, Hd * 0.42, y + (fbm(x / 500, y / 500, 9, 2) - 0.5) * Hd * 0.25)) })) { c in
        c.fill(CGRect(x: 0, y: 0, width: W, height: H * 0.72))
    }
    // 2b. ultramarine dropped into the wet blue in a few places: it pools and granulates heavily where it settled,
    //     with soft wet-in-wet margins and a back-run or two of its own
    p.wash(CGRect(x: 0, y: 0, width: W, height: H * 0.5),
           Wash(pig: ULTRA, pig2: RGB(0.60, 0.58, 0.88), mixScale: 260, density: 0.42, edge: 0, wobble: 0, gran: 1.4, bloom: 0.3, bloomScale: 120,
                backrun: 0.7, backrunScale: 170 * sd0, shade: 0, seed: 15, sparkle: 0.25,
                densityFn: { x, y in
                    let pz = smooth(0.48, 0.74, fbm(x / (300 * sd0), y / (210 * sd0), 16, 3))
                    return pz * (1 - smooth(Hd * 0.04, Hd * 0.36, y)) * (0.7 + 0.3 * x / Wd)
                })) { c in c.fill(CGRect(x: 0, y: 0, width: W, height: H * 0.5)) }
    // 3. clouds: reserved paper. The brush went round them, so they are the bare sheet; the blue dried against their
    //    tops in a hard, darker tide line, and their undersides were touched wet so the edge melts there. A faint
    //    grey-violet was dropped into each belly and bloomed.
    for (i, (cc, k)) in L.clouds.enumerated() {
        let r = cloudR * k
        let sd = 40 + Int32(i)
        let cyd = Double(cc.y), rd = Double(r)
        let shape = cloudPath(cc, r * 0.92, seed: sd)
        p.lift(shape, 1.0, soft: 1, fn: { _, y in 1 - smooth(cyd + 0.1 * rd, cyd + 0.6 * rd, y) })
        p.lift(shape, 1.0, soft: max(2, Int(r * 0.2)), fn: { _, y in smooth(cyd - 0.1 * rd, cyd + 0.35 * rd, y) })
        // the tide line: blue that pooled where the wash met the dry paper, only along the top
        for (wdt, dn) in [(CGFloat(16), 0.16), (CGFloat(6), 0.34)] {
            p.wash(shape.boundingBoxOfPath.insetBy(dx: -24 * s, dy: -24 * s),
                   Wash(pig: ULTRA, density: dn, edge: 0, wobble: 0, gran: 0.9, bloom: 0.45, bloomScale: 24 * sd0, shade: 0,
                        seed: sd &+ 7, sparkle: 0,
                        densityFn: { _, y in 1 - smooth(cyd - 0.25 * rd, cyd + 0.3 * rd, y) })) { c in
                c.addPath(shape); c.setLineWidth(wdt * s); c.strokePath()
                c.setFillColor(gray: 0, alpha: 1); c.addPath(shape); c.fillPath()
            }
        }
        p.washPath(cloudPath(P(cc.x + 0.06 * r, cc.y + 0.14 * r), r * 0.74, seed: sd),
                   Wash(pig: RGB(0.80, 0.78, 0.93), pig2: RGB(0.88, 0.83, 0.92), mixScale: 50, density: 0.34, edge: 0.9, edgeR: 4, soft: Double(r) * 0.05,
                        wobble: 6, wobbleScale: 22, gran: 0.5, bloom: 0.3, bloomScale: 40, backrun: 0.8, backrunScale: rd * 0.4, shade: 0,
                        seed: 200 + Int32(i), sparkle: 0,
                        densityFn: { _, y in smooth(cyd + 0.02 * rd, cyd + 0.42 * rd, y) }))
    }
    // 4. sun: lemon dropped into the wet blue round it. It crept out in fingers and dried with a hard, darker edge
    //    against the sky; the orange sun went into it while it was still wet.
    let sx = Double(L.sun.x), sy = Double(L.sun.y), sr = Double(sunR)
    let haloPts: [CGPoint] = (0...140).map { i in
        let a = Double(i) / 140 * 2 * .pi
        let k = 1 + 0.16 * (vnoise(cos(a) * 1.6 + 3, sin(a) * 1.6 + 3, 32) - 0.5) * 2 + 0.07 * (vnoise(cos(a) * 5 + 9, sin(a) * 5 + 9, 34) - 0.5) * 2
        return P(L.sun.x + CGFloat(cos(a) * sr * 1.85 * k), L.sun.y + CGFloat(sin(a) * sr * 1.78 * k))
    }
    let halo = poly(haloPts)
    p.lift(halo, 0.75, soft: 2)
    p.washPath(halo, Wash(pig: RGB(1.0, 0.86, 0.40), pig2: RGB(1.0, 0.78, 0.46), mixScale: 45, density: 0.72, edge: 2.4, edgeR: 5, wobble: 3, wobbleScale: 14,
                          gran: 0.15, bloom: 0.35, bloomScale: 50, backrun: 0.7, backrunScale: 70 * sd0, shade: 0, seed: 10, sparkle: 0.2,
                          densityFn: { x, y in
                              let d = hypot(x - sx, y - sy) / sr
                              return 0.5 + 0.5 * exp(-pow(max(0, d - 0.9) / 0.6, 2))
                          }))
    // the sun: lemon and a little gold dropped in wet, soft-edged where it bled into the glow, darker where it dried
    p.washPath(blob(L.sun, sunR, sunR, wob: 0.1, seed: 33),
               Wash(pig: RGB(1.0, 0.88, 0.50), pig2: RGB(1.0, 0.78, 0.44), mixScale: 70, density: 0.8,
                    edge: 1.0, edgeR: 6, soft: Double(sunR) * 0.12, wobble: 5, wobbleScale: 18, gran: 0.08, bloom: 0.25, bloomScale: 70,
                    backrun: 0, shade: 0.2, seed: 9, sparkle: 0.15))
    p.ink(CGRect(x: L.sun.x - sunR * 2, y: L.sun.y - sunR * 2, width: sunR * 4, height: sunR * 4), col: RGB(0.62, 0.36, 0.20), density: 0.6) { c in
        c.addPath(loose(ellipsePts(L.sun, sunR * 1.04, sunR * 1.02, a0: 2.2, a1: 2.2 + 2 * .pi * 0.9, n: 80, wob: 0.1, seed: 35),
                        4.6 * s, seed: 36, keep: 0.75, off: 4 * s))
        c.fillPath()
    }
    // 5. two birds, a flick of the pen each
    for (i, b) in [P(W * 0.715, H * 0.215), P(W * 0.745, H * 0.19)].enumerated() {
        let k = (i == 0 ? 20 : 15) * s
        p.ink(density: 0.7) { c in
            c.addPath(pen(cubic(P(b.x - k, b.y), P(b.x - k * 0.6, b.y - k * 0.6), P(b.x - k * 0.2, b.y - k * 0.4), P(b.x, b.y), 16), 4.5 * s, t0: 0.6, t1: 0.1, seed: 3))
            c.addPath(pen(cubic(P(b.x, b.y), P(b.x + k * 0.2, b.y - k * 0.5), P(b.x + k * 0.7, b.y - k * 0.6), P(b.x + k * 1.1, b.y - k * 0.1), 16), 4.5 * s, t0: 0.1, t1: 0.6, seed: 4))
            c.fillPath()
        }
    }
}

// MARK: - Distance and hill

func ridgeY(_ L: Layout, _ x: CGFloat, base: CGFloat, amp: CGFloat, f: Double, ph: Double, s: Int32) -> CGFloat {
    let u = Double(x / L.W)
    return base - amp * CGFloat(0.5 + 0.5 * sin(u * f + ph)) - amp * 0.35 * CGFloat(fbm(u * 6, 0.3, s, 3))
}

/// The distant hills sit low, below the lowest line of the stave, so the stave reads as music and not as scenery.
func farRidgeY(_ L: Layout, _ x: CGFloat) -> CGFloat {
    ridgeY(L, x, base: L.H * (L.phone ? 0.632 : 0.676), amp: L.H * (L.phone ? 0.035 : 0.045), f: 5.0, ph: 2.2, s: 1)
}
func nearRidgeY(_ L: Layout, _ x: CGFloat) -> CGFloat {
    ridgeY(L, x, base: L.H * (L.phone ? 0.674 : 0.722), amp: L.H * (L.phone ? 0.04 : 0.05), f: 3.6, ph: 0.4, s: 2)
}

func paintDistance(_ p: Painter, _ L: Layout) {
    let W = L.W, H = L.H, s = S(p)
    let Hd = Double(H)
    func ridgePts(_ f: (Layout, CGFloat) -> CGFloat) -> [CGPoint] {
        (0...480).map { i in let x = (W + 80) * CGFloat(i) / 480 - 40; return P(x, f(L, x)) }
    }
    func ridge(_ pts: [CGPoint]) -> CGPath { poly([P(-40, H + 40)] + pts + [P(W + 40, H + 40)]) }
    let far = ridgePts(farRidgeY)
    let near = ridgePts(nearRidgeY)
    // far hills: atmosphere has eaten them - very pale, cool lavender-blue, granulating, almost no contrast.
    // They run right out under the deckle edge on both sides.
    p.washPath(ridge(far),
               Wash(pig: RGB(0.84, 0.86, 0.98), pig2: RGB(0.90, 0.88, 0.98), mixScale: 300, density: 0.42, edge: 0.8, edgeR: 6, soft: 2, wobble: 4,
                    wobbleScale: 30, gran: 1.4, bloom: 0.25, bloomScale: 200, backrun: 0, shade: 0, seed: 21,
                    densityFn: { x, y in
                        let top = Double(farRidgeY(L, CGFloat(x)))
                        return 1 - 0.7 * smooth(top + Hd * 0.01, top + Hd * 0.09, y)
                    }))
    p.ink(CGRect(x: 0, y: H * 0.5, width: W, height: H * 0.3), col: INDIGO, density: 0.16, dry: 0.9) { c in
        c.addPath(loose(far.map { P($0.x, $0.y + 2 * s) }, 2.4 * s, seed: 501, keep: 0.4, off: 4 * s)); c.fillPath()
    }
    // nearer hills: a cool blue-green, lighter than the meadow in front, with a second glaze dropped along the ridge
    // while wet so the band has a lit top edge and a soft lower edge that melts into the haze
    p.washPath(ridge(near),
               Wash(pig: RGB(0.78, 0.87, 0.86), pig2: RGB(0.84, 0.88, 0.84), mixScale: 260, density: 0.6, edge: 1.4, edgeR: 6, wobble: 4,
                    wobbleScale: 30, gran: 1.1, bloom: 0.3, bloomScale: 180, backrun: 0.05, backrunScale: 220, shade: 0, seed: 22,
                    densityFn: { x, y in
                        let top = Double(nearRidgeY(L, CGFloat(x)))
                        return 1 - 0.6 * smooth(top + Hd * 0.02, top + Hd * 0.1, y)
                    }))
    p.washPath(ridge(near.map { P($0.x, $0.y + 12 * s) }),
               Wash(pig: RGB(0.66, 0.78, 0.80), pig2: RGB(0.70, 0.74, 0.86), mixScale: 200, density: 0.42, edge: 0.4, edgeR: 5, soft: 6, wobble: 10,
                    wobbleScale: 40, gran: 1.3, bloom: 0.4, bloomScale: 120, backrun: 0, backrunScale: 160, shade: 0, seed: 23,
                    densityFn: { x, y in
                        let top = Double(nearRidgeY(L, CGFloat(x)))
                        return (1 - smooth(top + 16, top + Hd * 0.05, y)) * (0.55 + 0.45 * fbm(x / 300, 0.5, 24, 2))
                    }))
    p.ink(CGRect(x: 0, y: H * 0.5, width: W, height: H * 0.35), col: INDIGO, density: 0.26, dry: 0.8) { c in
        c.addPath(loose(near.map { P($0.x, $0.y + 1 * s) }, 3.0 * s, seed: 502, keep: 0.5, off: 5 * s)); c.fillPath()
    }
}

func paintHill(_ p: Painter, _ L: Layout) {
    let W = L.W, H = L.H, s = S(p)
    let Hd = Double(H), Wd = Double(W)
    var crestPts: [CGPoint] = []
    for i in 0...480 { let x = W * CGFloat(i) / 480; crestPts.append(P(x, L.crest(x))) }
    let hill = poly([P(-30, H + 30)] + crestPts + [P(W + 30, H + 30)])
    // light underwash: lemony leaf green and ochre wet-in-wet
    p.washPath(hill, Wash(pig: LEAFLIGHT, pig2: RGB(0.97, 0.90, 0.60), mixScale: 260, density: 0.8, edge: 1.2, edgeR: 8,
                          wobble: 4, gran: 0.3, bloom: 0.25, bloomScale: 220, backrun: 0.08, backrunScale: 300, shade: 0, seed: 51))
    // warm sap green body: deepens down and to the right, leaves a lit crest
    p.washPath(hill, Wash(pig: SAP, pig2: RGB(0.58, 0.76, 0.44), mixScale: 340, density: 0.7, edge: 0, wobble: 0,
                          gran: 0.4, bloom: 0.3, bloomScale: 260, backrun: 0.06, backrunScale: 300, shade: 0, seed: 52,
                          densityFn: { x, y in
                              let top = Double(L.crest(CGFloat(x)))
                              let dn = smooth(top + 20, top + Hd * 0.2, y)
                              return dn * (0.6 + 0.4 * x / Wd)
                          }))
    // the foreground: a deeper, cooler green dropped in wet from the bottom edge, its top a soft, wandering tide line,
    // so the near ground is clearly darker than the lit crest and the eye is pushed up into the garden
    p.washPath(hill, Wash(pig: RGB(0.46, 0.60, 0.30), pig2: RGB(0.58, 0.54, 0.30), mixScale: 260, density: 1.3, edge: 0, wobble: 0,
                          gran: 0.6, bloom: 0.35, bloomScale: 160, backrun: 0.12, backrunScale: 220, shade: 0, seed: 53,
                          densityFn: { x, y in
                              let tide = Hd * ((L.phone ? 0.70 : 0.76) + 0.05 * (fbm(x / 260, 3.3, 54, 3) - 0.5) * 2)
                              return smooth(tide, Hd * 0.97, y) * (0.85 + 0.25 * x / Wd)
                          }))
    // a warm earthy glaze along the very front, so the near ground is the darkest, warmest value in the scene
    p.washPath(hill, Wash(pig: RGB(0.70, 0.60, 0.40), pig2: RGB(0.60, 0.62, 0.38), mixScale: 200, density: 0.55, edge: 0, wobble: 0,
                          gran: 0.7, bloom: 0.4, bloomScale: 140, backrun: 0.2, backrunScale: 180, shade: 0, seed: 55,
                          densityFn: { x, y in
                              let tide = Hd * (0.86 + 0.04 * (fbm(x / 200, 5.1, 56, 3) - 0.5) * 2)
                              return smooth(tide, Hd * 1.0, y)
                          }))
    // pen: the crest drawn loosely, in runs, lifting off often
    p.ink(CGRect(x: 0, y: H * 0.5, width: W, height: H * 0.5), density: 0.5, dry: 0.7) { c in
        c.addPath(loose(crestPts.map { P($0.x, $0.y + 2 * s) }, 3.4 * s, seed: 510, keep: 0.6, off: 2.5 * s))
        c.fillPath()
    }
}

var lanePath: CGPath? = nil

/// A worn lane up the hill that leads the eye to the empty planting spot.
func paintLane(_ p: Painter, _ L: Layout) {
    let s = S(p)
    let ex = L.cols[L.emptyCol]
    let end = P(ex, L.crest(ex) + 40 * s)
    let mid = cubic(P(L.W * (L.phone ? 0.56 : 0.54), L.H * 1.06), P(L.W * 0.6, L.H * 0.9), P(ex + L.W * 0.07, L.H * 0.86), end, 60)
    func edges(_ k: CGFloat) -> ([CGPoint], [CGPoint]) {
        var left: [CGPoint] = [], right: [CGPoint] = []
        for (i, c) in mid.enumerated() {
            let t = CGFloat(i) / CGFloat(mid.count - 1)
            let a = mid[max(0, i - 1)], b = mid[min(mid.count - 1, i + 1)]
            var nx = -(b.y - a.y), ny = b.x - a.x; let nl = max(hypot(nx, ny), 0.001); nx /= nl; ny /= nl
            let hw = k * (L.W * 0.062 * pow(1 - t, 1.3) + 16 * s) * CGFloat(0.85 + 0.3 * n1(Double(t) * 14, 5))
            left.append(P(c.x + nx * hw, c.y + ny * hw)); right.append(P(c.x - nx * hw, c.y - ny * hw))
        }
        return (left, right)
    }
    let (left, right) = edges(1)
    let lane = poly(left + right.reversed())
    let (il, ir) = edges(0.8)
    lanePath = lane
    let Hd = Double(L.H)
    // the lane runs all the way down and out under the deckle edge, a little thinner where the meadow is darkest
    let fade: (Double, Double) -> Double = { _, y in 1 - 0.25 * smooth(Hd * 0.82, Hd * 0.98, y) }
    // scrub the green back inside the lane (never past it), then a warm sandy wash that runs past the scrubbed edge
    p.lift(poly(il + ir.reversed()), 0.7, soft: 6, fn: { _, y in 1 - 0.2 * smooth(Hd * 0.8, Hd * 0.98, y) })
    p.washPath(lane, Wash(pig: RGB(0.99, 0.90, 0.72), pig2: RGB(0.97, 0.84, 0.70), mixScale: 120, density: 0.7, edge: 1.0, edgeR: 8, wobble: 10, wobbleScale: 36,
                          gran: 0.8, bloom: 0.4, bloomScale: 80, backrun: 0.5, backrunScale: 110, shade: 0, seed: 77,
                          densityFn: { x, y in fade(x, y) }))
    // stepping stones from the front edge up to the hole, shrinking as the lane climbs away: each its own size,
    // shape, tilt and colour
    let stoneCols = [RGB(0.84, 0.82, 0.90), RGB(0.90, 0.84, 0.76), RGB(0.80, 0.86, 0.88), RGB(0.88, 0.82, 0.84), RGB(0.86, 0.86, 0.80)]
    for (k, t) in [0.2, 0.34, 0.47, 0.6, 0.72, 0.84].enumerated() {
        let i = Int(t * Double(mid.count - 1)), c = mid[i]
        if c.y > L.H - 70 * s { continue }
        let v = CGFloat(hash2(Int32(k), 1, 95)), v2 = CGFloat(hash2(Int32(k), 2, 95))
        let sz = (pow(1 - CGFloat(t), 1.4) * L.W * 0.03 + 9 * s) * (0.8 + 0.4 * v)
        let off = CGFloat(k % 2 == 0 ? -0.35 : 0.3) * sz + (v2 - 0.5) * 10 * s
        let ctr = P(c.x + off, c.y)
        let st = blob(ctr, sz, sz * (0.34 + 0.2 * v2), wob: 0.25, rot: (v - 0.5) * 0.5, seed: 90 + Int32(k))
        p.washPath(st, Wash(pig: stoneCols[k % 5], pig2: stoneCols[(k + 2) % 5], mixScale: 14, density: 0.8, edge: 1.4, edgeR: 3, wobble: 2, wobbleScale: 10,
                            gran: 1.0, bloom: 0.3, bloomScale: 16, shade: 1.0, seed: 90 + Int32(k)))
        if k % 2 == 0 {
            p.ink(st.boundingBoxOfPath.insetBy(dx: -12, dy: -12), density: 0.45) { cx in
                cx.addPath(pen(ellipsePts(ctr, sz, sz * (0.34 + 0.2 * v2), rot: (v - 0.5) * 0.5, a0: 0.3, a1: 2.2, n: 16, wob: 0.15, seed: Int32(k)), 2.6 * s, t0: 0.4, t1: 0.4, seed: Int32(k)))
                cx.fillPath()
            }
        }
    }
    // a few soft pen accents on the lane's edge, never a full outline
    p.ink(lane.boundingBoxOfPath.insetBy(dx: -20, dy: -20), density: 0.35, dry: 0.9) { cx in
        for (e, edge) in [left, right].enumerated() {
            for (j, t) in [0.3, 0.55, 0.8].enumerated() where (j + e) % 2 == 0 {
                let i = Int(t * Double(edge.count - 1))
                let seg = Array(edge[max(0, i - 4)..<min(edge.count, i + 4)])
                cx.addPath(pen(seg, (3.5 - 2 * CGFloat(t)) * s, t0: 0.4, t1: 0.4, seed: Int32(i), breaks: false))
            }
        }
        cx.fillPath()
    }
}

/// One hand-ruled line per pitch: a blue-grey wash stroke with an indigo pen line wandering along it, both
/// wobbling the way a line drawn freehand across a big sheet does, fading out at the sides. Strong enough to
/// read over the green hills too, so "higher = higher note" is there to see.
func staveY(_ L: Layout, _ i: Int, _ x: CGFloat, _ s: CGFloat) -> CGFloat {
    let y = L.levels[i]
    let slow = CGFloat(n1(Double(x) / (170 * Double(s)), Int32(i) &+ 50) - 0.5) * 16 * s
    let fast = CGFloat(n1(Double(x) / (38 * Double(s)), Int32(i) &+ 90) - 0.5) * 3 * s
    return y + slow + fast
}

/// Where the flowers stand (heads and stems), drawn once as a soft mask: the stave runs behind them, so its
/// wash and its pen line stop short of every flower instead of crossing it like a wire.
var flowerMask: [Float] = []
var flowerMaskW = 0

func behindFlowers(_ x: Double, _ y: Double) -> Double {
    let xi = Int(x), yi = Int(y)
    guard flowerMaskW > 0, xi >= 0, yi >= 0, xi < flowerMaskW, yi * flowerMaskW + xi < flowerMask.count else { return 1 }
    return 1 - Double(flowerMask[yi * flowerMaskW + xi])
}

/// The far hills' skyline: the stave is a sky thing, so it thins away to a ghost once it passes behind the hills.
func horizonY(_ L: Layout, _ x: CGFloat) -> CGFloat { farRidgeY(L, x) }

func paintStave(_ p: Painter, _ L: Layout) {
    let s = S(p)
    let xa = L.cols.first! - (L.cols[1] - L.cols[0]) * 0.7, xb = L.cols.last! + (L.cols[1] - L.cols[0]) * 0.7
    let sd = Double(s)
    let sky: (Double, Double) -> Double = { x, y in
        let hy = Double(horizonY(L, CGFloat(x)))
        return (1 - 0.85 * smooth(hy - 6 * sd, hy + 50 * sd, y)) * behindFlowers(x, y)
    }
    for i in 0..<L.levels.count {
        let pts: [CGPoint] = (0...90).map { k in
            let x = xa + (xb - xa) * CGFloat(k) / 90
            return P(x, staveY(L, i, x, s))
        }
        let xad = Double(xa), xbd = Double(xb), span = Double(xb - xa)
        let sideFade: (Double, Double) -> Double = { x, y in
            smooth(xad, xad + span * 0.12, x) * (1 - smooth(xbd - span * 0.12, xbd, x)) * sky(x, y)
        }
        p.washPath(brush(pts, 11 * s, t0: 0.08, t1: 0.08, minW: 0.2, seed: Int32(i) &+ 70, vary: 0.8, wave: 120),
                   Wash(pig: RGB(0.70, 0.76, 0.95), density: 0.42, edge: 0.8, edgeR: 3, wobble: 1.5, wobbleScale: 14, gran: 0.6,
                        bloom: 0.5, bloomScale: 90, shade: 0, seed: 300 + Int32(i), densityFn: sideFade))
        let inner = pts.filter { $0.x > xa + (xb - xa) * 0.08 && $0.x < xb - (xb - xa) * 0.05 }
        p.ink(CGRect(x: xa - 20, y: L.levels[i] - 40 * s, width: xb - xa + 40, height: 80 * s), col: INDIGO, density: 0.38, dry: 0.8, shift: false,
              fn: sky) { c in
            c.addPath(loose(inner.map { P($0.x, $0.y + 1.5 * s) }, 2.6 * s, seed: 700 + Int32(i), keep: 0.82, off: 1.5 * s)); c.fillPath()
        }
    }
}

/// Where a flower head sits on its line: a soft wet halo of its own colour on the line, so each note is
/// clearly "on" a rung of the stave.
func paintNoteSeat(_ p: Painter, _ L: Layout, _ c: CGPoint, level: Int, _ col: RGB, seed: Int32) {
    let s = S(p) * FS
    let cy = staveY(L, level, c.x, S(p))
    let cx = Double(c.x), cyd = Double(cy), rx = Double(78 * s), ry = Double(30 * s)
    p.wash(CGRect(x: c.x - 90 * s, y: cy - 40 * s, width: 180 * s, height: 80 * s),
           Wash(pig: col.mix(PAPER, 0.15), density: 0.5, edge: 0, wobble: 0, gran: 0.4, bloom: 0.4, bloomScale: 20, shade: 0, seed: seed,
                densityFn: { x, y in
                    let d = pow((x - cx) / rx, 2) + pow((y - cyd) / ry, 2)
                    return exp(-d * 2.2) * (0.8 + 0.4 * fbm(x / 16, y / 16, seed, 2))
                })) { cc in cc.fill(CGRect(x: c.x - 90 * s, y: cy - 40 * s, width: 180 * s, height: 80 * s)) }
}

// MARK: - Flowers

/// A living stem is never a ruler line: it bows one way, then the other, and the bluebell's arches over
/// in one long curve and lets the bell hang from the end of it.
func stemPoints(_ base: CGPoint, _ head: CGPoint, crook: Bool, seed: Int32, s: CGFloat) -> [CGPoint] {
    let ht = base.y - head.y
    let bow = (CGFloat(hash2(seed, 3, 3)) > 0.5 ? 1 : -1) * (6 + 30 * CGFloat(hash2(seed, 3, 4))) * s
    let lean = (CGFloat(hash2(seed, 3, 5)) - 0.5) * 0.8          // some bow once, some S-bend
    return crook
        ? catmull([base, P(base.x - bow * 0.3 - 8 * s, base.y - ht * 0.42), P(head.x - 60 * s, head.y + 4 * s),
                   P(head.x - 50 * s, head.y - 46 * s), P(head.x - 20 * s, head.y - 66 * s), P(head.x + 2 * s, head.y - 40 * s), head], 10)
        : catmull([base, P(base.x + bow * 0.6, base.y - ht * 0.3), P(head.x - bow * (0.8 + lean), base.y - ht * 0.68), head], 12)
}

func paintStemAndLeaves(_ p: Painter, _ L: Layout, _ base: CGPoint, _ head: CGPoint, crook: Bool, seed: Int32) {
    let s = S(p) * FS
    let ht = base.y - head.y
    let stem = stemPoints(base, head, crook: crook, seed: seed, s: s)
    // a whole box of greens, warm to cool: each plant gets its own and its leaves stray either side of it
    let greens = [RGB(0.72, 0.82, 0.30), RGB(0.60, 0.78, 0.36), RGB(0.66, 0.70, 0.34), RGB(0.48, 0.70, 0.50),
                  RGB(0.40, 0.64, 0.62), RGB(0.44, 0.60, 0.40)]
    let gv = Int(hash2(seed, 21, 3) * 6) % 6
    let strap = hash2(seed, 22, 3) > 0.55          // long strap leaves that curl, or short broad ones
    let bleeds = hash2(seed, 23, 3) > 0.45         // the stem was still wet when the ground went in
    // its shadow on the hill: the sun is upper left, so it falls to the right and a little forward, longer for a
    // taller plant; a cool violet that granulates over the green and softens as it runs out
    let sl = (90 + ht * 0.42) * CGFloat(0.9 + 0.2 * hash2(seed, 31, 3))
    let ang: CGFloat = 0.16
    let tipS = P(base.x + cos(ang) * sl, base.y + 4 * s + sin(ang) * sl)
    let shPts = cubic(P(base.x - 4 * s, base.y + 1 * s), P(base.x + sl * 0.35, base.y + 6 * s),
                      P(base.x + sl * 0.7, tipS.y - 4 * s), tipS, 20)
    p.washPath(brush(shPts, 20 * s, t0: 0.05, t1: 0.75, minW: 0.15, seed: seed &+ 901, vary: 0.5, wStart: 0.7),
               Wash(pig: RGB(0.66, 0.66, 0.88), pig2: RGB(0.60, 0.68, 0.80), mixScale: 20, density: 0.62, edge: 0.9, edgeR: 3, soft: 3, wobble: 3,
                    wobbleScale: 10, gran: 0.9, bloom: 0.3, bloomScale: 20, shade: 0, seed: seed &+ 900,
                    densityFn: { x, _ in 1 - 0.75 * smooth(Double(base.x), Double(tipS.x), x) }))
    // leaves: one to four, each its own size, angle, curl and green; the colour spills past the pen line
    let nLeaves = crook ? 1 + (hash2(seed, 6, 6) > 0.5 ? 1 : 0) : 1 + Int(hash2(seed, 6, 6) * 3.99)
    for j in 0..<nLeaves {
        let v = CGFloat(hash2(seed, Int32(j), 7)), v2 = CGFloat(hash2(seed, Int32(j), 8)), v3 = CGFloat(hash2(seed, Int32(j), 10))
        let side: CGFloat = (j % 2 == 0) == (hash2(seed, 9, 9) > 0.5) ? 1 : -1
        let frac = crook ? 0.05 + 0.07 * Double(j) + 0.03 * Double(v)
                         : 0.12 + 0.62 * (Double(j) + 0.3 + 0.4 * Double(v)) / Double(nLeaves)
        let li = min(stem.count - 2, Int(frac * Double(stem.count - 1)))
        let lp = stem[li]
        let len = (strap ? 80 + 50 * v : 46 + 34 * v) * s * (j >= 2 ? 0.8 : 1)
        let ang = strap ? 0.25 + 0.9 * v2 : 0.45 + 0.6 * v2              // up from horizontal; straps lie lower
        let tip = P(lp.x + side * cos(ang) * len, lp.y - sin(ang) * len)
        let a = lp, b = tip
        let mid = P((a.x + b.x) / 2, (a.y + b.y) / 2)
        let nx = -(b.y - a.y) / len, ny = (b.x - a.x) / len
        let wv = (strap ? 8 + 6 * v2 : 15 + 12 * v2) * s
        let curl = (strap ? 0.9 + 0.8 * v3 : 0.4 * v3) * side       // how far the blade bows over
        let lc1 = P(mid.x + nx * wv * (1.5 + curl) * side, mid.y + ny * wv * (1.5 + curl) * side + (strap ? 10 * s * v3 : 0))
        let lc2 = P(mid.x - nx * wv * (0.9 - curl * 0.5) * side, mid.y - ny * wv * (0.9 - curl * 0.5) * side)
        let leaf = CGMutablePath()
        leaf.move(to: a)
        leaf.addQuadCurve(to: b, control: lc1)
        leaf.addQuadCurve(to: a, control: lc2)
        let g = greens[(gv + (j % 2 == 0 ? 0 : (v > 0.5 ? 1 : 5))) % 6]
        p.washPath(leaf, Wash(pig: g, pig2: g.mix(LEAFLIGHT, 0.5 + 0.3 * Double(v3)), mixScale: 30, density: 0.75 + 0.2 * Double(v2), edge: 1.4, edgeR: 4,
                              wobble: 3, wobbleScale: 14, gran: 0.5, bloom: 0.4, bloomScale: 30, backrun: v > 0.5 ? 0.6 : 0, backrunScale: 30,
                              shade: 0.6, seed: seed &+ Int32(20 + j)))
        // pen on one side of the leaf only, drawn a little inside the colour
        let ia = P(a.x + (b.x - a.x) * 0.08, a.y + (b.y - a.y) * 0.08)
        p.ink(leaf.boundingBoxOfPath.insetBy(dx: -10, dy: -10), density: 0.7) { c in
            let k1 = 0.66
            c.addPath(pen(cubic(ia, P(a.x + (lc1.x - a.x) * k1, a.y + (lc1.y - a.y) * k1),
                                P(b.x + (lc1.x - b.x) * k1, b.y + (lc1.y - b.y) * k1),
                                P(b.x - (b.x - a.x) * 0.04, b.y - (b.y - a.y) * 0.04), 22), 3.2 * s, t0: 0.5, t1: 0.25, seed: seed &+ Int32(j)))
            if v2 > 0.45 {
                c.addPath(pen(cubic(ia, P(a.x + (b.x - a.x) * 0.3, a.y + (b.y - a.y) * 0.3), P(a.x + (b.x - a.x) * 0.55, a.y + (b.y - a.y) * 0.5),
                                    P(a.x + (b.x - a.x) * 0.7, a.y + (b.y - a.y) * 0.68), 14), 1.8 * s, t0: 0.3, t1: 0.6, seed: seed &+ 40, breaks: false))
            }
            c.fillPath()
        }
    }
    // stem: one stroke of the brush from the flower down, thin under the head, swelling to the ground,
    // a fresh green at the top running into a cooler, darker green where the pigment pooled at the base
    let hy = Double(head.y - (crook ? 60 * s : 0)), by = Double(base.y)
    let g = greens[gv]
    let gTop = g.mix(LEAFLIGHT, 0.25 + 0.35 * hash2(seed, 24, 3)), gBase = g.mix(RGB(0.36, 0.56, 0.50), 0.3 + 0.4 * hash2(seed, 25, 3))
    let sw = (11 + 11 * CGFloat(hash2(seed, 4, 4))) * s
    // a transparent glaze laid in one wandering stroke: it narrows and swells as the brush turns, the paper
    // glows through its middle and the pigment collects at its edges and at every joint
    p.washPath(brush(stem.reversed(), sw, t0: 0.03, t1: 0.04, minW: 0.4, seed: seed, vary: 0.75,
                     wStart: 0.5, wave: 55),
               Wash(pig: g, mixScale: 30, density: 0.5, edge: 2.4, edgeR: 3, wobble: 1.6, wobbleScale: 16,
                    gran: 0.5, bloom: 0.5, bloomScale: 40, shade: 0, seed: seed &+ 13, sparkle: 0.5,
                    densityFn: { _, y in let t = smooth(hy, by, y); return 0.7 + 0.45 * t * t },
                    pigFn: { _, y in gTop.mix(gBase, smooth(hy, by, y)) }))
    let nodes = 1 + Int(hash2(seed, 26, 3) * 2.99)
    for j in 0..<nodes {
        let fr = j == 0 ? 0.0 : 0.15 + 0.6 * hash2(seed, 15 + Int32(j), 3)
        let q = stem[min(stem.count - 1, Int(fr * Double(stem.count - 1)))]
        let r = (j == 0 ? 10 : 6) * s * sw / (16 * s)
        p.washPath(blob(P(q.x + 1 * s, q.y - (j == 0 ? 6 : 0) * s), r, r * 1.4, wob: 0.35, seed: seed &+ 14 &+ Int32(j)),
                   Wash(pig: gBase, density: j == 0 ? 0.55 : 0.4, edge: 2.0, edgeR: 2, soft: 2, wobble: 2, gran: 0.5, bloom: 0.3, bloomScale: 10,
                        shade: 0, seed: seed &+ 14 &+ Int32(j), sparkle: 0))
    }
    // pen: a broken line that wanders across the stem, sometimes on the colour's edge, sometimes inside it,
    // sometimes off it, the way a quick nib never quite follows a wash
    let ib = CGRect(x: min(base.x, head.x) - 100 * s, y: head.y - 120 * s, width: abs(base.x - head.x) + 200 * s, height: base.y - head.y + 150 * s)
    p.ink(ib, density: 0.55) { c in
        let n = stem.count
        let ph = hash2(seed, 6, 5) * 6
        let wander = Array(stem[Int(Double(n) * 0.06)..<Int(Double(n) * 0.96)]).enumerated().map { (i, q) -> CGPoint in
            let t = Double(i) / Double(n)
            return P(q.x + CGFloat(sin(t * 7.5 + ph) * 9 + 3) * s, q.y)
        }
        c.addPath(loose(wander, 3.0 * s, seed: seed &+ 3, keep: 0.55, off: 3 * s))
        c.fillPath()
    }
    if bleeds {
        // the stem's green ran down into the damp meadow: a soft bloom with a cauliflower edge, no soil patch
        p.washPath(blob(P(base.x + 6 * s, base.y + 4 * s), 34 * s, 14 * s, wob: 0.3, seed: seed &+ 17),
                   Wash(pig: gBase, pig2: g, mixScale: 14, density: 0.6, edge: 1.6, edgeR: 3, soft: Double(5 * s), wobble: 5, wobbleScale: 10,
                        gran: 0.6, bloom: 0.4, bloomScale: 14, backrun: 0.8, backrunScale: 16, shade: 0, seed: seed &+ 17, sparkle: 0,
                        densityFn: { _, y in 1 - 0.5 * smooth(by - 20, by + 14, y) }))
    } else {
        // a little soil where it is planted
        p.washPath(blob(P(base.x, base.y + 2 * s), 26 * s, 8 * s, wob: 0.25, seed: seed &+ 17),
                   Wash(pig: SOIL, density: 0.7, edge: 1.2, edgeR: 3, wobble: 2, wobbleScale: 10, gran: 0.9, bloom: 0.3, bloomScale: 20, shade: 0.8, seed: seed &+ 17))
    }
}

/// A patch of paper left unpainted on the lit side of a wash: the brush went round it, so its edge is the wash's
/// own ragged edge, not a wiped-out streak.
func paperGap(_ c: CGPoint, _ r: CGFloat, seed: Int32) -> (Double, Double) -> Double {
    let gx = Double(c.x) + LX * Double(r) * 0.42, gy = Double(c.y) + LY * Double(r) * 0.42
    let rd = Double(r) * 0.3
    return { x, y in
        let d = hypot((x - gx) * 1.25, y - gy) / rd * (0.75 + 0.5 * fbm(x / (rd * 0.55), y / (rd * 0.55), seed, 2))
        return 0.06 + 0.94 * smooth(0.88, 1.0, d)
    }
}

/// The side turned from the sun: a cool violet glaze laid over the dry colour, with its own hard drying edge.
func coolSide(_ p: Painter, _ sil: CGPath, _ c: CGPoint, _ r: CGFloat, seed: Int32, density: Double = 0.5) {
    let sc = P(c.x - CGFloat(LX) * r * 0.8, c.y - CGFloat(LY) * r * 0.8)
    p.wash(sil.boundingBoxOfPath, Wash(pig: RGB(0.74, 0.72, 0.93), pig2: RGB(0.70, 0.78, 0.92), mixScale: 20, density: density, edge: 1.6, edgeR: 3,
                                      wobble: 2.5, wobbleScale: 10, gran: 0.9, bloom: 0.3, bloomScale: 20, shade: 0, seed: seed, sparkle: 0)) { cx in
        cx.addPath(sil); cx.clip(); cx.addPath(blob(sc, r * 0.95, r * 0.88, wob: 0.22, seed: seed)); cx.fillPath()
    }
}

/// One flower head. Every instance differs: tilt, size, hue, petal count, where the bloom and the highlight fall.
func paintHead(_ p: Painter, _ c: CGPoint, _ kind: Kind, seed: Int32, size: CGFloat, inkDensity: Double = 0.85, cool: Double = 1,
               jitter: Bool = true) {
    let v1 = jitter ? CGFloat(hash2(seed, 1, 71)) : 0.5, v2 = jitter ? CGFloat(hash2(seed, 2, 71)) : 0.5, v3 = hash2(seed, 3, 71)
    let rot = (v1 - 0.5) * 0.4
    let s = S(p) * size * FS * (0.9 + 0.2 * v2)
    func Q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { rotPt(P(c.x + x * s, c.y + y * s), c, rot) }
    let box = CGRect(x: c.x - 90 * s, y: c.y - 90 * s, width: 180 * s, height: 190 * s)
    switch kind {
    case .tulip:
        let base = RED.mix(v3 < 0.5 ? RGB(1.0, 0.58, 0.46) : RGB(0.93, 0.46, 0.58), 0.25 + 0.5 * abs(v3 - 0.5))
        p.lift(blob(Q(0, -2), 52 * s, 60 * s, wob: 0.16, rot: rot, seed: seed), 0.35, soft: 2)
        let lp = CGMutablePath()
        lp.move(to: Q(-4, 48))
        lp.addCurve(to: Q(-38, -44), control1: Q(-48, 42), control2: Q(-54, -10))
        lp.addCurve(to: Q(6, 48), control1: Q(-12, -20), control2: Q(2, 10))
        lp.closeSubpath()
        let rp = CGMutablePath()
        rp.move(to: Q(4, 48))
        rp.addCurve(to: Q(40, -42 + 8 * v2), control1: Q(48, 42), control2: Q(56, -8))
        rp.addCurve(to: Q(-6, 48), control1: Q(14, -20), control2: Q(-2, 10))
        rp.closeSubpath()
        let mp = CGMutablePath()
        mp.move(to: Q(-26, 28))
        mp.addCurve(to: Q(0, -54), control1: Q(-34, -10), control2: Q(-16, -40))
        mp.addCurve(to: Q(26, 28), control1: Q(16, -40), control2: Q(34, -10))
        mp.addCurve(to: Q(-26, 28), control1: Q(14, 50), control2: Q(-14, 50))
        let gap = paperGap(Q(-14, -4), 52 * s, seed: seed &+ 5)
        p.washPath(mp, Wash(pig: base.mix(CRIMSON, 0.4), pig2: base, mixScale: 26, density: 0.75, edge: 2.0, edgeR: 4, wobble: 2.5, wobbleScale: 12,
                            gran: 0.3, bloom: 0.4, bloomScale: 26, backrun: 0.3, backrunScale: 34, shade: 0.2, seed: seed &+ 1))
        p.washPath(lp, Wash(pig: base, pig2: RGB(1.0, 0.72, 0.52), mixScale: 24, density: 0.7, edge: 2.2, edgeR: 5, wobble: 2.5, wobbleScale: 12,
                            gran: 0.3, bloom: 0.4, bloomScale: 26, shade: 0.2, seed: seed &+ 2, densityFn: gap))
        p.washPath(rp, Wash(pig: base, pig2: CRIMSON, mixScale: 24, density: 0.85, edge: 2.2, edgeR: 5, wobble: 2.5, wobbleScale: 12,
                            gran: 0.3, bloom: 0.4, bloomScale: 26, backrun: v2 > 0.5 ? 0.3 : 0, backrunScale: 30, shade: 0.25, seed: seed &+ 3))
        let sil = CGMutablePath(); sil.addPath(lp); sil.addPath(rp); sil.addPath(mp)
        coolSide(p, sil, c, 54 * s, seed: seed &+ 6, density: 0.5 * cool)
        p.ink(box, density: inkDensity) { cx in
            cx.addPath(pen(cubic(Q(-4, 48), Q(-48, 42), Q(-54, -10), Q(-38, -44), 24), 3.0 * s, t0: 0.3, t1: 0.5, seed: seed))
            cx.addPath(pen(cubic(Q(4, 48), Q(48, 42), Q(56, -8), Q(40, -42 + 8 * v2), 24), 4.6 * s, t0: 0.2, t1: 0.6, seed: seed &+ 1))
            cx.addPath(pen(cubic(Q(-14, -32), Q(-8, -46), Q(-4, -52), Q(0, -54), 10), 2.4 * s, t0: 0.6, t1: 0.2, seed: seed &+ 2))
            cx.addPath(pen(cubic(Q(0, -54), Q(10, -44), Q(15, -32), Q(19, -20), 10), 2.6 * s, t0: 0.2, t1: 0.7, seed: seed &+ 3))
            cx.fillPath()
        }
    case .bell:
        let base = BLUE.mix(v3 < 0.5 ? RGB(0.62, 0.70, 0.98) : RGB(0.66, 0.58, 0.92), 0.2 + 0.6 * abs(v3 - 0.5))
        let n = v2 > 0.5 ? 5 : 4
        let flare = 46 + 8 * v1
        p.lift(blob(Q(0, 2), 50 * s, 56 * s, wob: 0.16, rot: rot, seed: seed), 0.35, soft: 2)
        let bp = CGMutablePath()
        bp.move(to: Q(0, -46))
        bp.addCurve(to: Q(-32, 22), control1: Q(-28, -46), control2: Q(-32, -6))
        bp.addQuadCurve(to: Q(-flare, 42), control: Q(-32, 36))
        for i in 0..<n {
            let x0 = -flare + 2 * flare * CGFloat(i) / CGFloat(n), x1 = -flare + 2 * flare * CGFloat(i + 1) / CGFloat(n)
            bp.addQuadCurve(to: Q(x1, 42), control: Q((x0 + x1) / 2, 28))
        }
        bp.addQuadCurve(to: Q(32, 22), control: Q(32, 36))
        bp.addCurve(to: Q(0, -46), control1: Q(32, -6), control2: Q(28, -46))
        p.washPath(bp, Wash(pig: base, pig2: RGB(0.70, 0.62, 0.94), mixScale: 26, density: 0.75, edge: 2.2, edgeR: 5, wobble: 2, wobbleScale: 12, gran: 0.8,
                            bloom: 0.4, bloomScale: 26, backrun: 0.3, backrunScale: 30 + 12 * Double(v1), shade: 0.25, seed: seed &+ 1,
                            densityFn: paperGap(Q(-4, -2), 44 * s, seed: seed &+ 5)))
        coolSide(p, bp, Q(0, 0), 46 * s, seed: seed &+ 6, density: 0.4 * cool)
        // inside of the bell, then the clapper
        p.washPath(blob(Q(0, 37), (flare - 6) * s, 7 * s, wob: 0.2, rot: rot, seed: seed &+ 2),
                   Wash(pig: RGB(0.40, 0.44, 0.76), density: 0.7, edge: 1.0, edgeR: 3, wobble: 1.5, wobbleScale: 10, gran: 0.6, bloom: 0, shade: 0, seed: seed &+ 2))
        p.washPath(circle(Q(2, 50), 7 * s), Wash(pig: OCHRE, density: 0.9, edge: 1.2, edgeR: 2, wobble: 1, gran: 0.2, bloom: 0, shade: 0.5, seed: seed &+ 3))
        p.ink(box, density: inkDensity) { cx in
            cx.addPath(pen(cubic(Q(0, -46), Q(-28, -46), Q(-32, -6), Q(-32, 22), 20), 2.8 * s, t0: 0.3, t1: 0.2, seed: seed))
            cx.addPath(pen(cubic(Q(0, -46), Q(28, -46), Q(32, -6), Q(32, 22), 20), 4.4 * s, t0: 0.2, t1: 0.1, seed: seed &+ 1))
            cx.addPath(pen(cubic(Q(32, 22), Q(32, 32), Q(40, 38), Q(flare, 42), 10), 4.0 * s, t0: 0.0, t1: 0.5, seed: seed &+ 1))
            var rim: [CGPoint] = []
            for i in 0..<n {
                let x0 = -flare + 2 * flare * CGFloat(i) / CGFloat(n), x1 = -flare + 2 * flare * CGFloat(i + 1) / CGFloat(n)
                rim += cubic(Q(x0, 42), Q(x0 * 0.7 + x1 * 0.3, 31), Q(x0 * 0.3 + x1 * 0.7, 31), Q(x1, 42), 10)
            }
            cx.addPath(pen(rim, 2.6 * s, t0: 0.2, t1: 0.2, seed: seed &+ 2))
            cx.fillPath()
        }
    case .daffodil:
        let base = YELLOW.mix(v3 < 0.5 ? RGB(1.0, 0.93, 0.56) : RGB(1.0, 0.80, 0.40), 0.3 + 0.5 * abs(v3 - 0.5))
        p.lift(blob(c, 52 * s, 52 * s, wob: 0.2, seed: seed), 0.35, soft: 2)
        let a0 = -CGFloat.pi / 2 + rot * 2
        var tips: [(CGFloat, CGFloat)] = []
        let petals = CGMutablePath()
        for i in 0..<6 {
            let a = a0 + CGFloat(i) * .pi / 3 + CGFloat(hash2(seed, Int32(i), 5) - 0.5) * 0.25
            let ln = (52 + 10 * CGFloat(hash2(seed, Int32(i), 6))) * s
            tips.append((a, ln))
            let tip = P(c.x + cos(a) * ln, c.y + sin(a) * ln)
            let side = P(-sin(a) * 21 * s, cos(a) * 21 * s)
            let mid = P(c.x + cos(a) * ln * 0.52, c.y + sin(a) * ln * 0.52)
            let pp = CGMutablePath()
            pp.move(to: c)
            pp.addQuadCurve(to: tip, control: P(mid.x + side.x, mid.y + side.y))
            pp.addQuadCurve(to: c, control: P(mid.x - side.x, mid.y - side.y))
            p.washPath(pp, Wash(pig: base, pig2: RGB(1.0, 0.96, 0.70), mixScale: 22, density: 0.65 + 0.2 * hash2(seed, Int32(i), 7), edge: 1.6, edgeR: 4,
                                wobble: 2, wobbleScale: 12, gran: 0.2, bloom: 0.4, bloomScale: 22, shade: 0.25, seed: seed &+ Int32(i)))
            petals.addPath(pp)
        }
        coolSide(p, petals, c, 56 * s, seed: seed &+ 30, density: 0.4 * cool)
        p.washPath(blob(c, 25 * s, 24 * s, wob: 0.2, seed: seed &+ 20),
                   Wash(pig: ORANGE, pig2: RGB(1.0, 0.76, 0.36), mixScale: 16, density: 0.85, edge: 1.6, edgeR: 4, wobble: 2.5, wobbleScale: 8,
                        gran: 0.3, bloom: 0.3, bloomScale: 16, backrun: 0.3, backrunScale: 16, shade: 0.4, seed: seed &+ 20))
        p.washPath(blob(P(c.x + 3 * s, c.y + 3 * s), 11 * s, 11 * s, wob: 0.3, seed: seed &+ 21),
                   Wash(pig: RGB(0.88, 0.50, 0.24), density: 0.8, edge: 1.2, edgeR: 3, wobble: 1.5, wobbleScale: 6, gran: 0.3, bloom: 0, shade: 0.6, seed: seed &+ 21))
        p.ink(box.insetBy(dx: -10 * s, dy: -10 * s), density: inkDensity) { cx in
            for i in 0..<6 where hash2(seed, Int32(i), 8) > 0.35 {
                let (a, ln) = tips[i]
                let tip = P(c.x + cos(a) * ln, c.y + sin(a) * ln)
                let side = P(-sin(a) * 21 * s, cos(a) * 21 * s)
                let mid = P(c.x + cos(a) * ln * 0.52, c.y + sin(a) * ln * 0.52)
                let start = P(c.x + cos(a) * 25 * s + side.x * 0.5, c.y + sin(a) * 25 * s + side.y * 0.5)
                cx.addPath(pen(cubic(start, P(mid.x + side.x, mid.y + side.y), P(tip.x + side.x * 0.3, tip.y + side.y * 0.3), tip, 14),
                               (2.6 + 1.8 * CGFloat(hash2(seed, Int32(i), 9))) * s, t0: 0.4, t1: 0.2, seed: seed &+ Int32(i)))
            }
            cx.addPath(pen(ellipsePts(c, 26 * s, 25 * s, a0: -2.2 + rot, a1: 2.6 + rot, n: 40, wob: 0.18, seed: seed), 3.6 * s, t0: 0.2, t1: 0.4, seed: seed &+ 9))
            cx.fillPath()
        }
    case .aster:
        let base = VIOLET.mix(v3 < 0.5 ? RGB(0.62, 0.62, 0.95) : RGB(0.86, 0.60, 0.88), 0.2 + 0.6 * abs(v3 - 0.5))
        let n = 13 + Int(hash2(seed, 4, 71) * 7)
        p.lift(blob(c, 50 * s, 50 * s, wob: 0.2, seed: seed), 0.35, soft: 2)
        let petals = CGMutablePath()
        for i in 0..<n {
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi + rot + CGFloat(hash2(seed, Int32(i), 1) - 0.5) * 0.2
            let len = (46 + 14 * CGFloat(hash2(seed, Int32(i), 2))) * s
            let wd = (14 + 6 * CGFloat(hash2(seed, Int32(i), 3))) * s
            let mid = P(c.x + cos(a) * (len * 0.55 + 6 * s), c.y + sin(a) * (len * 0.55 + 6 * s))
            let pe = CGPath(ellipseIn: CGRect(x: -len * 0.45, y: -wd / 2, width: len * 0.9, height: wd), transform: nil)
            var t = CGAffineTransform(translationX: mid.x, y: mid.y).rotated(by: a)
            let path = pe.copy(using: &t)!
            p.washPath(path, Wash(pig: base, pig2: RGB(0.86, 0.70, 0.92), mixScale: 18, density: 0.55 + 0.3 * hash2(seed, Int32(i), 4), edge: 2.0, edgeR: 3,
                                  wobble: 1.5, wobbleScale: 8, gran: 0.6, bloom: 0.3, bloomScale: 18, shade: 0, seed: seed &+ Int32(i)))
            petals.addPath(path)
        }
        coolSide(p, petals, c, 58 * s, seed: seed &+ 50, density: 0.45 * cool)
        p.washPath(blob(c, 19 * s, 19 * s, wob: 0.25, seed: seed &+ 40),
                   Wash(pig: OCHRE, pig2: ORANGE, mixScale: 10, density: 0.9, edge: 1.4, edgeR: 3, wobble: 1.5, wobbleScale: 6, gran: 0.8,
                        bloom: 0.3, bloomScale: 10, shade: 0.4, seed: seed &+ 40))
        p.ink(box.insetBy(dx: -10 * s, dy: -10 * s), density: inkDensity) { cx in
            for i in stride(from: Int(hash2(seed, 5, 71) * 3), to: n, by: 3) {
                let a = CGFloat(i) / CGFloat(n) * 2 * .pi + rot + CGFloat(hash2(seed, Int32(i), 1) - 0.5) * 0.2
                let len = (46 + 14 * CGFloat(hash2(seed, Int32(i), 2))) * s
                let a0 = P(c.x + cos(a) * 24 * s, c.y + sin(a) * 24 * s)
                let a1 = P(c.x + cos(a) * (len + 4 * s), c.y + sin(a) * (len + 4 * s))
                let off = P(-sin(a) * 7 * s, cos(a) * 7 * s)
                cx.addPath(pen(cubic(a0, P(a0.x + off.x, a0.y + off.y), P(a1.x + off.x, a1.y + off.y), a1, 10),
                               (2.0 + 1.6 * CGFloat(hash2(seed, Int32(i), 6))) * s, t0: 0.4, t1: 0.3, seed: seed &+ Int32(i)))
            }
            cx.addPath(pen(ellipsePts(c, 20 * s, 20 * s, a0: -0.4 + rot, a1: 2.6 + rot, n: 30, wob: 0.15, seed: seed), 3.2 * s, t0: 0.2, t1: 0.4, seed: seed &+ 7))
            cx.fillPath()
        }
    }
}

/// Sound rings round a flower the bee has played: the nearest ring painted wet (soft, bleeding), the outer ones
/// dragged with a nearly dry brush so they break into streaks, each fainter than the last. Arcs differ in length
/// and angle on the two sides, so they never read as a pair of brackets.
func paintRipples(_ p: Painter, _ c: CGPoint, _ col: RGB, strength: Double, rings: Int, seed: Int32) {
    let s = S(p) * FS
    let cx = Double(c.x), cy = Double(c.y)
    for k in 0..<rings {
        let r = (84 + CGFloat(k) * 40) * s
        let rd = Double(r)
        let d = strength * pow(0.6, Double(k))
        let wet = k == 0
        for j in 0..<2 {
            let a0 = (j == 0 ? CGFloat(2.15) : CGFloat(-0.95)) + CGFloat(hash2(seed, Int32(k * 2 + j), 4) - 0.5) * 0.5
            let span = 1.0 + 0.8 * CGFloat(hash2(seed, Int32(k * 2 + j), 5))
            let arc = ellipsePts(c, r, r * 0.93, a0: a0, a1: a0 + span, n: 40, wob: 0.08, seed: seed &+ Int32(k))
            let sd = seed &+ Int32(10 + k * 2 + j)
            p.washPath(brush(arc, (28 - CGFloat(k) * 5) * s, t0: 0.4, t1: 0.45, minW: 0.02, seed: sd, vary: 0.7, wave: 60),
                       Wash(pig: col.mix(PAPER, 0.08), density: 0.75 * d, edge: wet ? 0.7 : 0.2, edgeR: 4, soft: wet ? 5 : 1, wobble: 3, wobbleScale: 14,
                            gran: 0.6, bloom: 0.4, bloomScale: 30, shade: 0, seed: sd, sparkle: 0,
                            densityFn: { x, y in
                                let dx = x - cx, dy = y - cy
                                let rad = hypot(dx, dy), ang = atan2(dy, dx)
                                let streak = smooth(0.40, 0.60, fbm(rad / (2.4 * Double(s)), ang * rd / (90 * Double(s)), sd, 3))
                                let outward = 1 - 0.6 * smooth(rd - 12 * Double(s), rd + 14 * Double(s), rad)
                                return (wet ? 0.65 + 0.35 * streak : streak) * outward
                            }))
        }
    }
}

/// An eighth note (or a beamed pair) with a coloured head and an indigo stem.
func paintNote(_ p: Painter, _ c: CGPoint, _ col: RGB, size: CGFloat, rot: CGFloat, fade: Double, pair: Bool, seed: Int32) {
    let s = S(p) * size
    func one(_ h: CGPoint) -> (CGPath, [CGPoint]) {
        let hp = blob(h, 15 * s, 11 * s, wob: 0.12, rot: -0.35 + rot, seed: seed)
        let stemBase = rotPt(P(h.x + 13 * s, h.y - 3 * s), h, rot)
        let stemTop = rotPt(P(h.x + 13 * s, h.y - 64 * s), h, rot)
        return (hp, [stemBase, stemTop])
    }
    let h1 = c, h2 = rotPt(P(c.x + 46 * s, c.y - 10 * s), c, rot)
    var heads = [one(h1)]
    if pair { heads.append(one(h2)) }
    for (i, (hp, _)) in heads.enumerated() {
        p.washPath(hp, Wash(pig: col, pig2: col.mix(INDIGO, 0.2), mixScale: 10, density: 1.0 * fade, edge: 1.5, edgeR: 3, wobble: 1.5, wobbleScale: 8,
                            gran: 0.3, bloom: 0.2, bloomScale: 10, shade: 0.8, seed: seed &+ Int32(i)))
    }
    let bb = CGRect(x: c.x - 90 * s, y: c.y - 110 * s, width: 200 * s, height: 160 * s)
    p.ink(bb, col: INDIGO, density: 0.75 * fade) { cx in
        for (i, (_, st)) in heads.enumerated() {
            cx.addPath(pen([st[0], P((st[0].x + st[1].x) / 2 + 1, (st[0].y + st[1].y) / 2), st[1]], 3.6 * s, t0: 0.15, t1: 0.05, minW: 0.4, seed: seed &+ Int32(i)))
        }
        if pair {
            let a = heads[0].1[1], b = heads[1].1[1]
            cx.addPath(brush([a, P((a.x + b.x) / 2, (a.y + b.y) / 2 - 1), b], 9 * s, t0: 0.08, t1: 0.15, minW: 0.5, seed: seed &+ 8, vary: 0.6))
        } else {
            let top = heads[0].1[1]
            let f = cubic(top, P(top.x + 4 * s, top.y + 18 * s), rotPt(P(top.x + 30 * s, top.y + 22 * s), top, rot), rotPt(P(top.x + 22 * s, top.y + 46 * s), top, rot), 14)
            cx.addPath(pen(f, 7 * s, t0: 0.05, t1: 0.7, seed: seed &+ 9, breaks: false))
        }
        cx.fillPath()
    }
}

func paintBee(_ p: Painter, _ c: CGPoint, size: CGFloat) {
    let s = S(p) * size
    let rot: CGFloat = -0.18
    func R(_ x: CGFloat, _ y: CGFloat) -> CGPoint { rotPt(P(c.x + x * s, c.y + y * s), c, rot) }
    let bodyP = blob(c, 78 * s, 56 * s, wob: 0.05, rot: rot, seed: 5)
    // wings: bare paper with a breath of blue that pooled at their edges
    let wa = blob(R(-14, -70), 36 * s, 52 * s, wob: 0.08, rot: -0.55, seed: 6)
    let wb = blob(R(28, -66), 30 * s, 45 * s, wob: 0.08, rot: 0.35, seed: 7)
    p.lift(wa, 0.9, soft: 1); p.lift(wb, 0.9, soft: 1)
    for (i, wg) in [wa, wb].enumerated() {
        p.washPath(wg, Wash(pig: RGB(0.82, 0.90, 0.98), density: 0.45, edge: 2.0, edgeR: 6, wobble: 2, wobbleScale: 12, gran: 0.3, bloom: 0.3, bloomScale: 20,
                            backrun: 0.6, backrunScale: 22, shade: 0.8, seed: 710 + Int32(i)))
    }
    p.ink(CGRect(x: c.x - 160 * s, y: c.y - 200 * s, width: 320 * s, height: 220 * s), density: 0.6) { cx in
        cx.addPath(pen(ellipsePts(R(-14, -70), 36 * s, 52 * s, rot: -0.55, a0: 1.9, a1: 6.6, n: 48, wob: 0.08, seed: 6), 3.0 * s, t0: 0.25, t1: 0.4, seed: 4))
        cx.addPath(pen(ellipsePts(R(28, -66), 30 * s, 45 * s, rot: 0.35, a0: 2.4, a1: 6.9, n: 48, wob: 0.08, seed: 7), 2.6 * s, t0: 0.25, t1: 0.4, seed: 6))
        cx.addPath(pen(cubic(R(-4, -30), R(-10, -50), R(-16, -70), R(-24, -96), 12), 1.6 * s, t0: 0.2, t1: 0.6, seed: 7, breaks: false))
        cx.fillPath()
    }
    // body: lifted paper, a warm yellow glaze deepening on the shade side, bare paper left on top
    p.lift(bodyP, 1.0, soft: 1)
    p.washPath(bodyP, Wash(pig: RGB(1.0, 0.84, 0.36), pig2: RGB(1.0, 0.74, 0.34), mixScale: 30, density: 0.75, edge: 2.2, edgeR: 6, wobble: 2.5, wobbleScale: 16,
                           gran: 0.3, bloom: 0.4, bloomScale: 30, backrun: 0.2, backrunScale: 30, shade: 0.25, seed: 720,
                           densityFn: paperGap(R(-14, -8), 66 * s, seed: 721)))
    for (i, sx) in [CGFloat(-12), 24].enumerated() {
        let st = CGMutablePath()
        let pts = [R(sx - 11, -58), R(sx + 11, -58), R(sx + 17, 0), R(sx + 11, 58), R(sx - 11, 58), R(sx - 6, 0)]
        st.addLines(between: pts); st.closeSubpath()
        p.wash(bodyP.boundingBoxOfPath, Wash(pig: RGB(0.46, 0.34, 0.28), pig2: RGB(0.40, 0.34, 0.44), mixScale: 20, density: 0.85, edge: 1.2, edgeR: 3,
                                             wobble: 3, wobbleScale: 10, gran: 0.7, bloom: 0.3, bloomScale: 20, shade: 0.6, seed: 730 + Int32(i))) { cx in
            cx.addPath(bodyP); cx.clip(); cx.addPath(st); cx.fillPath()
        }
    }
    coolSide(p, bodyP, c, 70 * s, seed: 735, density: 0.45)
    // the cheek
    p.washPath(blob(R(50, 14), 11 * s, 9 * s, wob: 0.2, seed: 740),
               Wash(pig: PINK, density: 0.8, edge: 1.2, edgeR: 2, wobble: 1.5, gran: 0.2, bloom: 0, shade: 0, seed: 740))
    p.ink(CGRect(x: c.x - 160 * s, y: c.y - 160 * s, width: 320 * s, height: 280 * s), density: 0.9) { cx in
        // body outline: heavier on the shade side, thin and broken on the lit side
        cx.addPath(pen(ellipsePts(c, 79 * s, 57 * s, rot: rot, a0: -0.4, a1: 2.7, n: 48, wob: 0.05, seed: 1), 5.2 * s, t0: 0.2, t1: 0.3, seed: 11))
        cx.addPath(pen(ellipsePts(c, 79 * s, 57 * s, rot: rot, a0: 3.0, a1: 5.4, n: 40, wob: 0.05, seed: 2), 2.4 * s, t0: 0.4, t1: 0.4, seed: 12))
        cx.addPath(pen([R(-76, 4), R(-88, 8), R(-96, 12)], 5 * s, t0: 0, t1: 0.9, seed: 13, breaks: false))
        cx.addPath(blob(R(44, -8), 8.5 * s, 9.5 * s, wob: 0.1, seed: 3))
        cx.addPath(pen(cubic(R(36, 16), R(44, 25), R(55, 25), R(61, 16), 12), 3.2 * s, t0: 0.3, t1: 0.3, seed: 14, breaks: false))
        cx.addPath(pen(cubic(R(54, -44), R(60, -70), R(76, -84), R(90, -84), 14), 2.8 * s, t0: 0.1, t1: 0.1, minW: 0.4, seed: 15, breaks: false))
        cx.addPath(pen(cubic(R(40, -50), R(40, -76), R(50, -94), R(60, -100), 14), 2.6 * s, t0: 0.1, t1: 0.1, minW: 0.4, seed: 16, breaks: false))
        cx.addPath(blob(R(92, -84), 5.5 * s, 5 * s, wob: 0.2, seed: 8)); cx.addPath(blob(R(61, -101), 5 * s, 5.5 * s, wob: 0.2, seed: 9))
        cx.addPath(pen(cubic(R(-6, 54), R(-8, 64), R(-14, 72), R(-20, 74), 8), 3.4 * s, t0: 0, t1: 0.6, seed: 17, breaks: false))
        cx.addPath(pen(cubic(R(22, 54), R(22, 66), R(18, 74), R(12, 78), 8), 3.4 * s, t0: 0, t1: 0.6, seed: 18, breaks: false))
        cx.fillPath()
    }
    p.lift(circle(R(41, -11), 3.0 * s), 1.0, soft: 0)
}

// MARK: - Planting: the empty spot and a seedling being dragged into it

func paintPlanting(_ p: Painter, _ L: Layout) {
    let s = S(p) * FS
    let x = L.cols[L.emptyCol], y = L.crest(x) + 34 * S(p)
    let rx = 66 * s, ry = 32 * s
    let xd = Double(x), yd = Double(y)
    // pulse: two warm rings breathing out from the spot, wet near it and dry-brushed and fainter further out
    for k in 0..<2 {
        let kr = 1.45 + 0.5 * CGFloat(k)
        let ring = ellipsePts(P(x, y + 2 * s), rx * kr, ry * kr * 1.05, a0: 0.4 + CGFloat(k), a1: 0.4 + CGFloat(k) + 2 * .pi * 0.86, n: 70, wob: 0.06, seed: 60 + Int32(k))
        let rr = Double(rx * kr)
        p.washPath(brush(ring, (18 - CGFloat(k) * 5) * S(p), t0: 0.3, t1: 0.3, minW: 0.05, seed: 61 + Int32(k), vary: 0.7, wave: 60),
                   Wash(pig: RGB(1.0, 0.80, 0.40), density: k == 0 ? 0.8 : 0.5, edge: 0.8, edgeR: 3, soft: k == 0 ? 3 : 1, wobble: 2, wobbleScale: 12,
                        gran: 0.3, bloom: 0.3, bloomScale: 20, shade: 0, seed: 62 + Int32(k), sparkle: 0,
                        densityFn: { px, py in
                            let ang = atan2((py - yd) * 2.0, px - xd)
                            let rad = hypot(px - xd, (py - yd) * 2.0)
                            return k == 0 ? 1 : smooth(0.38, 0.6, fbm(rad / (2.4 * Double(S(p))), ang * rr / (80 * Double(S(p))), 63, 3))
                        }))
    }
    // a heaped mound of fresh soil with a dark hole in its top: unmistakably "a place to plant"
    p.lift(blob(P(x, y), rx * 1.12, ry * 1.2, wob: 0.12, seed: 6), 0.7, soft: 3)
    let mound = CGMutablePath()
    mound.addPath(blob(P(x, y + 2 * s), rx, ry * 1.05, wob: 0.14, seed: 6))
    mound.addPath(blob(P(x - 4 * s, y - 8 * s), rx * 0.72, ry * 0.9, wob: 0.16, seed: 7))
    p.washPath(mound, Wash(pig: RGB(0.86, 0.66, 0.48), pig2: RGB(0.76, 0.56, 0.44), mixScale: 24, density: 0.85, edge: 1.4, edgeR: 4, wobble: 3, wobbleScale: 14,
                           gran: 0.9, bloom: 0.4, bloomScale: 24, backrun: 0.4, backrunScale: 30, shade: 1.0, seed: 891))
    p.lift(brush(cubic(P(x - rx * 0.75, y - 4 * s), P(x - rx * 0.5, y - ry * 0.95), P(x - rx * 0.05, y - ry * 1.05), P(x + rx * 0.25, y - ry * 0.85), 16),
                 10 * S(p), t0: 0.4, t1: 0.5, vary: 0.6), 0.6, soft: 2)
    let hole = blob(P(x + 2 * s, y - 6 * s), 30 * s, 11 * s, wob: 0.15, seed: 5)
    p.washPath(hole, Wash(pig: RGB(0.46, 0.32, 0.26), pig2: RGB(0.36, 0.28, 0.30), mixScale: 12, density: 1.0, edge: 1.2, edgeR: 3, wobble: 1.5,
                          gran: 0.8, bloom: 0.2, bloomScale: 14, shade: -0.8, seed: 880, sparkle: 0))
    for k in 0..<6 {
        let a = CGFloat(hash2(Int32(k), 1, 887)) * 2 * .pi, rr = 1.05 + 0.25 * CGFloat(hash2(Int32(k), 2, 887))
        p.washPath(blob(P(x + cos(a) * rx * rr, y + 4 * s + sin(a) * ry * rr), 5 * S(p), 4 * S(p), wob: 0.3, seed: 888 + Int32(k)),
                   Wash(pig: SOIL, density: 0.8, edge: 1.2, edgeR: 1, wobble: 1, gran: 0.6, bloom: 0, shade: 0, seed: 888 + Int32(k), sparkle: 0))
    }
    p.ink(CGRect(x: x - rx - 40, y: y - ry - 40, width: 2 * rx + 80, height: 2 * ry + 80), density: 0.8) { cx in
        cx.addPath(loose(ellipsePts(P(x, y + 2 * s), rx * 1.01, ry * 1.06, a0: -0.2, a1: 3.4, n: 60, wob: 0.12, seed: 6), 4.6 * S(p), seed: 8, keep: 0.85, off: 2 * S(p)))
        cx.addPath(pen(ellipsePts(P(x + 2 * s, y - 6 * s), 30 * s, 11 * s, a0: 3.3, a1: 6.0, n: 24, wob: 0.15, seed: 5), 3.6 * S(p), t0: 0.3, t1: 0.3, seed: 9, breaks: false))
        cx.fillPath()
    }
    // the seedling in its little pot, on its way down to the hole
    let rb = P(x + 70 * s, y - 236 * s)                     // soil surface in the pot
    let g = s * 1.35
    let bud = P(rb.x - 14 * g, rb.y - 74 * g)
    let stem = cubic(rb, P(rb.x + 4 * g, rb.y - 30 * g), P(bud.x - 14 * g, bud.y + 40 * g), P(bud.x - 6 * g, bud.y - 18 * g), 20)
    p.washPath(brush(stem.reversed(), 9 * g, t0: 0.05, t1: 0.3, minW: 0.4, seed: 4, vary: 0.5),
               Wash(pig: SAP, pig2: HOOKER, mixScale: 20, density: 0.8, edge: 1.2, edgeR: 2, wobble: 1, gran: 0.4, bloom: 0.2, shade: 0, seed: 893))
    for (j, side) in [CGFloat(-1), 1].enumerated() {
        let lp = stem[6 + j * 3]
        let tip = P(lp.x + side * 34 * g, lp.y - 22 * g)
        let leaf = CGMutablePath()
        leaf.move(to: lp)
        leaf.addQuadCurve(to: tip, control: P((lp.x + tip.x) / 2 + side * 4 * g, lp.y - 26 * g))
        leaf.addQuadCurve(to: lp, control: P((lp.x + tip.x) / 2, lp.y + 4 * g))
        p.washPath(leaf, Wash(pig: j == 0 ? RGB(0.70, 0.84, 0.40) : RGB(0.52, 0.74, 0.52), density: 0.85, edge: 1.4, edgeR: 3, wobble: 1.5,
                              wobbleScale: 8, gran: 0.4, bloom: 0.3, bloomScale: 14, shade: 0.5, seed: 894 + Int32(j)))
    }
    paintHead(p, bud, .bell, seed: 977, size: 0.78, inkDensity: 0.8)
    // a small terracotta pot: a rim, a tapering body lit from the upper left, crumbly dark soil heaped in its mouth
    let pt = rb.y + 2 * g, pb = rb.y + 40 * g                 // rim top, pot bottom
    let rimH = 9 * g, topW = 30 * g, botW = 21 * g
    let body = CGMutablePath()
    body.move(to: P(rb.x - topW * 0.92, pt + rimH))
    body.addQuadCurve(to: P(rb.x - botW, pb), control: P(rb.x - topW * 0.88, pt + rimH + (pb - pt) * 0.5))
    body.addQuadCurve(to: P(rb.x + botW, pb), control: P(rb.x, pb + 4 * g))
    body.addQuadCurve(to: P(rb.x + topW * 0.92, pt + rimH), control: P(rb.x + topW * 0.88, pt + rimH + (pb - pt) * 0.5))
    body.closeSubpath()
    let rim = CGMutablePath()
    rim.move(to: P(rb.x - topW, pt)); rim.addLine(to: P(rb.x + topW, pt))
    rim.addLine(to: P(rb.x + topW * 0.97, pt + rimH)); rim.addLine(to: P(rb.x - topW * 0.97, pt + rimH)); rim.closeSubpath()
    let potW = Wash(pig: RGB(0.92, 0.58, 0.42), pig2: RGB(0.95, 0.70, 0.50), mixScale: 18, density: 0.85, edge: 1.8, edgeR: 3, wobble: 1.5, wobbleScale: 8,
                    gran: 0.9, bloom: 0.35, bloomScale: 14, backrun: 0.4, backrunScale: 16, shade: 1.1, seed: 895, sparkle: 0.2)
    p.lift(body, 0.9, soft: 1); p.lift(rim, 0.9, soft: 1)
    p.washPath(body, potW)
    var rimW = potW; rimW.density = 0.7; rimW.seed = 896; rimW.shade = 0.6
    p.washPath(rim, rimW)
    // the highlight down the lit side: paper scrubbed back
    p.lift(brush([P(rb.x - topW * 0.55, pt + rimH + 4 * g), P(rb.x - topW * 0.56, pt + rimH + 14 * g), P(rb.x - botW * 0.62, pb - 5 * g)],
                 6 * g, t0: 0.3, t1: 0.4, minW: 0.2, seed: 897, vary: 0.4), 0.75, soft: 2)
    // soil: heaped in the mouth, a few crumbs spilling over the rim and one on its way down
    p.washPath(blob(P(rb.x, rb.y), topW * 0.9, 7 * g, wob: 0.3, seed: 898),
               Wash(pig: RGB(0.46, 0.34, 0.28), pig2: RGB(0.38, 0.30, 0.30), mixScale: 10, density: 1.0, edge: 1.4, edgeR: 2, wobble: 2.5, wobbleScale: 6,
                    gran: 1.2, bloom: 0.3, bloomScale: 8, shade: 0.5, seed: 898, sparkle: 0.4))
    for (k, q) in [(-0.8, -0.3), (-0.35, -0.9), (0.2, -0.7), (0.7, -0.4), (1.05, 0.6), (1.2, 1.9)].enumerated() {
        let cp = P(rb.x + CGFloat(q.0) * topW, rb.y + CGFloat(q.1) * 6 * g)
        let cr = (2.2 + 2.0 * CGFloat(hash2(Int32(k), 1, 899))) * g
        p.washPath(blob(cp, cr, cr * 0.85, wob: 0.4, seed: 900 + Int32(k)),
                   Wash(pig: RGB(0.48, 0.36, 0.30), density: 0.95, edge: 1.2, edgeR: 1, wobble: 1, gran: 0.8, bloom: 0, shade: 0, seed: 900 + Int32(k), sparkle: 0))
    }
    p.ink(CGRect(x: rb.x - topW - 30, y: rb.y - 20 * g, width: 2 * topW + 60, height: 70 * g), density: 0.85) { cx in
        cx.addPath(pen([P(rb.x - topW, pt), P(rb.x - topW * 0.97, pt + rimH), P(rb.x + topW * 0.4, pt + rimH + 1 * g)], 2.6 * S(p), t0: 0.3, t1: 0.5, seed: 901, breaks: false))
        cx.addPath(pen(cubic(P(rb.x + topW, pt + 2 * g), P(rb.x + topW * 0.98, pt + rimH), P(rb.x + topW * 0.88, pb - 14 * g), P(rb.x + botW, pb), 16),
                       4.2 * S(p), t0: 0.2, t1: 0.2, seed: 902, breaks: false))
        cx.addPath(pen(cubic(P(rb.x + botW, pb), P(rb.x + botW * 0.4, pb + 3 * g), P(rb.x - botW * 0.4, pb + 3 * g), P(rb.x - botW, pb - 1 * g), 14),
                       3.6 * S(p), t0: 0.2, t1: 0.6, seed: 903, breaks: false))
        cx.addPath(pen(cubic(P(rb.x - topW * 0.92, pt + rimH + 3 * g), P(rb.x - topW * 0.9, pb - 16 * g), P(rb.x - botW * 1.02, pb - 6 * g), P(rb.x - botW, pb), 12),
                       2.0 * S(p), t0: 0.4, t1: 0.5, seed: 904, breaks: false))
        cx.fillPath()
    }
    // the arrow: one loose stroke of the brush, down from the pot into the hole. It tapers in where the brush landed,
    // swells, and two quick flicks make the head; the paint ran down and pooled darkest at the tip.
    let fromP = P(rb.x - 6 * g, pb + 12 * g), toP = P(x + 10 * s, y - ry - 30 * s)
    let shaft = cubic(fromP, P(fromP.x + 30 * s, fromP.y + 30 * s), P(toP.x + 36 * s, toP.y - 40 * s), toP, 30)
    let e = shaft.last!, pe = shaft[shaft.count - 4]
    let dir = atan2(e.y - pe.y, e.x - pe.x)
    let hl = 66 * S(p)
    let tip = P(e.x + cos(dir) * 6 * S(p), e.y + sin(dir) * 6 * S(p))
    let flick1 = cubic(tip, P(tip.x - cos(dir - 0.62) * hl * 0.4, tip.y - sin(dir - 0.62) * hl * 0.4),
                       P(tip.x - cos(dir - 0.8) * hl * 0.8, tip.y - sin(dir - 0.8) * hl * 0.8), P(tip.x - cos(dir - 0.9) * hl, tip.y - sin(dir - 0.9) * hl), 12)
    let flick2 = cubic(tip, P(tip.x - cos(dir + 0.62) * hl * 0.4, tip.y - sin(dir + 0.62) * hl * 0.4),
                       P(tip.x - cos(dir + 0.78) * hl * 0.8, tip.y - sin(dir + 0.78) * hl * 0.8), P(tip.x - cos(dir + 0.86) * hl * 0.92, tip.y - sin(dir + 0.86) * hl * 0.92), 12)
    let arrow = CGMutablePath()
    arrow.addPath(brush(shaft, 30 * S(p), t0: 0.35, t1: 0.02, minW: 0.35, seed: 45, vary: 0.55, wStart: 0.55, wave: 50))
    arrow.addPath(brush(flick1, 22 * S(p), t0: 0.02, t1: 0.85, minW: 0.08, seed: 49, vary: 0.4))
    arrow.addPath(brush(flick2, 20 * S(p), t0: 0.02, t1: 0.85, minW: 0.08, seed: 50, vary: 0.4))
    let tx = Double(tip.x), ty = Double(tip.y), tr0 = Double(34 * S(p))
    p.washPath(arrow, Wash(pig: RGB(1.0, 0.76, 0.40), pig2: RGB(1.0, 0.66, 0.36), mixScale: 30, density: 0.7, edge: 2.2, edgeR: 3, wobble: 3, wobbleScale: 10,
                           gran: 0.3, bloom: 0.4, bloomScale: 20, backrun: 0.5, backrunScale: 22, shade: 0, seed: 46, sparkle: 0.35,
                           densityFn: { px, py in 0.75 + 0.9 * exp(-pow(hypot(px - tx, py - ty) / tr0, 2)) }))
    // the bead of pigment that collected where the brush stopped
    p.washPath(blob(P(tip.x - cos(dir) * 8 * S(p), tip.y - sin(dir) * 8 * S(p)), 9 * S(p), 7 * S(p), wob: 0.3, rot: dir, seed: 51),
               Wash(pig: RGB(0.94, 0.52, 0.30), density: 0.7, edge: 2.0, edgeR: 2, soft: 2, wobble: 1.5, wobbleScale: 6, gran: 0.4, bloom: 0, shade: 0, seed: 51, sparkle: 0))
    p.ink(arrow.boundingBoxOfPath.insetBy(dx: -30, dy: -30), density: 0.7) { cx in
        cx.addPath(loose(shaft.map { P($0.x + 11 * S(p), $0.y) }, 3.2 * S(p), seed: 47, keep: 0.6, off: 2 * S(p)))
        cx.fillPath()
    }
}

// MARK: - UI (painted pools: an irregular wash, a broken pen ring, a pen icon, the matching flower)

func paintButton(_ p: Painter, _ c: CGPoint, _ r: CGFloat, _ col: RGB, selected: Bool = false, dens: Double = 1, seed: Int32,
                 icon: (CGContext, CGPoint, CGFloat) -> Void) {
    let s = S(p)
    if selected {
        // the chosen one: a painted ring of lemon round it, hard-edged, darker where it dried
        let ring = CGMutablePath()
        ring.addPath(blob(c, r * 1.38, r * 1.36, wob: 0.08, seed: seed &+ 2))
        ring.addPath(blob(c, r * 1.12, r * 1.12, wob: 0.06, seed: seed &+ 3))
        p.lift(blob(c, r * 1.4, r * 1.38, wob: 0.08, seed: seed &+ 2), 0.9, soft: 1)
        p.wash(ring.boundingBoxOfPath, Wash(pig: RGB(1.0, 0.86, 0.44), pig2: RGB(1.0, 0.76, 0.42), mixScale: 30, density: 0.8, edge: 1.6, edgeR: 5,
                                            wobble: 3, wobbleScale: 16, gran: 0.3, bloom: 0.3, bloomScale: 30, backrun: 0.5, backrunScale: 30, shade: 0, seed: seed &+ 2)) { cx in
            cx.addPath(ring); cx.fillPath(using: .evenOdd)
        }
    }
    let pool = blob(c, r, r * 0.97, wob: 0.1, seed: seed)
    p.lift(blob(c, r * 1.04, r * 1.02, wob: 0.1, seed: seed), 1.0, soft: 1)
    p.washPath(pool, Wash(pig: col, pig2: col.mix(PAPER, 0.4), mixScale: Double(r) * 0.5, density: 0.8 * dens, edge: 1.7, edgeR: Double(r) * 0.07,
                          wobble: 5, wobbleScale: 20, gran: 0.5, bloom: 0.4, bloomScale: Double(r) * 0.5, backrun: 0.2, backrunScale: Double(r) * 0.55,
                          shade: 0.7, seed: seed &+ 3))
    p.ink(CGRect(x: c.x - r * 1.5, y: c.y - r * 1.5, width: r * 3, height: r * 3), col: INDIGO, density: 0.85) { cx in
        cx.addPath(pen(ellipsePts(c, r * 1.03, r * 1.0, a0: -0.6, a1: 2.9, n: 48, wob: 0.05, seed: seed), 5.0 * s, t0: 0.35, t1: 0.45, seed: seed &+ 4, wave: 30))
        cx.addPath(pen(ellipsePts(c, r * 1.03, r * 1.0, a0: 3.3, a1: 5.2, n: 30, wob: 0.05, seed: seed &+ 1), 2.4 * s, t0: 0.4, t1: 0.4, seed: seed &+ 5, wave: 30))
        cx.fillPath()
    }
    // the icon: a heavier, darker nib than the ring, solid enough to read at arm's length
    p.ink(CGRect(x: c.x - r * 1.5, y: c.y - r * 1.5, width: r * 3, height: r * 3), col: RGB(0.15, 0.15, 0.30), density: 1.35, dry: 0.12, shift: false) { cx in
        icon(cx, c, r)
        cx.fillPath()
    }
}

/// The shadow a control casts on the meadow: a transparent cool violet laid down and to the right (the sun is upper
/// left), granulating over the green, hard-edged where it dried and lighter where it runs out.
func paintPadShadow(_ p: Painter, _ c: CGPoint, _ r: CGFloat, seed: Int32) {
    let cx = Double(c.x), rd = Double(r)
    p.washPath(blob(P(c.x + 0.2 * r, c.y + 0.5 * r), r * 1.18, r * 0.62, wob: 0.14, rot: 0.06, seed: seed),
               Wash(pig: RGB(0.74, 0.70, 0.96), pig2: RGB(0.70, 0.72, 0.94), mixScale: rd * 0.6, density: 0.4, edge: 1.6, edgeR: 4, wobble: 5,
                    wobbleScale: 20, gran: 0.9, bloom: 0.35, bloomScale: rd * 0.5, backrun: 0.3, backrunScale: rd * 0.5, shade: 0, seed: seed,
                    sparkle: 0.2, densityFn: { x, _ in 0.55 + 0.45 * smooth(cx - rd, cx + rd * 0.6, x) }))
}

func paintUI(_ p: Painter, _ L: Layout) {
    let s = S(p)
    let r = L.ui
    let lw = 8.4 * s * (L.phone ? 1.3 : 1)        // icon pen weight
    let hw = 12 * s * (L.phone ? 1.3 : 1)         // home icon: a heavier nib, it must read at a glance
    // home, top-left. On iPhone both top controls are at least 60 pt across (96 px radius @3x).
    let hr = L.phone ? 96 : r * 0.8
    let pr = L.phone ? 96 : r
    paintButton(p, P(L.padX + hr, L.padTop + hr), hr, RGB(0.80, 0.90, 0.68), seed: 300) { cx, c, r in
        let k = r * 0.62
        cx.addPath(pen([P(c.x - k, c.y - 0.02 * k), P(c.x, c.y - 0.92 * k), P(c.x + k, c.y - 0.02 * k)], hw * 1.1, t0: 0.12, t1: 0.15, minW: 0.3, seed: 1, breaks: false, wave: 9))
        cx.addPath(pen([P(c.x - 0.7 * k, c.y - 0.25 * k), P(c.x - 0.72 * k, c.y + 0.8 * k), P(c.x + 0.72 * k, c.y + 0.8 * k), P(c.x + 0.7 * k, c.y - 0.25 * k)],
                       hw, t0: 0.15, t1: 0.2, minW: 0.3, seed: 2, breaks: false, wave: 9))
        cx.addPath(pen([P(c.x - 0.18 * k, c.y + 0.78 * k), P(c.x - 0.18 * k, c.y + 0.22 * k), P(c.x + 0.18 * k, c.y + 0.22 * k), P(c.x + 0.18 * k, c.y + 0.78 * k)],
                       hw * 0.8, t0: 0.15, t1: 0.15, minW: 0.3, seed: 3, breaks: false, wave: 9))
    }
    // pause (playing now), top-right
    let pc = P(L.W - L.padX - pr, L.padTop + pr)
    paintButton(p, pc, pr, RGB(0.84, 0.88, 0.96), dens: 0.85, seed: 310) { cx, c, r in
        for (i, dx) in ([-0.24, 0.24] as [CGFloat]).enumerated() {
            cx.addPath(pen([P(c.x + dx * r, c.y - 0.42 * r), P(c.x + dx * r + 1, c.y), P(c.x + dx * r, c.y + 0.42 * r)], 0.2 * r, t0: 0.08, t1: 0.14, minW: 0.5, seed: Int32(5 + i), breaks: false, wave: 30))
        }
    }
    // each control casts a soft cool shadow on the grass
    for i in 0..<4 {
        let c = P(L.padX + r * 1.15 + CGFloat(i) * r * 3.1, L.H - L.padBottom - r)
        paintPadShadow(p, c, i == 1 ? r * 1.1 : r, seed: 380 + Int32(i) * 5)
    }
    let tr = r * 0.95
    let tc = P(L.W - L.padX - tr * 1.05, L.H - L.padBottom - tr)
    paintPadShadow(p, tc, tr, seed: 400)
    // seed tray, bottom-left: four colours = four instruments = four flowers
    let kinds: [(RGB, Kind)] = [(RED, .tulip), (BLUE, .bell), (YELLOW, .daffodil), (VIOLET, .aster)]
    for (i, (col, kind)) in kinds.enumerated() {
        let c = P(L.padX + r * 1.15 + CGFloat(i) * r * 3.1, L.H - L.padBottom - r)
        let sel = kind == .bell
        // the chosen instrument is a size bigger, ringed, and at full strength; the others wait a shade quieter
        let rb = sel ? r * 1.1 : r
        paintButton(p, c, rb, col, selected: sel, dens: sel ? 1.0 : 0.72, seed: 320 + Int32(i) * 10) { cx, c, r in
            let k = r * 0.6                                   // icon fills ~60% of the button
            switch kind {
            case .tulip: // drum: shell, top, lacing, one stick resting across
                cx.addPath(pen(ellipsePts(P(c.x, c.y - 0.42 * k), k * 0.95, k * 0.36, n: 40, wob: 0.04, seed: 1), lw, t0: 0.3, t1: 0.4, minW: 0.12, seed: 1, wave: 9))
                cx.addPath(pen([P(c.x - k * 0.95, c.y - 0.42 * k), P(c.x - k * 0.92, c.y + 0.5 * k)], lw, t0: 0.1, t1: 0.2, minW: 0.12, seed: 2, breaks: false, wave: 9))
                cx.addPath(pen([P(c.x + k * 0.95, c.y - 0.42 * k), P(c.x + k * 0.92, c.y + 0.5 * k)], lw * 1.2, t0: 0.1, t1: 0.2, minW: 0.12, seed: 3, breaks: false, wave: 9))
                cx.addPath(pen(ellipsePts(P(c.x, c.y + 0.5 * k), k * 0.92, k * 0.36, a0: 0, a1: .pi, n: 24), lw * 1.2, t0: 0.35, t1: 0.4, minW: 0.12, seed: 4, breaks: false, wave: 9))
                cx.addPath(pen([P(c.x - 0.75 * k, c.y - 0.12 * k), P(c.x - 0.38 * k, c.y + 0.68 * k), P(c.x, c.y - 0.08 * k), P(c.x + 0.38 * k, c.y + 0.68 * k), P(c.x + 0.75 * k, c.y - 0.12 * k)],
                               lw * 0.6, t0: 0.3, t1: 0.4, minW: 0.12, seed: 5, breaks: false, wave: 9))
                cx.addPath(pen([P(c.x - 0.1 * k, c.y - 0.62 * k), P(c.x + 0.6 * k, c.y - 1.1 * k), P(c.x + 0.98 * k, c.y - 1.32 * k)], lw * 0.9, t0: 0.3, t1: 0.45, minW: 0.12, seed: 6, breaks: false, wave: 9))
                cx.addPath(blob(P(c.x + 1.0 * k, c.y - 1.34 * k), 0.16 * k, 0.15 * k, wob: 0.2, seed: 7))
            case .bell: // hand bell: outlined dome, lip, handle, clapper
                cx.addPath(pen(cubic(P(c.x - 0.82 * k, c.y + 0.5 * k), P(c.x - 0.5 * k, c.y + 0.2 * k), P(c.x - 0.72 * k, c.y - 0.85 * k), P(c.x, c.y - 0.85 * k), 20),
                               lw, t0: 0.2, t1: 0.1, minW: 0.12, seed: 8, breaks: false, wave: 9))
                cx.addPath(pen(cubic(P(c.x, c.y - 0.85 * k), P(c.x + 0.72 * k, c.y - 0.85 * k), P(c.x + 0.5 * k, c.y + 0.2 * k), P(c.x + 0.82 * k, c.y + 0.5 * k), 20),
                               lw * 1.3, t0: 0.1, t1: 0.2, minW: 0.12, seed: 9, breaks: false, wave: 9))
                cx.addPath(pen([P(c.x - 0.9 * k, c.y + 0.52 * k), P(c.x, c.y + 0.58 * k), P(c.x + 0.9 * k, c.y + 0.5 * k)], lw * 1.1, t0: 0.35, t1: 0.4, minW: 0.12, seed: 10, breaks: false, wave: 9))
                cx.addPath(pen([P(c.x, c.y - 0.86 * k), P(c.x + 0.02 * k, c.y - 1.1 * k), P(c.x, c.y - 1.3 * k)], lw * 1.3, t0: 0.3, t1: 0.45, minW: 0.12, seed: 11, breaks: false, wave: 9))
                cx.addPath(blob(P(c.x + 0.05 * k, c.y + 0.82 * k), 0.2 * k, 0.18 * k, wob: 0.2, seed: 12))
                cx.addPath(pen([P(c.x - 1.2 * k, c.y - 0.35 * k), P(c.x - 1.05 * k, c.y - 0.1 * k)], lw * 0.6, t0: 0.2, t1: 0.6, seed: 13, breaks: false))
                cx.addPath(pen([P(c.x + 1.2 * k, c.y - 0.35 * k), P(c.x + 1.05 * k, c.y - 0.1 * k)], lw * 0.6, t0: 0.2, t1: 0.6, seed: 14, breaks: false))
            case .daffodil: // trumpet: big flared bell, tube, three valves, mouthpiece
                cx.addPath(pen([P(c.x - 1.15 * k, c.y + 0.2 * k), P(c.x + 0.2 * k, c.y + 0.2 * k)], lw, t0: 0.1, t1: 0.05, minW: 0.12, seed: 15, breaks: false, wave: 9))
                cx.addPath(pen([P(c.x - 0.85 * k, c.y + 0.55 * k), P(c.x + 0.25 * k, c.y + 0.55 * k)], lw * 0.8, t0: 0.1, t1: 0.05, minW: 0.12, seed: 16, breaks: false, wave: 9))
                cx.addPath(pen(cubic(P(c.x - 0.85 * k, c.y + 0.55 * k), P(c.x - 1.1 * k, c.y + 0.55 * k), P(c.x - 1.1 * k, c.y + 0.2 * k), P(c.x - 0.9 * k, c.y + 0.2 * k), 8),
                               lw * 0.8, t0: 0.3, t1: 0.4, minW: 0.12, seed: 17, breaks: false, wave: 9))
                cx.addPath(pen(cubic(P(c.x + 0.15 * k, c.y + 0.2 * k), P(c.x + 0.6 * k, c.y + 0.15 * k), P(c.x + 0.9 * k, c.y - 0.2 * k), P(c.x + 1.05 * k, c.y - 0.5 * k), 14),
                               lw * 1.2, t0: 0.05, t1: 0.1, minW: 0.12, seed: 18, breaks: false, wave: 9))
                cx.addPath(pen(cubic(P(c.x + 0.2 * k, c.y + 0.55 * k), P(c.x + 0.6 * k, c.y + 0.6 * k), P(c.x + 0.9 * k, c.y + 0.9 * k), P(c.x + 1.05 * k, c.y + 1.15 * k), 14),
                               lw * 1.2, t0: 0.05, t1: 0.1, minW: 0.12, seed: 19, breaks: false, wave: 9))
                cx.addPath(pen(ellipsePts(P(c.x + 1.08 * k, c.y + 0.33 * k), 0.16 * k, 0.84 * k, rot: 0.08, n: 30, wob: 0.05, seed: 3), lw, t0: 0.3, t1: 0.4, minW: 0.12, seed: 20, breaks: false, wave: 9))
                for (j, vx) in ([-0.55, -0.25, 0.05] as [CGFloat]).enumerated() {
                    cx.addPath(pen([P(c.x + vx * k, c.y + 0.18 * k), P(c.x + vx * k, c.y - 0.3 * k)], lw * 0.9, t0: 0.3, t1: 0.45, minW: 0.12, seed: 21 + Int32(j), breaks: false, wave: 9))
                    cx.addPath(blob(P(c.x + vx * k, c.y - 0.38 * k), 0.11 * k, 0.07 * k, wob: 0.2, seed: 24 + Int32(j)))
                }
                cx.addPath(blob(P(c.x - 1.2 * k, c.y + 0.2 * k), 0.08 * k, 0.15 * k, wob: 0.2, seed: 27))
            case .aster: // xylophone: a fan of bars on two rails, with a mallet
                cx.addPath(pen([P(c.x - 1.05 * k, c.y - 0.55 * k), P(c.x + 1.0 * k, c.y - 0.2 * k)], lw * 0.7, t0: 0.3, t1: 0.4, minW: 0.12, seed: 28, breaks: false, wave: 9))
                cx.addPath(pen([P(c.x - 1.05 * k, c.y + 0.75 * k), P(c.x + 1.0 * k, c.y + 0.35 * k)], lw * 0.7, t0: 0.3, t1: 0.4, minW: 0.12, seed: 29, breaks: false, wave: 9))
                for j in 0..<5 {
                    let bx = c.x - 0.82 * k + CGFloat(j) * 0.42 * k
                    let topY = c.y - (0.72 - CGFloat(j) * 0.07) * k, botY = c.y + (0.92 - CGFloat(j) * 0.1) * k
                    cx.addPath(pen(ellipsePts(P(bx, (topY + botY) / 2), 0.15 * k, (botY - topY) / 2, n: 30, wob: 0.06, seed: 30 + Int32(j)), lw * 0.7, t0: 0.3, t1: 0.45, minW: 0.12, seed: 30 + Int32(j), breaks: false, wave: 9))
                }
                cx.addPath(pen([P(c.x + 0.55 * k, c.y + 1.15 * k), P(c.x + 0.95 * k, c.y + 0.1 * k), P(c.x + 1.18 * k, c.y - 0.55 * k)], lw * 0.8, t0: 0.3, t1: 0.45, minW: 0.12, seed: 36, breaks: false, wave: 9))
                cx.addPath(blob(P(c.x + 1.22 * k, c.y - 0.68 * k), 0.2 * k, 0.2 * k, wob: 0.2, seed: 37))
            }
        }
        // the matching colour inside the xylophone bars, a few drops of each
        if kind == .aster {
            let k = r * 0.6
            let rainbow = [RED, ORANGE, YELLOW, RGB(0.6, 0.82, 0.5), BLUE]
            for j in 0..<5 {
                let bx = c.x - 0.82 * k + CGFloat(j) * 0.42 * k
                let topY = c.y - (0.72 - CGFloat(j) * 0.07) * k, botY = c.y + (0.92 - CGFloat(j) * 0.1) * k
                p.washPath(blob(P(bx + 2 * s, (topY + botY) / 2 + 2 * s), 0.12 * k, (botY - topY) / 2 * 0.9, wob: 0.1, seed: 60 + Int32(j)),
                           Wash(pig: rainbow[j].mix(PAPER, 0.1), density: 0.8, edge: 1.4, edgeR: 2, wobble: 1, gran: 0.2, bloom: 0, shade: 0, seed: 60 + Int32(j)))
            }
        }
        // the flower this instrument plants: a badge of one size for every button, seated on the upper-left of the
        // button's outer edge (the chosen one's ring), on a small halo of bare paper
        let outer = sel ? rb * 1.38 : rb * 1.03
        let br = r * 0.4
        let ba = -CGFloat.pi * 0.75, bd = outer + br * 0.35
        let fc = P(c.x + cos(ba) * bd, c.y + sin(ba) * bd)
        p.lift(blob(fc, br * 1.16, br * 1.12, wob: 0.12, seed: 610 + Int32(i)), 0.95, soft: 2)
        paintHead(p, P(fc.x, fc.y + (kind == .tulip ? 0.08 * br : 0)), kind, seed: 600 + Int32(i) * 7, size: br * 0.95 / (58 * s * FS),
                  inkDensity: 0.8, cool: 0.35, jitter: false)
    }
    // tempo, bottom-right: a real button with the snail painted in it (slow); tapping would wake a hare
    paintButton(p, tc, tr, RGB(0.80, 0.90, 0.68), dens: 0.85, seed: 360) { _, _, _ in }
    paintSnail(p, P(tc.x - 22 * tr / 84 - 6 * s, tc.y + 40 * tr / 84), k: 0.7 * tr / 84)
}

// MARK: - Foreground details

func paintForeground(_ p: Painter, _ L: Layout) {
    let s = S(p)
    let W = L.W, H = L.H
    let uiRight = L.padX + L.ui * (1.15 + 3.1 * 3 + 2.2), uiTop = L.H - L.padBottom - L.ui * 3.3
    func inUI(_ x: CGFloat, _ y: CGFloat) -> Bool { (x < uiRight || x > L.W - L.padX - L.ui * 3.2) && y > uiTop }
    func onLane(_ x: CGFloat, _ y: CGFloat) -> Bool {
        guard let lp = lanePath else { return false }
        return lp.contains(P(x, y)) || lp.contains(P(x + 40 * s, y)) || lp.contains(P(x - 40 * s, y))
    }
    let tooth = p.paper, pw = p.w
    // a few tall blades right at the front, crisp ink and wash: each a single confident stroke with a hard,
    // pooled edge, a lighter lit side and a pen line down one side. They push the garden back without crowding the snail.
    let fx0 = W * 0.73
    for k in 0..<6 {
        let bx = fx0 + CGFloat(k) * W * 0.016 + CGFloat(hash2(Int32(k), 1, 480) - 0.5) * 24 * s
        let hgt = H * CGFloat(0.07 + 0.07 * hash2(Int32(k), 2, 480)) * (L.phone ? 1.1 : 1)
        let lean = CGFloat(hash2(Int32(k), 3, 480) - 0.45) * 0.9 * hgt
        let base = P(bx, H - 30 * s)
        let pts = cubic(base, P(bx + lean * 0.05, base.y - hgt * 0.45), P(bx + lean * 0.55, base.y - hgt * 0.85), P(bx + lean, base.y - hgt), 24)
        let col = [RGB(0.42, 0.60, 0.32), RGB(0.52, 0.66, 0.30), RGB(0.40, 0.56, 0.42)][k % 3]
        let blade = brush(pts, (13 + 7 * CGFloat(hash2(Int32(k), 4, 480))) * s, t0: 0.02, t1: 0.92, minW: 0.03, seed: 480 + Int32(k), vary: 0.3)
        p.washPath(blade, Wash(pig: col, pig2: col.mix(LEAFLIGHT, 0.4), mixScale: 30, density: 0.9, edge: 2.0, edgeR: 3, wobble: 1.2, wobbleScale: 10,
                               gran: 0.4, bloom: 0.3, bloomScale: 24, shade: 0.5, seed: 481 + Int32(k), sparkle: 0.3))
        p.ink(blade.boundingBoxOfPath.insetBy(dx: -12, dy: -12), density: 0.6) { cx in
            cx.addPath(pen(pts.map { P($0.x + 4 * s, $0.y) }, 2.8 * s, t0: 0.05, t1: 0.7, seed: 490 + Int32(k), breaks: hash2(Int32(k), 5, 480) > 0.5))
            cx.fillPath()
        }
    }
    // grass: loose dry-brush flicks gathered in clumps, never one stamp repeated. Every tuft has its own size, lean,
    // blade count and green; a few carry a flick of the pen.
    let greens = [RGB(0.52, 0.70, 0.36), RGB(0.62, 0.76, 0.34), RGB(0.42, 0.62, 0.48), RGB(0.58, 0.68, 0.42), RGB(0.70, 0.80, 0.40)]
    var clumps: [CGPoint] = []
    var i: Int32 = 0
    while clumps.count < (L.phone ? 12 : 14) && i < 600 {
        let x = W * CGFloat(0.05 + 0.90 * hash2(i, 1, 404))
        let top = L.crest(x)
        let y = top + 60 * s + (H - top - 120 * s) * CGFloat(pow(hash2(i, 2, 404), 0.8))
        i += 1
        if onLane(x, y) || inUI(x, y) || inUI(x - 80 * s, y) || inUI(x + 80 * s, y) { continue }
        if abs(x - L.cols[L.emptyCol]) < 150 * s * FS && y < L.crest(x) + 120 * s { continue }
        if x > fx0 - 60 * s && y > H * 0.86 { continue }
        if clumps.contains(where: { hypot($0.x - x, $0.y - y) < 200 * s }) { continue }
        clumps.append(P(x, y))
    }
    var ti: Int32 = 0
    for (ci, c) in clumps.enumerated() {
        let m = 2 + Int(hash2(Int32(ci), 1, 409) * 3)
        for q in 0..<m {
            ti += 1
            let t = P(c.x + CGFloat(hash2(ti, 1, 410) - 0.5) * 120 * s, c.y + CGFloat(hash2(ti, 2, 410) - 0.5) * 30 * s)
            if onLane(t.x, t.y) || inUI(t.x, t.y) { continue }
            let depth = (t.y - L.crest(t.x)) / (H - L.crest(t.x))
            let k = (0.55 + 0.8 * depth) * s * CGFloat(0.6 + 0.8 * hash2(ti, 3, 410)) * (q == 0 ? 1.15 : 1)
            let n = 2 + Int(hash2(ti, 4, 410) * 5)
            let lean = CGFloat(hash2(ti, 5, 410) - 0.5) * 1.2
            let blades = CGMutablePath()
            var bladePts: [[CGPoint]] = []
            for j in 0..<n {
                let f = n > 1 ? CGFloat(j) / CGFloat(n - 1) - 0.5 : 0
                let hgt = (30 + 40 * CGFloat(hash2(ti, Int32(j), 405))) * k * (1 - abs(f) * 0.5)
                let bx = t.x + f * 26 * k + CGFloat(hash2(ti, Int32(j), 407) - 0.5) * 8 * k
                let bend = (f * 0.8 + lean) * hgt + CGFloat(hash2(ti, Int32(j), 406) - 0.5) * 16 * k
                let pts = cubic(P(bx, t.y), P(bx + bend * 0.1, t.y - hgt * 0.45), P(bx + bend * 0.55, t.y - hgt * 0.85), P(bx + bend, t.y - hgt), 10)
                bladePts.append(pts)
                blades.addPath(brush(pts, (5 + 4 * CGFloat(hash2(ti, Int32(j), 408))) * k, t0: 0.02, t1: 0.95, minW: 0.04, seed: ti &* 10 &+ Int32(j), vary: 0.6))
            }
            let g = greens[Int(hash2(ti, 6, 410) * 5) % 5]
            p.washPath(blades, Wash(pig: g, pig2: g.mix(LEAFLIGHT, 0.35), mixScale: 16, density: 0.75, edge: 1.0, edgeR: 2, wobble: 1,
                                    wobbleScale: 8, gran: 0.3, bloom: 0.3, bloomScale: 14, shade: 0, seed: 410 + ti, sparkle: 0,
                                    densityFn: { x, y in
                                        let tt = Double(tooth[Int(y) * pw + Int(x)]) - 0.5
                                        return 0.35 + 0.65 * smooth(-0.12, 0.05, tt)
                                    }))
            if hash2(ti, 7, 404) < 0.3 {
                p.ink(blades.boundingBoxOfPath.insetBy(dx: -10, dy: -10), density: 0.45) { cx in
                    cx.addPath(pen(bladePts[n / 2], 2.6 * k, t0: 0.05, t1: 0.8, seed: ti, breaks: false)); cx.fillPath()
                }
            }
        }
    }
    // daisies: crisp dots of bare paper with a yellow eye
    var placed = 0
    i = 0
    while placed < (L.phone ? 12 : 15) && i < 300 {
        let x = W * CGFloat(0.04 + 0.92 * hash2(i, 5, 505))
        let top = L.crest(x)
        let y = top + 70 * s + (H - top - 110 * s) * CGFloat(hash2(i, 6, 505))
        let r = (6 + 4 * CGFloat(hash2(i, 7, 505))) * s * (0.7 + 0.6 * (y - top) / (H - top))
        i += 1
        if let lp = lanePath, lp.contains(P(x, y)) { continue }
        if inUI(x, y) { continue }
        p.lift(blob(P(x, y), r, r * 0.9, wob: 0.3, seed: i), 1.0, soft: 0)
        p.washPath(circle(P(x + r * 0.15, y + r * 0.1), r * 0.36),
                   Wash(pig: i % 4 == 0 ? PINK : OCHRE, density: 0.85, edge: 1, edgeR: 1, wobble: 0.5, gran: 0.2, bloom: 0, shade: 0, seed: 520 + i))
        placed += 1
    }
}

/// The snail: the slowest listener in the garden, drawn at scale k round a foot point sc.
func paintSnail(_ p: Painter, _ sc: CGPoint, k: CGFloat) {
    let shell = blob(P(sc.x + 10 * k, sc.y - 44 * k), 44 * k, 42 * k, wob: 0.06, seed: 3)
    let bodyP = CGMutablePath()
    bodyP.move(to: P(sc.x - 70 * k, sc.y + 2 * k))
    bodyP.addCurve(to: P(sc.x + 66 * k, sc.y - 30 * k), control1: P(sc.x - 20 * k, sc.y + 10 * k), control2: P(sc.x + 50 * k, sc.y + 4 * k))
    bodyP.addCurve(to: P(sc.x + 90 * k, sc.y - 64 * k), control1: P(sc.x + 74 * k, sc.y - 46 * k), control2: P(sc.x + 80 * k, sc.y - 62 * k))
    bodyP.addCurve(to: P(sc.x + 92 * k, sc.y - 6 * k), control1: P(sc.x + 110 * k, sc.y - 64 * k), control2: P(sc.x + 108 * k, sc.y - 20 * k))
    bodyP.addCurve(to: P(sc.x - 70 * k, sc.y + 2 * k), control1: P(sc.x + 60 * k, sc.y + 14 * k), control2: P(sc.x - 30 * k, sc.y + 16 * k))
    p.lift(bodyP, 0.9, soft: 1); p.lift(shell, 0.95, soft: 1)
    p.washPath(bodyP, Wash(pig: RGB(0.94, 0.84, 0.72), density: 0.75, edge: 1.4, edgeR: 4, wobble: 2, gran: 0.4, bloom: 0.3, bloomScale: 20, shade: 0.9, seed: 601))
    p.washPath(shell, Wash(pig: RGB(0.92, 0.64, 0.46), pig2: RGB(0.96, 0.78, 0.50), mixScale: 25, density: 0.8, edge: 1.5, edgeR: 5, wobble: 2, wobbleScale: 12,
                           gran: 0.8, bloom: 0.4, bloomScale: 20, backrun: 0.6, backrunScale: 30, shade: 1.0, seed: 602))
    p.ink(CGRect(x: sc.x - 90 * k, y: sc.y - 120 * k, width: 230 * k, height: 160 * k), col: RGB(0.15, 0.15, 0.30), density: 1.35, dry: 0.12, shift: false) { cx in
        let wk: CGFloat = 1.4                    // a heavier nib: the icon must read at arm's length
        var sp: [CGPoint] = []
        for i in 0...60 { let t = CGFloat(i) / 60; let a = t * 2.6 * .pi; let rr = 40 * k * (1 - t * 0.85)
            sp.append(P(sc.x + 12 * k + cos(a + 1.2) * rr, sc.y - 42 * k + sin(a + 1.2) * rr)) }
        cx.addPath(pen(sp, 9.0 * k * wk, t0: 0.1, t1: 0.4, seed: 1))
        cx.addPath(pen(cubic(P(sc.x - 70 * k, sc.y + 2 * k), P(sc.x - 20 * k, sc.y + 12 * k), P(sc.x + 50 * k, sc.y + 8 * k), P(sc.x + 92 * k, sc.y - 6 * k), 20), 8.0 * k * wk, t0: 0.3, t1: 0.1, seed: 2))
        cx.addPath(pen(cubic(P(sc.x + 92 * k, sc.y - 6 * k), P(sc.x + 108 * k, sc.y - 20 * k), P(sc.x + 108 * k, sc.y - 60 * k), P(sc.x + 88 * k, sc.y - 64 * k), 16), 8.0 * k * wk, t0: 0.1, t1: 0.4, seed: 3))
        cx.addPath(pen(cubic(P(sc.x + 86 * k, sc.y - 62 * k), P(sc.x + 84 * k, sc.y - 80 * k), P(sc.x + 82 * k, sc.y - 92 * k), P(sc.x + 78 * k, sc.y - 100 * k), 10), 5.6 * k * wk, t0: 0.1, t1: 0.1, minW: 0.4, seed: 4, breaks: false))
        cx.addPath(pen(cubic(P(sc.x + 96 * k, sc.y - 60 * k), P(sc.x + 100 * k, sc.y - 80 * k), P(sc.x + 104 * k, sc.y - 92 * k), P(sc.x + 110 * k, sc.y - 98 * k), 10), 5.6 * k * wk, t0: 0.1, t1: 0.1, minW: 0.4, seed: 5, breaks: false))
        cx.addPath(blob(P(sc.x + 78 * k, sc.y - 102 * k), 7 * k, 7 * k, wob: 0.2, seed: 6)); cx.addPath(blob(P(sc.x + 111 * k, sc.y - 100 * k), 7 * k, 7 * k, wob: 0.2, seed: 7))
        cx.addPath(blob(P(sc.x + 96 * k, sc.y - 40 * k), 6 * k, 6.5 * k, wob: 0.2, seed: 8))
        cx.addPath(pen(cubic(P(sc.x + 90 * k, sc.y - 26 * k), P(sc.x + 94 * k, sc.y - 21 * k), P(sc.x + 100 * k, sc.y - 21 * k), P(sc.x + 103 * k, sc.y - 26 * k), 8), 5.6 * k * wk, seed: 6, breaks: false))
        cx.fillPath()
    }
}

// MARK: - Compose

func render(_ L: Layout, _ out: String) {
    let p = Painter(Int(L.W), Int(L.H))
    let s = S(p)
    GS = s
    FS = L.phone ? 1.32 : 1.25
    p.inkCount = 0
    lanePath = nil
    paintSky(p, L)
    paintDistance(p, L)
    paintHill(p, L)
    paintLane(p, L)

    func spot(_ pl: Plant) -> (base: CGPoint, head: CGPoint) {
        let bx = L.cols[pl.col] + CGFloat(hash2(Int32(pl.col), 1, 33) - 0.5) * 24 * s
        let hx = L.cols[pl.col]
        return (P(bx, L.crest(bx) + 14 * s), P(hx, staveY(L, pl.level, hx, s)))
    }
    func stemTop(_ pl: Plant) -> CGPoint {
        let head = spot(pl).head
        return pl.kind == .bell ? P(head.x, head.y - 48 * s * FS) : P(head.x, head.y + 38 * s * FS)
    }
    let nowPl = L.plant(at: L.playCol)!
    let nowHead = spot(nowPl).head
    // the bee hovers half a body clear of the bluebell's hooked stem, so it reads as itself
    let beeSize: CGFloat = L.phone ? 1.3 : 1.35
    let bee = P(nowHead.x - 45 * s, nowHead.y - (L.phone ? 268 : 300) * s * FS / 1.25)
    let beeTail = rotPt(P(bee.x - 98 * s * beeSize, bee.y + 12 * s * beeSize), bee, -0.18)

    // the stave goes behind everything that grows: mask out every head and stem (and the bee and the seedling)
    flowerMask = p.blur(p.mask(0, 0, p.w, p.h) { c in
        for (i, pl) in L.plants.enumerated() {
            let (base, head) = spot(pl)
            let st = stemPoints(base, stemTop(pl), crook: pl.kind == .bell, seed: Int32(i * 37 + 5), s: s * FS)
            c.setLineWidth(30 * s * FS)
            c.addLines(between: st); c.strokePath()
            c.addPath(circle(head, 64 * s * FS * (pl.col == L.playCol ? 1.1 : 1))); c.fillPath()
        }
        c.addPath(circle(P(bee.x + 10 * s, bee.y - 30 * s), 110 * s)); c.fillPath()
        let ex = L.cols[L.emptyCol], ey = L.crest(ex) + 34 * s, sf = s * FS
        c.addPath(circle(P(ex + 70 * sf - 14 * sf * 1.35, ey - 236 * sf - 60 * sf * 1.35), 52 * sf)); c.fillPath()
        c.addPath(circle(P(ex + 70 * sf, ey - 236 * sf + 22 * sf * 1.35), 50 * sf)); c.fillPath()
    }, p.w, p.h, Int(5 * s))
    flowerMaskW = p.w
    paintStave(p, L)

    // the focal bloom: a pale lemon dropped wet-in-wet behind the singing flower and the bee. No lifting and no
    // hard edge: it glazes over the sky and the stave, so the lines and the paper's tooth show through it
    let gc = P(bee.x + 20 * s, bee.y + 60 * s)
    let gx = Double(gc.x), gy = Double(gc.y), grx = Double(230 * s), gry = Double(280 * s)
    p.wash(CGRect(x: gc.x - 300 * s, y: gc.y - 340 * s, width: 600 * s, height: 680 * s),
           Wash(pig: RGB(1.0, 0.90, 0.62), pig2: RGB(1.0, 0.94, 0.72), mixScale: 90, density: 0.5, edge: 0, wobble: 0, gran: 0.05,
                bloom: 0.4, bloomScale: 90, backrun: 0.35, backrunScale: 120, shade: 0, seed: 67, sparkle: 0.3,
                densityFn: { x, y in
                    let wob = 0.85 + 0.3 * fbm(x / 110, y / 110, 68, 3)
                    let d = (pow((x - gx) / grx, 2) + pow((y - gy) / gry, 2)) / (wob * wob)
                    return exp(-d * 2.6)
                })) { c in c.fill(CGRect(x: gc.x - 300 * s, y: gc.y - 340 * s, width: 600 * s, height: 680 * s)) }

    // each flower sits on its rung of the stave
    for (i, pl) in L.plants.enumerated() {
        paintNoteSeat(p, L, spot(pl).head, level: pl.level, colour(pl.kind), seed: 940 + Int32(i))
    }
    for (i, pl) in L.plants.enumerated() {
        paintStemAndLeaves(p, L, spot(pl).base, stemTop(pl), crook: pl.kind == .bell, seed: Int32(i * 37 + 5))
    }
    // sound rings: only on the flower that is sounding now
    for (i, pl) in L.plants.enumerated() where pl.col == L.playCol {
        paintRipples(p, spot(pl).head, colour(pl.kind), strength: 1.0, rings: 3, seed: Int32(i))
    }
    for (i, pl) in L.plants.enumerated() {
        paintHead(p, spot(pl).head, pl.kind, seed: Int32(i * 53 + 7), size: pl.col == L.playCol ? 1.1 : 1.0)
    }
    paintPlanting(p, L)

    // the bee's flight so far: one confident dashed pen line over a warm wash, in from the left, over every flower it
    // has played (rising and falling with the tune) to where it hovers now. Each flower it played left a splash
    // of its own colour on the trail.
    // a warm glow round the bee, dropped wet: it lifts the bee off the busy sky and marks it as the one to watch
    let bxd = Double(bee.x), byd = Double(bee.y), brd = Double(150 * s * beeSize)
    p.lift(blob(P(bee.x, bee.y - 20 * s), 150 * s * beeSize, 130 * s * beeSize, wob: 0.25, seed: 41), 0.35, soft: Int(40 * s))
    p.wash(CGRect(x: bee.x - 220 * s * beeSize, y: bee.y - 220 * s * beeSize, width: 440 * s * beeSize, height: 440 * s * beeSize),
           Wash(pig: RGB(1.0, 0.90, 0.58), pig2: RGB(1.0, 0.94, 0.70), mixScale: 40, density: 0.5, edge: 0, wobble: 0, gran: 0.1,
                bloom: 0.3, bloomScale: 40, backrun: 0.5, backrunScale: 60 * Double(s), shade: 0, seed: 42, sparkle: 0,
                densityFn: { x, y in
                    let d = hypot(x - bxd, (y - byd + 20 * Double(s)) * 1.15) / brd * (0.9 + 0.2 * fbm(x / 50, y / 50, 43, 2))
                    return exp(-pow(d / 0.85, 2) * 1.6)
                })) { c in c.fill(CGRect(x: bee.x - 220 * s * beeSize, y: bee.y - 220 * s * beeSize, width: 440 * s * beeSize, height: 440 * s * beeSize)) }
    var stops: [(CGPoint, RGB)] = []
    for col in 0..<L.playCol {
        guard let pl = L.plant(at: col) else { continue }
        let h = spot(pl).head
        stops.append((P(h.x, h.y - 98 * s * FS), colour(pl.kind)))
    }
    let start = P(L.cols[0] - (L.cols[1] - L.cols[0]) * 0.45, stops[0].0.y + 40 * s)
    // the last leg rises from the last flower in one easy arc and comes in level, straight into the bee's tail
    let last = stops.last!.0
    let tailEnd = P(beeTail.x - 6 * s, beeTail.y + 2 * s)
    let rise = last.y - tailEnd.y
    let leg = cubic(last, P(last.x - 40 * s, last.y - rise * 0.6), P(tailEnd.x - 130 * s, tailEnd.y + 14 * s), tailEnd, 60)
    let trail = catmull([start] + stops.map { $0.0 }, 24) + leg.dropFirst()
    var lens: [CGFloat] = [0]
    for i in 1..<trail.count { lens.append(lens[i - 1] + hypot(trail[i].x - trail[i - 1].x, trail[i].y - trail[i - 1].y)) }
    let tb = poly(trail).boundingBoxOfPath.insetBy(dx: -60 * s, dy: -60 * s)
    p.washPath(brush(trail, 26 * s, t0: 0.12, t1: 0.03, minW: 0.2, seed: 31, vary: 0.5, wStart: 0.55, wave: 90),
               Wash(pig: RGB(1.0, 0.78, 0.46), pig2: RGB(1.0, 0.86, 0.52), mixScale: 60, density: 0.6, edge: 1.4, edgeR: 3, soft: 3, wobble: 3,
                    wobbleScale: 18, gran: 0.1, bloom: 0.4, bloomScale: 40, shade: 0, seed: 32, sparkle: 0.3))
    for (j, (c, col)) in stops.enumerated() {
        let r = 23 * s * FS * CGFloat(0.9 + 0.2 * hash2(Int32(j), 1, 33))
        let sp = CGMutablePath()
        sp.addPath(blob(c, r, r * 0.85, wob: 0.3, rot: CGFloat(hash2(Int32(j), 2, 33)), seed: 150 + Int32(j)))
        for d in 0..<4 {
            let a = CGFloat(hash2(Int32(j), Int32(d), 34)) * 2 * .pi
            let dist = r * (1.35 + 0.6 * CGFloat(hash2(Int32(j), Int32(d), 35)))
            sp.addPath(blob(P(c.x + cos(a) * dist, c.y + sin(a) * dist), r * (0.1 + 0.12 * CGFloat(hash2(Int32(j), Int32(d), 36))),
                            r * 0.12, wob: 0.2, seed: 160 + Int32(j * 4 + d)))
        }
        p.washPath(sp, Wash(pig: col, pig2: col.mix(PAPER, 0.35), mixScale: Double(r) * 0.6, density: 0.85, edge: 2.2, edgeR: 3, wobble: 3,
                            wobbleScale: 10, gran: 0.4, bloom: 0.4, bloomScale: Double(r) * 0.5, backrun: 0.5, backrunScale: Double(r) * 0.7,
                            shade: 0, seed: 170 + Int32(j), sparkle: 0))
    }
    var a = 0, k: Int32 = 0
    let total = lens.last!
    p.ink(tb, col: INDIGO, density: 0.95, dry: 0.4, shift: false) { cx in
        while a < trail.count - 2 {
            let t = lens[a] / total
            let dash = 34 * s, gap = 20 * s
            var b = a + 1
            while b < trail.count - 1 && lens[b] - lens[a] < dash { b += 1 }
            if b > a + 1 {
                cx.addPath(pen(Array(trail[a...b]), (5.0 + 1.5 * t) * s, t0: 0.25, t1: 0.3, minW: 0.3, seed: k, breaks: false))
            }
            var c = b
            while c < trail.count - 1 && lens[c] - lens[b] < gap { c += 1 }
            a = c; k += 1
        }
        cx.fillPath()
    }
    // the notes the garden has just sung: only the last three, older ones higher and paler
    for col in max(0, L.playCol - 3)..<L.playCol {
        guard let pl = L.plant(at: col) else { continue }
        let age = Double(L.playCol - col)
        let x = L.cols[col] + 98 * s * FS / 1.25
        let y = L.levels[pl.level] - (50 + CGFloat(age) * 12) * s * FS / 1.25
        paintNote(p, P(x, y), colour(pl.kind), size: 1.0 * FS / 1.25, rot: CGFloat(hash2(Int32(col), 0, 12) - 0.5) * 0.5,
                  fade: max(0.35, 1 - (age - 1) * 0.28), pair: col % 2 == 1, seed: Int32(col * 10))
    }
    // the note being played right now, bursting from the flower under the bee
    paintNote(p, P(nowHead.x + 118 * s * FS / 1.25, nowHead.y - 70 * s), colour(nowPl.kind), size: 1.2 * FS / 1.25, rot: 0.25, fade: 1.0, pair: false, seed: 99)
    paintBee(p, bee, size: beeSize)
    paintForeground(p, L)
    p.paperBorder(seed: 808)
    paintUI(p, L)
    p.finish(out, quality: 0.70)
}

func layout(_ w: CGFloat, _ h: CGFloat, phone: Bool) -> Layout {
    let n = phone ? 10 : 8
    let x0 = w * (phone ? 0.13 : 0.12), x1 = w * (phone ? 0.87 : 0.88)
    let cols = (0..<n).map { x0 + (x1 - x0) * CGFloat($0) / CGFloat(n - 1) }
    let levels = phone ? (0..<5).map { h * (0.535 - 0.06 * CGFloat($0)) } : (0..<5).map { h * (0.575 - 0.077 * CGFloat($0)) }
    var plants: [Plant] = [
        Plant(col: 0, level: phone ? 1 : 0, kind: .tulip), Plant(col: 1, level: phone ? 3 : 2, kind: .daffodil), Plant(col: 2, level: 4, kind: .aster),
        Plant(col: 3, level: 1, kind: .tulip), Plant(col: 4, level: 3, kind: .bell), Plant(col: 5, level: 2, kind: .aster)]
    let empty: Int
    if phone {
        plants += [Plant(col: 6, level: 4, kind: .daffodil), Plant(col: 8, level: 0, kind: .tulip), Plant(col: 9, level: 2, kind: .bell)]
        empty = 7
    } else {
        plants += [Plant(col: 7, level: 1, kind: .daffodil)]
        empty = 6
    }
    let k = h / 1668
    // safe area: iPad 50 pt on every side (@2x); iPhone landscape clears the Dynamic Island side,
    // the rounded corners and the home indicator (@3x)
    let padX: CGFloat = phone ? 180 : 100, padTop: CGFloat = phone ? 120 : 100, padBottom: CGFloat = phone ? 120 : 100
    let sun = phone ? P(w * 0.255, h * 0.105) : P(w * 0.22, h * 0.155)
    let clouds: [(CGPoint, CGFloat)] = phone
        ? [(P(w * 0.43, h * 0.085), 0.8), (P(w * 0.66, h * 0.07), 0.6), (P(w * 0.80, h * 0.19), 0.75)]
        : [(P(w * 0.40, h * 0.095), 1.0), (P(w * 0.64, h * 0.06), 0.62), (P(w * 0.84, h * 0.17), 0.8)]
    return Layout(W: w, H: h, phone: phone, cols: cols, levels: levels, playCol: 4, plants: plants, emptyCol: empty,
                  ui: (phone ? 84 * 1.3 : 84) * k, padX: padX, padTop: padTop, padBottom: padBottom, sun: sun, clouds: clouds,
                  crestBase: phone ? 0.62 : 0.672)
}

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let which = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "both"
if which != "iphone" { render(layout(2388, 1668, phone: false), outDir + "/ipad.jpg") }
if which != "ipad" { render(layout(2556, 1179, phone: true), outDir + "/iphone.jpg") }
