// StyleFilters.swift - clean geometry in, styled geometry out.
//
// Pipeline for every shape:   clean path  ->  style filter  ->  material function (Material.swift)
// Props are built from clean primitives (circle, blob, leaf, land under a height function). The filter is
// the only place that decides how an EDGE looks; the material decides how a SURFACE looks. Swap both and
// the same props draw in another style.
//
// Every amplitude and step is given in design units and multiplied by `u` (pixels per unit), so the
// look is the same on every stage size.
import CoreGraphics

enum StyleFilter {
    case none
    /// Scissor facets: resample at a jittered step, jitter each kept point, smooth through them.
    /// Worked example values (cut paper): step 46, amp 2.2.
    case handCut(step: CGFloat, amp: CGFloat)
    /// Slow brush-pen wobble: the edge drifts along its normal with low-frequency noise.
    case inkWobble(wavelength: CGFloat, amp: CGFloat)
    /// Waxy crayon: fine, high-frequency roughness. The broken coverage near the edge is the material's job.
    case crayonBreak(amp: CGFloat)
    /// Stencil: thin bridges cut across the shape, as a cut card stencil needs to hold together.
    case stencil(bridges: Int, width: CGFloat)
    /// Pixel art: the shape becomes the union of grid cells whose centres it covers. Draw with antialiasing off.
    case pixelSnap(cell: CGFloat)
    /// Felt: many tiny bumps; pair it with fibres that cross the edge in the material.
    case feltFuzz(step: CGFloat, amp: CGFloat)

    func apply(_ path: CGPath, _ rng: inout RNG, u: CGFloat) -> CGPath {
        switch self {
        case .none:
            return path
        case let .handCut(step, amp):
            return resampleJitter(path, &rng, step: step * u, amp: amp * u, tension: 0.62)
        case let .crayonBreak(amp):
            return resampleJitter(path, &rng, step: 5 * u, amp: amp * u, tension: 0.9)
        case let .feltFuzz(step, amp):
            return resampleJitter(path, &rng, step: step * u, amp: amp * u, tension: 1.0)
        case let .inkWobble(wavelength, amp):
            let seed = Int32(truncatingIfNeeded: rng.next() & 0x7FFF)
            let out = CGMutablePath()
            for ring in densePoints(path, spacing: 3 * u) {
                var acc: CGFloat = 0
                var pts: [CGPoint] = []
                for i in ring.indices {
                    if i > 0 { acc += (ring[i] - ring[i - 1]).length }
                    let prev = ring[(i + ring.count - 1) % ring.count], next = ring[(i + 1) % ring.count]
                    let n = (next - prev).unit.perp
                    let k = CGFloat(vnoise(Float(acc / (wavelength * u)), 0.5, seed)) * 2 - 1
                    if i % 4 == 0 { pts.append(ring[i] + n * (k * amp * u)) }
                }
                out.addPath(smoothPath(pts, closed: true, tension: 1))
            }
            return out
        case let .stencil(bridges, width):
            var shape: CGPath = path
            let box = path.boundingBoxOfPath, c = CGPoint(x: box.midX, y: box.midY)
            let reach = hypot(box.width, box.height)
            for i in 0..<bridges {
                let a = CGFloat(i) / CGFloat(max(bridges, 1)) * .pi + rng.f(-0.25, 0.25)
                let d = CGPoint.polar(a, reach), q = d.unit.perp * (width * u / 2)
                let off = d.unit.perp * rng.f(-0.2, 0.2) * min(box.width, box.height)
                let bar = CGMutablePath()
                bar.addLines(between: [c - d + q + off, c + d + q + off, c + d - q + off, c - d - q + off])
                bar.closeSubpath()
                shape = shape.subtracting(bar)
            }
            return shape
        case let .pixelSnap(cell):
            let s = cell * u, box = path.boundingBoxOfPath
            let out = CGMutablePath()
            var y = floor(box.minY / s) * s
            while y < box.maxY {
                var x = floor(box.minX / s) * s
                while x < box.maxX {
                    if path.contains(CGPoint(x: x + s / 2, y: y + s / 2)) { out.addRect(CGRect(x: x, y: y, width: s, height: s)) }
                    x += s
                }
                y += s
            }
            return out.union(out)        // merge the cells into one outline
        }
    }
}

/// Stitch dashes running a little inside the edge (felt, embroidery, quilted shapes). Stroke the result.
func stitches(_ path: CGPath, inset: CGFloat, dash: CGFloat, gap: CGFloat, u: CGFloat) -> CGPath {
    let out = CGMutablePath()
    for ring in densePoints(path, spacing: 2 * u) where ring.count > 3 {
        let inward: CGFloat = signedArea(ring) > 0 ? 1 : -1     // counter-clockwise ring: the inside is to the left
        let inner = ring.indices.map { i -> CGPoint in
            let prev = ring[(i + ring.count - 1) % ring.count], next = ring[(i + 1) % ring.count]
            return ring[i] + (next - prev).unit.perp * (inset * u * inward)
        }
        out.addPath(smoothPath(inner, closed: true, tension: 1))
    }
    return out.copy(dashingWithPhase: 0, lengths: [dash * u, gap * u])
}

// MARK: geometry helpers

/// Scissor-style resampling (the worked example's hand cut, generalised).
func resampleJitter(_ path: CGPath, _ rng: inout RNG, step: CGFloat, amp: CGFloat, tension: CGFloat) -> CGPath {
    let out = CGMutablePath()
    for ring in densePoints(path, spacing: 4) {
        // Small pieces (eyes, pupils, buttons) keep at least ~14 facets and a gentler wobble, or a step tuned
        // for hills turns them into lopsided polygons. Found by looking at a swatch, not by a test.
        let perimeter = zip(ring, ring.dropFirst()).reduce(CGFloat(0)) { $0 + ($1.1 - $1.0).length }
        let step = min(step, perimeter / 14), amp = min(amp, perimeter / 60)
        var pts: [CGPoint] = [], acc: CGFloat = 0, next: CGFloat = 0
        for i in ring.indices {
            if i > 0 { acc += (ring[i] - ring[i - 1]).length }
            if acc >= next {
                pts.append(ring[i] + CGPoint(x: rng.f(-amp, amp), y: rng.f(-amp, amp)))
                next = acc + step * rng.f(0.6, 1.4)
            }
        }
        if pts.count > 2 { out.addPath(smoothPath(pts, closed: true, tension: tension)) }
    }
    return out
}

/// Flattens a path into closed rings of points about `spacing` apart (lines and curves alike).
func densePoints(_ path: CGPath, spacing: CGFloat) -> [[CGPoint]] {
    var rings: [[CGPoint]] = [], cur: [CGPoint] = [], start = CGPoint.zero, last = CGPoint.zero
    func add(_ b: CGPoint) {
        let n = max(1, Int((b - last).length / spacing))
        for i in 1...n { cur.append(last + (b - last) * (CGFloat(i) / CGFloat(n))) }
        last = b
    }
    path.applyWithBlock { e in
        let q = e.pointee.points
        switch e.pointee.type {
        case .moveToPoint:
            if cur.count > 2 { rings.append(cur) }
            start = q[0]; last = start; cur = [start]
        case .addLineToPoint: add(q[0])
        case .addQuadCurveToPoint:
            let a = last, b = q[0], c = q[1]
            let n = max(4, Int(((b - a).length + (c - b).length) / spacing))
            for i in 1...n { let t = CGFloat(i) / CGFloat(n); add(a * ((1 - t) * (1 - t)) + b * (2 * t * (1 - t)) + c * (t * t)) }
        case .addCurveToPoint:
            let a = last, b = q[0], c = q[1], d = q[2]
            let n = max(4, Int(((b - a).length + (c - b).length + (d - c).length) / spacing))
            for i in 1...n {
                let t = CGFloat(i) / CGFloat(n), s = 1 - t
                add(a * (s * s * s) + b * (3 * s * s * t) + c * (3 * s * t * t) + d * (t * t * t))
            }
        case .closeSubpath: add(start)
        @unknown default: break
        }
    }
    if cur.count > 2 { rings.append(cur) }
    return rings
}

/// Closed Catmull-Rom spline through points. Lower tension = flatter facets.
func smoothPath(_ p: [CGPoint], closed: Bool, tension: CGFloat) -> CGMutablePath {
    let m = CGMutablePath(), n = p.count
    guard n > 2 else { if let f = p.first { m.move(to: f); p.dropFirst().forEach { m.addLine(to: $0) } }; return m }
    func at(_ i: Int) -> CGPoint { closed ? p[((i % n) + n) % n] : p[min(max(i, 0), n - 1)] }
    m.move(to: p[0])
    for i in 0..<(closed ? n : n - 1) {
        let a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2)
        m.addCurve(to: c, control1: b + (c - a) * (tension / 6), control2: c - (d - b) * (tension / 6))
    }
    if closed { m.closeSubpath() }
    return m
}

func signedArea(_ p: [CGPoint]) -> CGFloat {
    var a: CGFloat = 0
    for i in p.indices { let j = (i + 1) % p.count; a += p[i].x * p[j].y - p[j].x * p[i].y }
    return a / 2
}

/// Land as a height function: a few sines at different frequencies. Change the constants per place.
func land(from x0: CGFloat, to x1: CGFloat, bottom: CGFloat, step: CGFloat, _ height: (CGFloat) -> CGFloat) -> CGMutablePath {
    var top: [CGPoint] = []
    var x = x0
    while x < x1 + step { top.append(CGPoint(x: x, y: height(x))); x += step }
    let out = CGMutablePath()
    out.move(to: CGPoint(x: x0, y: bottom))
    out.addLine(to: top[0])
    let curve = smoothPath(top, closed: false, tension: 1)
    curve.applyWithBlock { e in
        if e.pointee.type == .addCurveToPoint {
            out.addCurve(to: e.pointee.points[2], control1: e.pointee.points[0], control2: e.pointee.points[1])
        }
    }
    out.addLine(to: CGPoint(x: top[top.count - 1].x, y: bottom))
    out.closeSubpath()
    return out
}

func blob(_ c: CGPoint, _ r: CGFloat, _ rng: inout RNG, points: Int = 9, wobble: CGFloat = 0.1) -> CGMutablePath {
    let phase = rng.f(0, 2 * .pi)
    return smoothPath((0..<points).map { i in
        c + CGPoint.polar(CGFloat(i) / CGFloat(points) * 2 * .pi + phase, r * rng.f(1 - wobble, 1 + wobble))
    }, closed: true, tension: 1)
}

extension CGPoint {
    static func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: CGPoint, s: CGFloat) -> CGPoint { CGPoint(x: a.x * s, y: a.y * s) }
    var length: CGFloat { hypot(x, y) }
    var unit: CGPoint { let l = max(length, 1e-6); return CGPoint(x: x / l, y: y / l) }
    var perp: CGPoint { CGPoint(x: -y, y: x) }
    static func polar(_ a: CGFloat, _ r: CGFloat) -> CGPoint { CGPoint(x: cos(a) * r, y: sin(a) * r) }
}
