// Marble Machines — concept mockup renderer.
// Everything is drawn by code: procedural wood (value-noise grain), lacquer shading,
// glass marble, soft shadows, one key light from the top-left. No image assets.
//
// Build:  swiftc -O render.swift -o render
// Run:    ./render <output-dir>      (writes ipad.jpg 2388x1668 and iphone.jpg 2556x1179)

import Foundation
import CoreGraphics
import CoreImage
import ImageIO
import AppKit
import UniformTypeIdentifiers

// MARK: - Noise

@inline(__always) func hash2(_ x: Int32, _ y: Int32, _ s: Int32) -> Double {
    var h = UInt32(bitPattern: x &* 374761393 &+ y &* 668265263 &+ s &* 1442695041)
    h = (h ^ (h >> 13)) &* 1274126177
    h = h ^ (h >> 16)
    return Double(h & 0xffffff) / Double(0xffffff)
}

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

@inline(__always) func fbm(_ x: Double, _ y: Double, _ s: Int32, _ oct: Int) -> Double {
    var sum = 0.0, amp = 0.5, f = 1.0, norm = 0.0
    for o in 0..<oct {
        sum += amp * vnoise(x * f, y * f, s &+ Int32(o) &* 17)
        norm += amp; amp *= 0.5; f *= 2.03
    }
    return sum / norm
}

@inline(__always) func clamp01(_ v: Double) -> Double { min(1, max(0, v)) }
@inline(__always) func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = clamp01((x - a) / (b - a)); return t * t * (3 - 2 * t)
}

// MARK: - Colour helpers

struct RGB { var r, g, b: Double
    init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    func cg(_ a: Double = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
    func mix(_ o: RGB, _ t: Double) -> RGB { RGB(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    func scaled(_ k: Double) -> RGB { RGB(min(1, r * k), min(1, g * k), min(1, b * k)) }
}

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
func gray(_ v: Double, _ a: Double = 1) -> CGColor { CGColor(srgbRed: v, green: v, blue: v, alpha: a) }
let clear = gray(0, 0)

// Palette: lacquered primaries + three woods
let RED    = RGB(0.85, 0.16, 0.12)
let BLUE   = RGB(0.10, 0.36, 0.78)
let YELLOW = RGB(0.99, 0.74, 0.10)
let GREEN  = RGB(0.16, 0.60, 0.30)
let CREAM  = RGB(0.98, 0.94, 0.84)
let INK    = RGB(0.30, 0.17, 0.08)
// Yellow and gold shade toward warm orange, never toward black (black on yellow reads olive).
let WARM   = RGB(0.86, 0.40, 0.05)

// MARK: - Procedural wood

struct Wood {
    var light: RGB, dark: RGB
    var ring: Double        // ring spacing in px
    var fiber: Double       // fiber streak length
    var flecks: Bool        // beech ray flecks
    var seed: Int32
    var warp: Double = 5    // how far the rings wander (procedural waviness)
    var contrast: Double = 1
}

let BEECH  = Wood(light: RGB(0.95, 0.82, 0.64), dark: RGB(0.80, 0.60, 0.42), ring: 46, fiber: 70, flecks: true, seed: 3)
let WALNUT = Wood(light: RGB(0.68, 0.43, 0.23), dark: RGB(0.40, 0.22, 0.10), ring: 60, fiber: 120, flecks: false, seed: 11)
let CHERRY = Wood(light: RGB(0.80, 0.52, 0.32), dark: RGB(0.56, 0.31, 0.16), ring: 38, fiber: 80, flecks: false, seed: 23)

/// Grain runs along x. `planks` > 0 splits the area into horizontal planks with joints.
func woodImage(_ w: Int, _ h: Int, _ wd: Wood, planks: Int = 0) -> CGImage {
    var px = [UInt8](repeating: 255, count: w * h * 4)
    let plankH = planks > 0 ? Double(h) / Double(planks) : Double(h) * 10
    DispatchQueue.concurrentPerform(iterations: h) { y in
        let yd = Double(y)
        let pi = Int(yd / plankH)
        let py = yd - Double(pi) * plankH
        let s = wd.seed &+ Int32(pi * 31)
        let xoff = Double(pi) * 1733.0
        let tone = (hash2(Int32(pi), 7, wd.seed) - 0.5) * 0.18   // plank-to-plank tone variation
        px.withUnsafeMutableBufferPointer { buf in
            for x in 0..<w {
                let xd = Double(x) + xoff
                let warp = fbm(xd * 0.0012, yd * 0.004, s, 3)
                let r = (yd + (warp - 0.5) * wd.ring * wd.warp + sin(xd * 0.0021 + Double(pi)) * wd.ring * 0.6 * wd.warp / 5) / wd.ring
                let ph = r - floor(r)
                let band = smooth(0.55, 0.85, ph) * (1 - smooth(0.88, 1.0, ph))
                let fib = vnoise(xd / wd.fiber, yd / 1.3, s &+ 5)
                let fib2 = vnoise(xd / (wd.fiber * 3), yd / 4.0, s &+ 9)
                let broad = fbm(xd / 500, yd / 140, s &+ 3, 3)
                var t = 0.42 * band + 0.20 * fib + 0.14 * fib2 + 0.35 * (broad - 0.5) + 0.12 + tone
                if wd.flecks {
                    let f = vnoise(xd / 7, yd / 2.2, s &+ 13)
                    if f > 0.86 { t += (f - 0.86) * 2.4 }
                }
                // pores
                let pore = vnoise(xd / 3.0, yd / 0.9, s &+ 21)
                if pore > 0.92 { t += (pore - 0.92) * 2.0 }
                var c = wd.light.mix(wd.dark, clamp01(0.5 + (t - 0.5) * wd.contrast))
                if planks > 0 {
                    // joint between planks: dark gap + bevel highlight under it
                    let gap = 1 - smooth(0, 5, py) * smooth(0, 3, plankH - py)
                    let lit = smooth(3, 9, py) * (1 - smooth(9, 22, py)) * 0.10
                    c = c.scaled(1 - gap * 0.75 + lit)
                }
                let o = (y * w + x) * 4
                buf[o] = UInt8(clamp01(c.r) * 255); buf[o + 1] = UInt8(clamp01(c.g) * 255); buf[o + 2] = UInt8(clamp01(c.b) * 255)
            }
        }
    }
    let data = CFDataCreate(nil, px, px.count)!
    return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: sRGB,
                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                   provider: CGDataProvider(data: data)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
}

let beechTex = woodImage(1400, 700, Wood(light: RGB(0.95, 0.83, 0.66), dark: RGB(0.78, 0.58, 0.40), ring: 22, fiber: 40, flecks: true, seed: 41))
/// Neutral grain (white to grey) multiplied through paint, so the wood shows under the lacquer without tinting it.
let grainGray = woodImage(1400, 700, Wood(light: RGB(1, 1, 1), dark: RGB(0.40, 0.40, 0.40), ring: 22, fiber: 40, flecks: true, seed: 57))
let BARE = RGB(0.93, 0.80, 0.62)   // bare beech showing at worn, chamfered edges

// MARK: - Painter

final class Painter {
    var c: CGContext
    let W: CGFloat, H: CGFloat
    var u: CGFloat = 100           // layout unit (board height / 10)

    init(_ w: Int, _ h: Int) {
        W = CGFloat(w); H = CGFloat(h)
        c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: H); c.scaleBy(x: 1, y: -1)   // y down
        c.interpolationQuality = .high
        c.setLineCap(.round); c.setLineJoin(.round)
    }

    // Shadow offsets live in device space (y up); express them y-down here.
    func shadow(_ dx: CGFloat, _ dy: CGFloat, _ blur: CGFloat, _ col: CGColor) {
        c.setShadow(offset: CGSize(width: dx, height: -dy), blur: blur, color: col)
    }

    func fill(_ p: CGPath, _ col: CGColor) { c.addPath(p); c.setFillColor(col); c.fillPath() }

    func clipped(_ p: CGPath, _ body: () -> Void) {
        c.saveGState(); c.addPath(p); c.clip(); body(); c.restoreGState()
    }

    func linear(_ cols: [CGColor], _ locs: [CGFloat], _ a: CGPoint, _ b: CGPoint) {
        let g = CGGradient(colorsSpace: sRGB, colors: cols as CFArray, locations: locs)!
        c.drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    func radial(_ cols: [CGColor], _ locs: [CGFloat], _ c0: CGPoint, _ r0: CGFloat, _ c1: CGPoint, _ r1: CGFloat, extend: Bool = true) {
        let g = CGGradient(colorsSpace: sRGB, colors: cols as CFArray, locations: locs)!
        c.drawRadialGradient(g, startCenter: c0, startRadius: r0, endCenter: c1, endRadius: r1,
                             options: extend ? [.drawsBeforeStartLocation, .drawsAfterEndLocation] : [])
    }

    /// Soft cast shadow (ambient + contact) for a shape lifted `lift` px above the surface.
    /// One light for the whole scene: every shadow falls along (0.72, 1.0), down-right.
    /// Three layers: a long soft penumbra, a mid shadow and a tight contact line, all scaled by the part's height.
    func castShadow(_ p: CGPath, lift: CGFloat, strength: Double = 1) {
        c.saveGState()
        shadow(lift * 1.9, lift * 2.6, lift * 4.6, gray(0.10, 0.24 * strength)); fill(p, gray(0, 1))
        c.restoreGState()
        c.saveGState()
        shadow(lift * 0.75, lift * 1.05, lift * 1.6, gray(0.07, 0.26 * strength)); fill(p, gray(0, 1))
        c.restoreGState()
        c.saveGState()
        shadow(lift * 0.16, lift * 0.22, lift * 0.35, gray(0.04, 0.34 * strength)); fill(p, gray(0, 1))
        c.restoreGState()
    }

    /// Draws into an offscreen layer covering `r` (same y-down frame) and returns it upright.
    func offscreen(_ r: CGRect, _ body: () -> Void) -> CGImage {
        let w = Int(ceil(r.width)), h = Int(ceil(r.height))
        let oc = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
                           bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        oc.translateBy(x: 0, y: CGFloat(h)); oc.scaleBy(x: 1, y: -1); oc.translateBy(x: -r.minX, y: -r.minY)
        oc.interpolationQuality = .high; oc.setLineCap(.round); oc.setLineJoin(.round)
        let saved = c; c = oc; body(); c = saved
        return oc.makeImage()!
    }
    func drawUpright(_ img: CGImage, in r: CGRect, alpha: CGFloat = 1) {
        c.saveGState(); c.setAlpha(alpha)
        c.translateBy(x: 0, y: r.minY + r.maxY); c.scaleBy(x: 1, y: -1)
        c.draw(img, in: CGRect(x: r.minX, y: r.minY, width: CGFloat(img.width), height: CGFloat(img.height)))
        c.restoreGState()
    }

    func innerShadow(_ p: CGPath, _ col: CGColor, _ dx: CGFloat, _ dy: CGFloat, _ blur: CGFloat) {
        c.saveGState()
        c.addPath(p); c.clip()
        let big = CGMutablePath()
        big.addRect(p.boundingBox.insetBy(dx: -abs(dx) - blur * 3 - 10, dy: -abs(dy) - blur * 3 - 10))
        big.addPath(p)
        shadow(dx, dy, blur, col)
        c.addPath(big); c.setFillColor(col.copy(alpha: 1)!); c.fillPath(using: .evenOdd)
        c.restoreGState()
    }

    /// Draws the wood texture inside the current clip, grain along local x.
    func grain(_ rect: CGRect, alpha: CGFloat, mode: CGBlendMode, offset: CGPoint = .zero, scale: CGFloat = 1, tex: CGImage = beechTex) {
        c.saveGState()
        c.setBlendMode(mode); c.setAlpha(alpha)
        let tw = CGFloat(tex.width) * scale, th = CGFloat(tex.height) * scale
        var y = rect.minY - offset.y
        while y < rect.maxY {
            var x = rect.minX - offset.x
            while x < rect.maxX { c.draw(tex, in: CGRect(x: x, y: y, width: tw, height: th)); x += tw }
            y += th
        }
        c.restoreGState()
    }

    /// Fills `p` softened by `blur` (drawn as an offset shadow of an off-canvas copy).
    func softFill(_ p: CGPath, _ col: CGColor, blur: CGFloat) {
        c.saveGState()
        let far: CGFloat = 20000
        let ctm = c.ctm   // shadow offsets are in device space: push the copy far along device x
        let d = CGPoint(x: far, y: 0).applying(ctm.inverted()), o = CGPoint.zero.applying(ctm.inverted())
        var t = CGAffineTransform(translationX: -(d.x - o.x), y: -(d.y - o.y))
        c.setShadow(offset: CGSize(width: far, height: 0), blur: blur, color: col)
        c.addPath(p.copy(using: &t)!); c.setFillColor(gray(0, 1)); c.fillPath()
        c.restoreGState()
    }

    /// `p` moved by (dx, dy) in the current frame.
    func shifted(_ p: CGPath, _ dx: CGFloat, _ dy: CGFloat) -> CGPath {
        var t = CGAffineTransform(translationX: dx, y: dy); return p.copy(using: &t)!
    }

    /// Turned (lathe) shading across a cylinder whose axis runs along local y (`acrossY` false) or local x:
    /// dark at both sides, a lit band off-centre toward the key light, a dimmer core shadow on the far side.
    func turnedShade(_ bb: CGRect, _ dark: RGB, acrossY: Bool = false, lightAt: CGFloat = 0.3) {
        let a = acrossY ? CGPoint(x: 0, y: bb.minY) : CGPoint(x: bb.minX, y: 0)
        let b = acrossY ? CGPoint(x: 0, y: bb.maxY) : CGPoint(x: bb.maxX, y: 0)
        let l = lightAt, k = 1 - l
        linear([dark.cg(0.62), dark.cg(0.10), gray(1, 0.16), gray(1, 0), dark.cg(0.34), dark.cg(0.20), dark.cg(0.66)],
               [0, l * 0.55, l, l + k * 0.25, l + k * 0.62, l + k * 0.86, 1], a, b)
    }

    /// Lathe rings: thin cut grooves across a turned part (a dark cut with a lit lip under it).
    func latheRings(_ clip: CGPath, _ bb: CGRect, at ys: [CGFloat], _ dark: RGB, acrossY: Bool = false) {
        clipped(clip) {
            let lw = max(1.5, min(bb.width, bb.height) * (acrossY ? 0.022 : 0.03))
            for y in ys {
                let a = acrossY ? CGPoint(x: y, y: bb.minY) : CGPoint(x: bb.minX, y: y)
                let b = acrossY ? CGPoint(x: y, y: bb.maxY) : CGPoint(x: bb.maxX, y: y)
                let n = acrossY ? CGPoint(x: lw, y: 0) : CGPoint(x: 0, y: lw)
                c.move(to: a); c.addLine(to: b); c.setStrokeColor(dark.cg(0.55)); c.setLineWidth(lw); c.strokePath()
                c.move(to: CGPoint(x: a.x + n.x, y: a.y + n.y)); c.addLine(to: CGPoint(x: b.x + n.x, y: b.y + n.y))
                c.setStrokeColor(gray(1, 0.30)); c.setLineWidth(lw * 0.7); c.strokePath()
            }
        }
    }

    /// A lacquer-painted wooden part in the current (local) coordinate frame.
    /// Gloss paint over beech: the grain shows through the colour, a crisp narrow specular streak runs just
    /// inside the upper-left edge, and a thin core shadow sits just inside the lower edge (reflected light at the very rim).
    /// `turned` = a lathe-turned part: cylindrical shading across local x (or local y with `acrossY`).
    func lacquer(_ p: CGPath, _ col: RGB, lift: CGFloat, gloss: Bool = true, grainAlpha: CGFloat = 0.55, seed: CGFloat = 0, shade: RGB? = nil,
                 turned: Bool = false, acrossY: Bool = false, lightAt: CGFloat = 0.3) {
        castShadow(p, lift: lift)
        let bb = p.boundingBox
        let rim = max(2, min(bb.width, bb.height) * 0.07)
        let off = CGPoint(x: seed * 137, y: seed * 53)
        let dark = shade ?? col.scaled(0.35)
        clipped(p) {
            fill(p, col.cg())
            // grain through the paint: neutral multiply for the figure, a warm overlay for depth
            if grainAlpha > 0 {
                grain(bb.insetBy(dx: -4, dy: -4), alpha: min(1, grainAlpha * 1.15), mode: .multiply, offset: off, scale: 0.6, tex: grainGray)
                grain(bb.insetBy(dx: -4, dy: -4), alpha: grainAlpha * 0.55, mode: .overlay, offset: off, scale: 0.6)
            }
            if turned {
                turnedShade(bb, dark, acrossY: acrossY, lightAt: lightAt)
            } else {
                // form shading: light from top-left
                linear([gray(1, 0.14), gray(1, 0), dark.cg(0.30)], [0, 0.45, 1],
                       CGPoint(x: bb.minX, y: bb.minY), CGPoint(x: bb.maxX * 0.3 + bb.minX * 0.7, y: bb.maxY))
                // core shadow: a band set just inside the lower-right edge, the rim itself keeps a little reflected light
                let k = rim * 1.1
                let core = shifted(p, -k * 0.5, -k * 2.4).intersection(p).subtracting(shifted(p, -k * 0.15, -k * 0.7))
                softFill(core, dark.cg(0.42), blur: k * 0.9)
            }
            if gloss {
                if turned {   // a crisp vertical streak on the lit band, fading toward the ends
                    let sx = bb.minX + bb.width * lightAt, sw = max(2, bb.width * 0.07)
                    let sy = bb.minY + bb.height * lightAt, sh = max(2, bb.height * 0.07)
                    let band = acrossY ? CGRect(x: bb.minX + rim, y: sy - sh / 2, width: bb.width - 2 * rim, height: sh)
                                       : CGRect(x: sx - sw / 2, y: bb.minY + rim, width: sw, height: bb.height - 2 * rim)
                    clipped(rr(band, min(sw, sh) * 0.5)) {
                        linear([gray(1, 0.25), gray(1, 0.80), gray(1, 0.55), gray(1, 0.12)], [0, 0.2, 0.6, 1],
                               acrossY ? CGPoint(x: band.minX, y: 0) : CGPoint(x: 0, y: band.minY),
                               acrossY ? CGPoint(x: band.maxX, y: 0) : CGPoint(x: 0, y: band.maxY))
                    }
                } else {      // a crisp narrow streak just inside the upper-left edge, brightest near the top-left
                    let k = rim * 1.0
                    let streak = shifted(p, k * 0.35, k * 0.55).intersection(p).subtracting(shifted(p, k * 0.75, k * 1.25))
                    clipped(streak) {
                        linear([gray(1, 0.92), gray(1, 0.70), gray(1, 0.15)], [0, 0.45, 1],
                               CGPoint(x: bb.minX, y: bb.minY), CGPoint(x: bb.maxX, y: bb.minY + bb.height * 0.4))
                    }
                }
            }
        }
        innerShadow(p, gray(1, 0.30), rim * 0.3, rim * 0.45, rim * 0.5)
        c.addPath(p); c.setStrokeColor(dark.cg(0.45)); c.setLineWidth(max(1.5, u * 0.012)); c.strokePath()
    }

    /// Unpainted, oiled beech part.
    func beechPart(_ p: CGPath, lift: CGFloat, seed: CGFloat = 0, tint: RGB = RGB(0.93, 0.80, 0.62), turned: Bool = false, acrossY: Bool = false, lightAt: CGFloat = 0.3) {
        castShadow(p, lift: lift)
        let bb = p.boundingBox
        clipped(p) {
            fill(p, tint.cg())
            grain(bb.insetBy(dx: -4, dy: -4), alpha: 1, mode: .multiply, offset: CGPoint(x: seed * 211, y: seed * 97), scale: 0.7)
            if turned {
                turnedShade(bb, RGB(0.35, 0.18, 0.06), acrossY: acrossY, lightAt: lightAt)
            } else {
                linear([gray(1, 0.22), gray(1, 0), gray(0, 0.12)], [0, 0.5, 1], CGPoint(x: bb.minX, y: bb.minY), CGPoint(x: bb.maxX, y: bb.maxY))
            }
        }
        let rim = max(2, min(bb.width, bb.height) * 0.08)
        innerShadow(p, gray(1, 0.6), rim * 0.5, rim * 0.7, rim)
        innerShadow(p, RGB(0.35, 0.18, 0.06).cg(0.55), -rim * 0.5, -rim * 0.7, rim * 1.2)
        c.addPath(p); c.setStrokeColor(RGB(0.35, 0.2, 0.08).cg(0.35)); c.setLineWidth(max(1.5, u * 0.012)); c.strokePath()
    }

    /// Turned beech peg seen end-on.
    func peg(_ p: CGPoint, _ r: CGFloat) {
        let circ = CGPath(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r), transform: nil)
        castShadow(circ, lift: r * 0.5)
        clipped(circ) {
            radial([RGB(1.0, 0.92, 0.78).cg(), RGB(0.90, 0.74, 0.54).cg(), RGB(0.62, 0.42, 0.25).cg()], [0, 0.55, 1],
                   CGPoint(x: p.x - r * 0.35, y: p.y - r * 0.4), 0, p, r * 1.05)
            // turning rings
            c.setStrokeColor(RGB(0.55, 0.36, 0.2).cg(0.25)); c.setLineWidth(max(1, r * 0.06))
            for k in [0.45, 0.72] { c.strokeEllipse(in: CGRect(x: p.x - r * k, y: p.y - r * k, width: 2 * r * k, height: 2 * r * k)) }
        }
        fill(CGPath(ellipseIn: CGRect(x: p.x - r * 0.62, y: p.y - r * 0.72, width: r * 0.55, height: r * 0.4), transform: nil), gray(1, 0.55))
    }

    /// Drilled hole in a board.
    func hole(_ p: CGPoint, _ r: CGFloat) {
        let circ = CGPath(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r), transform: nil)
        fill(circ, RGB(0.42, 0.27, 0.14).cg(0.55))
        innerShadow(circ, RGB(0.2, 0.1, 0.03).cg(0.85), r * 0.35, r * 0.5, r * 0.5)
        c.addArc(center: p, radius: r * 1.05, startAngle: 0.15 * .pi, endAngle: 0.85 * .pi, clockwise: false)
        c.setStrokeColor(gray(1, 0.45)); c.setLineWidth(r * 0.22); c.strokePath()
    }

    func text(_ s: String, _ center: CGPoint, size: CGFloat, color: CGColor, weight: NSFont.Weight = .black) {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: size) ?? base
        let attr = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: NSColor(cgColor: color)!])
        let line = CTLineCreateWithAttributedString(attr)
        let b = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        c.saveGState()
        c.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        c.textPosition = CGPoint(x: center.x - b.midX, y: center.y + b.midY)
        CTLineDraw(line, c)
        c.restoreGState()
    }

    func withLocal(_ at: CGPoint, _ angle: CGFloat, _ body: () -> Void) {
        c.saveGState(); c.translateBy(x: at.x, y: at.y); c.rotate(by: angle); body(); c.restoreGState()
    }
}

func rr(_ r: CGRect, _ rad: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) }
func circle(_ p: CGPoint, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r), transform: nil) }
func starPath(_ ctr: CGPoint, _ ro: CGFloat, _ ri: CGFloat, rot: CGFloat = 0) -> CGPath {
    let p = CGMutablePath()
    for i in 0..<10 {
        let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5 + rot
        let r = i % 2 == 0 ? ro : ri
        let q = CGPoint(x: ctr.x + cos(a) * r, y: ctr.y + sin(a) * r)
        if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
    }
    p.closeSubpath()
    // round the tips
    return p.copy(strokingWithWidth: ro * 0.22, lineCap: .round, lineJoin: .round, miterLimit: 1).union(p)
}

// MARK: - Game pieces

extension Painter {

    /// Ramp held by two dowel pegs (pegs sit in board holes). The body runs a little past each peg.
    func ramp(from a: CGPoint, to b: CGPoint, color: RGB, scale s: CGFloat = 1) {
        let len = hypot(b.x - a.x, b.y - a.y), ang = atan2(b.y - a.y, b.x - a.x)
        let t = u * 0.36 * s, over = u * 0.42 * s
        withLocal(a, ang) {
            let body = rr(CGRect(x: -over, y: -t * 0.5, width: len + 2 * over, height: t), t * 0.5)
            lacquer(body, color, lift: u * 0.22 * s, seed: 2)
        }
        peg(a, u * 0.13 * s)
        peg(b, u * 0.13 * s)
    }

    /// Box fan. `bare` = unpainted beech, used for a piece the player has none of left.
    func fan(at p: CGPoint, scale s: CGFloat, blur: Bool = true, bare: Bool = false) {
        let w = u * 1.25 * s, h = u * 1.55 * s
        let box = rr(CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), u * 0.28 * s)
        if bare { beechPart(box, lift: u * 0.10 * s, seed: 4) } else { lacquer(box, YELLOW, lift: u * 0.22 * s, seed: 4, shade: WARM) }
        let oc = CGPoint(x: p.x + w * 0.02, y: p.y - h * 0.06), orad = w * 0.40
        let open = circle(oc, orad)
        fill(open, bare ? RGB(0.58, 0.40, 0.24).cg() : RGB(0.36, 0.22, 0.10).cg())
        innerShadow(open, gray(0, bare ? 0.5 : 0.8), orad * 0.12, orad * 0.18, orad * 0.25)
        clipped(open) {
            let copies = blur ? 7 : 1
            for k in 0..<copies {
                let base = CGFloat(k) * 0.11
                let alpha = blur ? (k == copies - 1 ? 1.0 : 0.16) : 1.0
                for i in 0..<3 {
                    let a = base + CGFloat(i) * 2 * .pi / 3
                    withLocal(oc, a) {
                        let bl = CGMutablePath()
                        bl.move(to: CGPoint(x: 0, y: -orad * 0.12))
                        bl.addCurve(to: CGPoint(x: orad * 0.9, y: -orad * 0.05), control1: CGPoint(x: orad * 0.3, y: -orad * 0.48),
                                    control2: CGPoint(x: orad * 0.85, y: -orad * 0.42))
                        bl.addCurve(to: CGPoint(x: 0, y: orad * 0.12), control1: CGPoint(x: orad * 0.9, y: orad * 0.25),
                                    control2: CGPoint(x: orad * 0.3, y: orad * 0.15))
                        bl.closeSubpath()
                        fill(bl, (bare ? RGB(0.90, 0.77, 0.58) : RED).cg(alpha))
                        if !blur || k == copies - 1 {
                            clipped(bl) { linear([gray(1, 0.35), gray(0, 0.2)], [0, 1], CGPoint(x: 0, y: -orad * 0.4), CGPoint(x: 0, y: orad * 0.2)) }
                        }
                        if bare { c.addPath(bl); c.setStrokeColor(INK.cg(0.55)); c.setLineWidth(max(2, orad * 0.04)); c.strokePath() }
                    }
                }
            }
        }
        peg(oc, orad * 0.22)
        c.addPath(open); c.setStrokeColor(bare ? INK.cg(0.5) : WARM.mix(YELLOW, 0.45).cg()); c.setLineWidth(orad * 0.09); c.strokePath()
        if bare { // a legible outline so the empty slot still reads as "fan"
            c.addPath(box); c.setStrokeColor(INK.cg(0.55)); c.setLineWidth(max(3, u * 0.035 * s)); c.strokePath()
        }
        // feet: dowel pegs one hole apart
        peg(CGPoint(x: p.x - w * 0.317, y: p.y + h * 0.38), u * 0.1 * s)
        peg(CGPoint(x: p.x + w * 0.317, y: p.y + h * 0.38), u * 0.1 * s)
    }

    /// Fabric streamers tied to the fan: they show the air moving right, and they are physical objects.
    func streamers(from p: CGPoint, length: CGFloat) {
        let cols = [CREAM, RED, BLUE]
        for (i, dy) in [-0.36, 0.0, 0.36].enumerated() {
            let y0 = p.y + u * CGFloat(dy)
            let w0 = u * 0.17, w1 = u * 0.05
            let l = length * CGFloat([0.88, 1.0, 0.82][i])
            var top: [CGPoint] = [], bot: [CGPoint] = []
            let n = 36
            for k in 0...n {
                let t = CGFloat(k) / CGFloat(n)
                let x = p.x + l * t
                let y = y0 + sin(t * 2.2 * .pi + CGFloat(i) * 1.4) * u * 0.10 * t + u * 0.16 * CGFloat(dy) * t
                let hw = (w0 + (w1 - w0) * t) / 2
                top.append(CGPoint(x: x, y: y - hw)); bot.append(CGPoint(x: x, y: y + hw))
            }
            let path = CGMutablePath(); path.addLines(between: top + bot.reversed()); path.closeSubpath()
            lacquer(path, cols[i], lift: u * 0.13, gloss: false, grainAlpha: 0, seed: CGFloat(i))
            // the knot where it is tied on
            peg(CGPoint(x: p.x + u * 0.02, y: y0), u * 0.07)
        }
    }

    /// Lacquered wire spring: a true helix of one wire thickness. Back passes first (darker, they run behind),
    /// then the front passes over them with tube shading and a specular on each coil. Both wire ends are seated
    /// under the turned base and cap, so no loose end shows.
    func spring(at p: CGPoint, scale s: CGFloat, height hh: CGFloat) {
        // p = centre of the base plate's top
        let bw = u * 1.35 * s, bh = u * 0.42 * s
        let capW = u * 1.15 * s, capH = u * 0.34 * s
        let top = p.y - hh
        let R = u * 0.42 * s, e = R * 0.40, turns = 3.5
        let thick = max(5, u * 0.14 * s)
        let y0 = p.y + bh * 0.35, y1 = top - capH * 0.35      // ends run into the base and the cap
        func pt(_ a: CGFloat) -> CGPoint {
            let f = a / (2 * .pi * CGFloat(turns))
            return CGPoint(x: p.x + R * sin(a), y: y0 + (y1 - y0) * f + e * cos(a))
        }
        func line(_ pts: [CGPoint]) -> CGPath { let m = CGMutablePath(); m.addLines(between: pts); return m }
        // split the helix into passes: front where cos(a) > 0 (nearer the viewer, lower on screen)
        let total = 2 * .pi * CGFloat(turns), steps = 600
        var front: [[CGPoint]] = [], back: [[CGPoint]] = [], cur: [CGPoint] = [], curFront = true, all: [CGPoint] = []
        for k in 0...steps {
            let a = total * CGFloat(k) / CGFloat(steps)
            let q = pt(a); all.append(q)
            let isF = cos(a) > 0
            if k > 0 && isF != curFront {
                cur.append(q)
                if curFront { front.append(cur) } else { back.append(cur) }
                cur = [q]
            } else { cur.append(q) }
            curFront = isF
        }
        if curFront { front.append(cur) } else { back.append(cur) }
        castShadow(line(all).copy(strokingWithWidth: thick, lineCap: .round, lineJoin: .round, miterLimit: 1), lift: u * 0.18 * s, strength: 0.8)
        for seg in back {
            let lp = line(seg)
            c.addPath(lp); c.setLineWidth(thick); c.setLineCap(.butt); c.setStrokeColor(GREEN.scaled(0.34).cg()); c.strokePath()
            c.addPath(lp); c.setLineWidth(thick * 0.62); c.setStrokeColor(GREEN.scaled(0.58).cg()); c.strokePath()
            c.setLineCap(.round)
        }
        for seg in front {
            let lp = line(seg)
            c.setLineCap(.butt)
            c.saveGState(); shadow(thick * 0.2, thick * 0.3, thick * 0.5, gray(0, 0.40))
            c.addPath(lp); c.setLineWidth(thick); c.setStrokeColor(GREEN.scaled(0.42).cg()); c.strokePath(); c.restoreGState()
            c.addPath(lp); c.setLineWidth(thick * 0.72); c.setStrokeColor(GREEN.cg()); c.strokePath()
            c.setLineCap(.round)
            // specular on the upper side of the wire, on the part of the coil that faces the light
            let n = seg.count
            let hl = Array(seg[(n * 18 / 100)..<max(n * 18 / 100 + 2, n * 62 / 100)])
            c.saveGState(); c.translateBy(x: -thick * 0.06, y: -thick * 0.20)
            c.addPath(line(hl)); c.setLineWidth(thick * 0.20); c.setStrokeColor(RGB(0.86, 1.0, 0.84).cg(0.90)); c.strokePath()
            c.restoreGState()
        }
        // turned base and cap drawn over the wire ends
        let base = rr(CGRect(x: p.x - bw / 2, y: p.y, width: bw, height: bh), bh * 0.35)
        lacquer(base, GREEN, lift: u * 0.12 * s, seed: 5, turned: true)
        latheRings(base, base.boundingBox, at: [p.y + bh * 0.30], GREEN.scaled(0.3))
        let cap = rr(CGRect(x: p.x - capW / 2, y: top - capH, width: capW, height: capH), capH * 0.5)
        lacquer(cap, RED, lift: u * 0.20 * s, seed: 6, turned: true)
        latheRings(cap, cap.boundingBox, at: [top - capH * 0.40], RED.scaled(0.3))
    }

    /// Seesaw on a yellow stand.
    func seesaw(at p: CGPoint, scale s: CGFloat, tilt: CGFloat) {
        let tri = CGMutablePath()
        let th = u * 0.75 * s, tw = u * 0.85 * s
        tri.move(to: CGPoint(x: p.x, y: p.y - u * 0.05 * s))
        tri.addLine(to: CGPoint(x: p.x + tw / 2, y: p.y + th)); tri.addLine(to: CGPoint(x: p.x - tw / 2, y: p.y + th)); tri.closeSubpath()
        let triR = tri.copy(strokingWithWidth: u * 0.12 * s, lineCap: .round, lineJoin: .round, miterLimit: 1).union(tri)
        lacquer(triR, YELLOW, lift: u * 0.14 * s, gloss: false, seed: 7, shade: WARM)
        let L = u * 3.0 * s, T = u * 0.3 * s
        let beam = rr(CGRect(x: -L / 2, y: -T, width: L, height: T), T * 0.5)
        withLocal(p, tilt) { lacquer(beam, BLUE, lift: u * 0.26 * s, seed: 8) }
        peg(p, u * 0.12 * s)
    }

    /// Glass marble. Shadow only, no coloured caustic.
    func marble(_ p: CGPoint, _ r: CGFloat, shadowLift: CGFloat? = nil) {
        let lift = shadowLift ?? r * 0.6
        let sp = CGPoint(x: p.x + lift * 0.72, y: p.y + lift * 1.0)
        let soft = min(1, r * 0.6 / lift)
        radial([gray(0.10, 0.42 * soft + 0.12), gray(0.10, 0)], [0, 1], sp, r * 0.2, sp, r * (1.0 + lift / r * 0.35), extend: false)
        let body = circle(p, r)
        clipped(body) {
            radial([RGB(0.55, 0.92, 1.0).cg(), RGB(0.10, 0.55, 0.92).cg(), RGB(0.03, 0.18, 0.48).cg()], [0, 0.55, 1],
                   CGPoint(x: p.x - r * 0.25, y: p.y - r * 0.3), 0, p, r * 1.05)
            for (k, col) in [(0, RGB(1.0, 0.55, 0.12)), (1, RGB(1.0, 0.95, 0.85))] {
                let sw = CGMutablePath()
                let o = CGFloat(k) * 0.35
                sw.move(to: CGPoint(x: p.x - r * 0.9, y: p.y + r * (0.2 - o)))
                sw.addCurve(to: CGPoint(x: p.x + r * 0.9, y: p.y - r * (0.1 + o)),
                            control1: CGPoint(x: p.x - r * 0.3, y: p.y - r * (0.7 + o)),
                            control2: CGPoint(x: p.x + r * 0.2, y: p.y + r * (0.6 - o)))
                c.addPath(sw); c.setLineWidth(r * (k == 0 ? 0.26 : 0.12)); c.setStrokeColor(col.cg(0.85)); c.strokePath()
            }
            radial([gray(1, 0.45), gray(1, 0)], [0, 1], CGPoint(x: p.x + r * 0.40, y: p.y + r * 0.42), 0,
                   CGPoint(x: p.x + r * 0.40, y: p.y + r * 0.42), r * 0.5, extend: false)
            radial([gray(0, 0), gray(0, 0), RGB(0, 0.05, 0.2).cg(0.55)], [0, 0.72, 1], p, 0, p, r, extend: false)
        }
        var hl = CGAffineTransform(translationX: p.x, y: p.y).rotated(by: -0.5).translatedBy(x: -p.x, y: -p.y)
        fill(CGPath(ellipseIn: CGRect(x: p.x - r * 0.62, y: p.y - r * 0.68, width: r * 0.52, height: r * 0.36), transform: &hl), gray(1, 0.92))
        fill(circle(CGPoint(x: p.x + r * 0.05, y: p.y - r * 0.68), r * 0.07), gray(1, 0.7))
    }

    /// Motion copy: the marble's own clear blue, see-through, with its glass highlight kept.
    func marbleGhost(_ p: CGPoint, _ r: CGFloat, alpha: CGFloat) {
        c.saveGState(); c.setAlpha(alpha); c.beginTransparencyLayer(auxiliaryInfo: nil)
        let body = circle(p, r)
        clipped(body) {
            radial([RGB(0.10, 0.74, 1.0).cg(), RGB(0.0, 0.52, 1.0).cg(), RGB(0.0, 0.36, 0.95).cg()], [0, 0.6, 1],
                   CGPoint(x: p.x - r * 0.25, y: p.y - r * 0.3), 0, p, r * 1.05)
            // glass is deepest at its edge: a saturated blue rim keeps the copy reading as the blue marble
            radial([gray(0, 0), RGB(0.0, 0.40, 0.95).cg(0), RGB(0.0, 0.34, 0.92).cg(0.9)], [0, 0.62, 1], p, 0, p, r, extend: false)
        }
        c.endTransparencyLayer(); c.restoreGState()
        var hl = CGAffineTransform(translationX: p.x, y: p.y).rotated(by: -0.5).translatedBy(x: -p.x, y: -p.y)
        fill(CGPath(ellipseIn: CGRect(x: p.x - r * 0.62, y: p.y - r * 0.68, width: r * 0.52, height: r * 0.36), transform: &hl), gray(1, min(0.85, alpha * 1.9)))
    }

    /// Moving-air streaks: tapered, slightly wavy, rising a little, and strong all the way across the marble's
    /// climb (they only fade after it). Small drifting ticks ride the stream past the climb, pointing downwind.
    func windStreaks(from x0: CGFloat, to x1: CGFloat, ys: [CGFloat], ticksAt: [CGFloat]) {
        for (i, y) in ys.enumerated() {
            let n = 36
            let reach = CGFloat([1.0, 0.92, 0.96][i % 3])
            func at(_ t: CGFloat) -> CGPoint {
                CGPoint(x: x0 + (x1 - x0) * t * reach, y: y + sin(t * 2.6 * .pi + CGFloat(i)) * u * 0.05 - u * 0.12 * t * t)
            }
            var prev = at(0)
            for k in 1...n {
                let t = CGFloat(k) / CGFloat(n)
                let q = at(t)
                c.addLines(between: [prev, q])
                c.setLineWidth(u * (0.075 - 0.040 * t)); c.setStrokeColor(CREAM.cg(0.78 * (1 - smooth(0.62, 1.0, Double(t)) * 0.85)))
                c.strokePath()
                prev = q
            }
            // drifting ticks: little open chevrons riding the stream, pointing downwind
            for tx in ticksAt {
                let t = (tx - x0) / ((x1 - x0) * reach)
                guard t > 0, t < 1 else { continue }
                let q = at(t), q2 = at(min(1, t + 0.02))
                let ang = atan2(q2.y - q.y, q2.x - q.x)
                withLocal(CGPoint(x: q.x, y: q.y - u * 0.15), ang) {
                    let h = u * 0.075
                    c.move(to: CGPoint(x: -h, y: -h)); c.addLine(to: CGPoint(x: 0, y: 0)); c.addLine(to: CGPoint(x: -h, y: h))
                    c.setLineWidth(u * 0.035); c.setStrokeColor(CREAM.cg(0.85)); c.strokePath()
                }
            }
        }
    }

    func goalCup(at p: CGPoint, scale s: CGFloat) {
        let w = u * 1.7 * s, h = u * 1.35 * s, bw = w * 0.62
        let body = CGMutablePath()
        body.move(to: CGPoint(x: p.x - w / 2, y: p.y - h))
        body.addCurve(to: CGPoint(x: p.x - bw / 2, y: p.y), control1: CGPoint(x: p.x - w / 2, y: p.y - h * 0.35),
                      control2: CGPoint(x: p.x - bw / 2 - w * 0.05, y: p.y - h * 0.05))
        body.addLine(to: CGPoint(x: p.x + bw / 2, y: p.y))
        body.addCurve(to: CGPoint(x: p.x + w / 2, y: p.y - h), control1: CGPoint(x: p.x + bw / 2 + w * 0.05, y: p.y - h * 0.05),
                      control2: CGPoint(x: p.x + w / 2, y: p.y - h * 0.35))
        body.closeSubpath()
        let bodyR = body.copy(strokingWithWidth: u * 0.08, lineCap: .round, lineJoin: .round, miterLimit: 1).union(body)
        lacquer(bodyR, BLUE, lift: u * 0.20 * s, seed: 9, turned: true)
        latheRings(bodyR, bodyR.boundingBox, at: [p.y - h * 0.80, p.y - h * 0.12], BLUE.scaled(0.3))
        clipped(bodyR) {
            let band = CGRect(x: p.x - w, y: p.y - h * 0.42, width: w * 2, height: h * 0.16)
            c.saveGState(); c.addRect(band); c.clip()
            fill(CGPath(rect: band, transform: nil), RGB(0.93, 0.80, 0.62).cg())
            grain(band, alpha: 1, mode: .multiply, scale: 0.5)
            turnedShade(bodyR.boundingBox, RGB(0.35, 0.18, 0.06))
            linear([gray(1, 0.25), gray(0, 0.15)], [0, 1], CGPoint(x: 0, y: band.minY), CGPoint(x: 0, y: band.maxY))
            c.restoreGState()
        }
        let rim = CGRect(x: p.x - w / 2 - u * 0.06, y: p.y - h - u * 0.16 * s, width: w + u * 0.12, height: u * 0.36 * s)
        lacquer(CGPath(ellipseIn: rim, transform: nil), BLUE.scaled(1.1), lift: 1, gloss: false)
        let inner = CGPath(ellipseIn: rim.insetBy(dx: u * 0.12 * s, dy: u * 0.07 * s), transform: nil)
        fill(inner, RGB(0.05, 0.12, 0.30).cg())
        innerShadow(inner, gray(0, 0.9), 0, u * 0.06, u * 0.06)
    }

    func pegDoll(at p: CGPoint, scale s: CGFloat, look: CGPoint) {
        let bw = u * 0.78 * s, bh = u * 1.05 * s, hr = u * 0.42 * s
        // raised arm (cheering): a lacquered dowel with a turned-bead hand, drawn first so the body overlaps the shoulder
        let shoulder = CGPoint(x: p.x + bw * 0.22, y: p.y - bh * 0.60)
        let hand = CGPoint(x: p.x + bw * 0.80, y: p.y - bh * 1.10)
        let aw = u * 0.16 * s
        withLocal(shoulder, atan2(hand.y - shoulder.y, hand.x - shoulder.x)) {
            let len = hypot(hand.x - shoulder.x, hand.y - shoulder.y)
            lacquer(rr(CGRect(x: -aw * 0.5, y: -aw / 2, width: len + aw * 0.5, height: aw), aw / 2), RED.scaled(0.95), lift: u * 0.12 * s, gloss: false, seed: 15)
        }
        let hand2 = circle(hand, u * 0.12 * s)
        beechPart(hand2, lift: u * 0.12 * s, seed: 16)
        fill(circle(CGPoint(x: hand.x - u * 0.04 * s, y: hand.y - u * 0.045 * s), u * 0.035 * s), gray(1, 0.6))

        let body = CGMutablePath()
        body.move(to: CGPoint(x: p.x - bw / 2, y: p.y))
        body.addLine(to: CGPoint(x: p.x - bw / 2, y: p.y - bh * 0.45))
        body.addCurve(to: CGPoint(x: p.x + bw / 2, y: p.y - bh * 0.45), control1: CGPoint(x: p.x - bw / 2, y: p.y - bh * 1.15),
                      control2: CGPoint(x: p.x + bw / 2, y: p.y - bh * 1.15))
        body.addLine(to: CGPoint(x: p.x + bw / 2, y: p.y))
        body.closeSubpath()
        let bodyR = body.copy(strokingWithWidth: u * 0.1 * s, lineCap: .round, lineJoin: .round, miterLimit: 1).union(body)
        lacquer(bodyR, RED, lift: u * 0.16 * s, seed: 10)
        clipped(bodyR) {
            for (dx, dy) in [(-0.22, -0.35), (0.2, -0.5), (0.05, -0.15), (-0.28, -0.05), (0.3, -0.1)] {
                fill(circle(CGPoint(x: p.x + bw * CGFloat(dx), y: p.y + bh * CGFloat(dy)), u * 0.055 * s), CREAM.cg(0.9))
            }
        }
        let hc = CGPoint(x: p.x, y: p.y - bh * 0.82 - hr)
        let head = circle(hc, hr)
        castShadow(head, lift: u * 0.14 * s)
        clipped(head) {
            radial([RGB(1.0, 0.90, 0.75).cg(), RGB(0.93, 0.76, 0.56).cg(), RGB(0.70, 0.48, 0.30).cg()], [0, 0.6, 1],
                   CGPoint(x: hc.x - hr * 0.35, y: hc.y - hr * 0.4), 0, hc, hr * 1.05)
            grain(head.boundingBox, alpha: 0.35, mode: .multiply, scale: 0.35)
        }
        let hair = CGMutablePath()
        hair.addArc(center: hc, radius: hr * 1.04, startAngle: .pi * 1.02, endAngle: .pi * 1.98, clockwise: false)
        hair.addQuadCurve(to: CGPoint(x: hc.x - hr * 1.02, y: hc.y - hr * 0.02), control: CGPoint(x: hc.x, y: hc.y - hr * 0.55))
        hair.closeSubpath()
        lacquer(hair, BLUE, lift: 2, gloss: false)
        let dir = CGPoint(x: look.x - hc.x, y: look.y - hc.y), dl = hypot(dir.x, dir.y)
        let lx = dir.x / dl * hr * 0.18, ly = dir.y / dl * hr * 0.18
        for ex in [-0.33, 0.33] {
            let e = CGPoint(x: hc.x + hr * CGFloat(ex) + lx, y: hc.y + hr * 0.08 + ly)
            fill(circle(e, hr * 0.12), INK.cg())
            fill(circle(CGPoint(x: e.x - hr * 0.035, y: e.y - hr * 0.04), hr * 0.04), gray(1, 0.9))
        }
        for ex in [-0.55, 0.55] {
            fill(circle(CGPoint(x: hc.x + hr * CGFloat(ex) + lx * 0.6, y: hc.y + hr * 0.38 + ly * 0.5), hr * 0.14), RGB(1, 0.45, 0.4).cg(0.45))
        }
        let m = CGPoint(x: hc.x + lx * 0.8, y: hc.y + hr * 0.42 + ly * 0.6)
        let mouth = CGMutablePath()
        mouth.move(to: CGPoint(x: m.x - hr * 0.2, y: m.y - hr * 0.05))
        mouth.addQuadCurve(to: CGPoint(x: m.x + hr * 0.2, y: m.y - hr * 0.05), control: CGPoint(x: m.x, y: m.y + hr * 0.32))
        mouth.closeSubpath()
        fill(mouth, RGB(0.55, 0.12, 0.10).cg())
        fill(CGPath(ellipseIn: CGRect(x: hc.x - hr * 0.62, y: hc.y - hr * 0.55, width: hr * 0.5, height: hr * 0.3), transform: nil), gray(1, 0.35))
    }

    /// Small wooden bird, scenery: it stands pegged on the wall's cap and watches the marble go over.
    /// Mostly bare beech with a painted wing and beak, so it stays quieter than the player's pieces.
    /// `bc` is the body centre; the feet sit 0.66u * s below it.
    func bird(at bc: CGPoint, scale s: CGFloat, look: CGPoint, lift: CGFloat) {
        let orange = RGB(0.92, 0.52, 0.20)
        let d = CGPoint(x: -(look.x - bc.x), y: look.y - bc.y)   // mirrored frame: the bird faces left
        let dl = max(1, hypot(d.x, d.y))
        withLocal(bc, 0) {
            c.scaleBy(x: -s, y: s)
            // legs on a little turned foot block that is pegged into the cap
            for dx in [-0.14, 0.12] {
                let x = u * CGFloat(dx)
                beechPart(rr(CGRect(x: x - u * 0.05, y: u * 0.22, width: u * 0.10, height: u * 0.40), u * 0.05), lift: lift * 0.5, seed: 19, tint: RGB(0.78, 0.60, 0.42))
            }
            beechPart(rr(CGRect(x: -u * 0.34, y: u * 0.56, width: u * 0.68, height: u * 0.14), u * 0.07), lift: lift * 0.5, seed: 20, tint: RGB(0.78, 0.60, 0.42))
            let body = CGMutablePath()
            body.addEllipse(in: CGRect(x: -u * 0.6, y: -u * 0.38, width: u * 1.2, height: u * 0.76))
            let tail = CGMutablePath()
            tail.move(to: CGPoint(x: u * 0.35, y: -u * 0.2))
            tail.addLine(to: CGPoint(x: u * 1.0, y: -u * 0.62))
            tail.addLine(to: CGPoint(x: u * 0.95, y: -u * 0.25))
            tail.addLine(to: CGPoint(x: u * 0.45, y: u * 0.15))
            tail.closeSubpath()
            let hc = CGPoint(x: -u * 0.42, y: -u * 0.42)
            let shape = body.union(tail.copy(strokingWithWidth: u * 0.12, lineCap: .round, lineJoin: .round, miterLimit: 1).union(tail))
                .union(circle(hc, u * 0.34))
            beechPart(shape, lift: lift, seed: 14)
            let beak = CGMutablePath()
            beak.move(to: CGPoint(x: hc.x - u * 0.28, y: hc.y - u * 0.1))
            beak.addLine(to: CGPoint(x: hc.x - u * 0.62, y: hc.y + u * 0.02))
            beak.addLine(to: CGPoint(x: hc.x - u * 0.26, y: hc.y + u * 0.12))
            beak.closeSubpath()
            lacquer(beak.copy(strokingWithWidth: u * 0.06, lineCap: .round, lineJoin: .round, miterLimit: 1).union(beak), orange, lift: 2, gloss: false, shade: RGB(0.62, 0.22, 0.03))
            // folded wing, painted
            withLocal(CGPoint(x: -u * 0.05, y: u * 0.02), 0.12) {
                let wing = CGMutablePath()
                wing.move(to: CGPoint(x: -u * 0.15, y: u * 0.07))
                wing.addQuadCurve(to: CGPoint(x: u * 0.65, y: u * 0.1), control: CGPoint(x: u * 0.2, y: -u * 0.30))
                wing.addQuadCurve(to: CGPoint(x: -u * 0.15, y: u * 0.07), control: CGPoint(x: u * 0.3, y: u * 0.44))
                lacquer(wing, RED.mix(BARE, 0.18), lift: 2, gloss: false)
            }
            let e = CGPoint(x: hc.x - u * 0.08 + d.x / dl * u * 0.05, y: hc.y - u * 0.06 + d.y / dl * u * 0.05)
            fill(circle(e, u * 0.075), INK.cg())
            fill(circle(CGPoint(x: e.x + u * 0.02, y: e.y - u * 0.025), u * 0.025), gray(1, 0.9))
            fill(circle(CGPoint(x: hc.x + u * 0.05, y: hc.y + u * 0.14), u * 0.07), RGB(1, 0.4, 0.3).cg(0.4))
        }
    }

    func startTube(at p: CGPoint, scale s: CGFloat) {
        let tw = u * 0.78 * s, th = u * 1.0 * s, fw = u * 1.36 * s, fh = u * 0.8 * s
        let tube = rr(CGRect(x: p.x - tw / 2, y: p.y - th, width: tw, height: th), tw * 0.25)
        lacquer(tube, RED, lift: u * 0.20 * s, seed: 11, turned: true)
        latheRings(tube, tube.boundingBox, at: [p.y - th * 0.70, p.y - th * 0.20], RED.scaled(0.35))
        let f = CGMutablePath()
        f.move(to: CGPoint(x: p.x - fw / 2, y: p.y - th - fh))
        f.addLine(to: CGPoint(x: p.x + fw / 2, y: p.y - th - fh))
        f.addLine(to: CGPoint(x: p.x + tw / 2, y: p.y - th + u * 0.05))
        f.addLine(to: CGPoint(x: p.x - tw / 2, y: p.y - th + u * 0.05))
        f.closeSubpath()
        let fr = f.copy(strokingWithWidth: u * 0.14, lineCap: .round, lineJoin: .round, miterLimit: 1).union(f)
        lacquer(fr, RED.scaled(1.05), lift: u * 0.20 * s, seed: 12, turned: true)
        latheRings(fr, fr.boundingBox, at: [p.y - th - fh * 0.35], RED.scaled(0.35))
        for y in [p.y - th * 0.42, p.y - u * 0.08] {
            let ring = rr(CGRect(x: p.x - tw / 2 - u * 0.06, y: y - u * 0.08, width: tw + u * 0.12, height: u * 0.16), u * 0.08)
            beechPart(ring, lift: 3, turned: true)
        }
        // open mouth: dark interior, marbles sunk into it, front lip drawn over them
        let top = p.y - th - fh
        let mouthR = CGRect(x: p.x - fw / 2 + u * 0.02, y: top - u * 0.17, width: fw - u * 0.04, height: u * 0.40)
        let mouth = CGPath(ellipseIn: mouthR, transform: nil)
        fill(mouth, RGB(0.30, 0.06, 0.04).cg())
        innerShadow(mouth, gray(0, 0.85), 0, u * 0.08, u * 0.10)
        let mr = u * 0.25
        let balls = [CGPoint(x: p.x + u * 0.28, y: top + u * 0.02), CGPoint(x: p.x - u * 0.30, y: top + u * 0.05), CGPoint(x: p.x - u * 0.01, y: top + u * 0.13)]
        let showClip = CGMutablePath()   // above the rim line, or inside the opening; the funnel's front wall hides the rest
        showClip.addRect(CGRect(x: mouthR.minX - u, y: mouthR.minY - u * 2, width: mouthR.width + 2 * u, height: u * 2 + mouthR.height * 0.5))
        showClip.addPath(mouth)
        clipped(showClip) { for b in balls { marble(b, mr, shadowLift: u * 0.02) } }
        clipped(mouth) {   // occlusion: the opening darkens towards the front lip
            linear([gray(0, 0), gray(0.05, 0.55)], [0, 1], CGPoint(x: 0, y: mouthR.midY - u * 0.02), CGPoint(x: 0, y: mouthR.maxY))
        }
        innerShadow(mouth, RGB(0.15, 0.02, 0.0).cg(0.75), 0, -u * 0.05, u * 0.07)
        // front lip: the lower half of the rim, lacquered, overlapping the marbles
        let lip = CGMutablePath()
        lip.addArc(center: CGPoint(x: mouthR.midX, y: mouthR.midY), radius: mouthR.width / 2, startAngle: 0.02 * .pi, endAngle: 0.98 * .pi, clockwise: false,
                   transform: CGAffineTransform(translationX: mouthR.midX, y: mouthR.midY).scaledBy(x: 1, y: mouthR.height / mouthR.width).translatedBy(x: -mouthR.midX, y: -mouthR.midY))
        let lipBand = lip.copy(strokingWithWidth: u * 0.12, lineCap: .round, lineJoin: .round, miterLimit: 1)
        c.saveGState(); shadow(0, -u * 0.03, u * 0.06, gray(0, 0.45)); fill(lipBand, RED.scaled(0.95).cg()); c.restoreGState()
        clipped(lipBand) {
            linear([gray(1, 0.30), gray(1, 0), gray(0, 0.2)], [0, 0.5, 1], CGPoint(x: 0, y: mouthR.midY), CGPoint(x: 0, y: mouthR.maxY + u * 0.06))
            grain(lipBand.boundingBox, alpha: 0.3, mode: .multiply, scale: 0.6, tex: grainGray)
        }
    }

    // MARK: UI

    func roundButton(_ p: CGPoint, _ r: CGFloat, _ col: RGB, icon: (CGPoint, CGFloat) -> Void) {
        let d = circle(p, r)
        lacquer(d, col, lift: r * 0.24, seed: p.x / 100)
        c.addPath(circle(p, r * 0.84)); c.setStrokeColor(col.scaled(0.6).cg(0.35)); c.setLineWidth(r * 0.04); c.strokePath()
        icon(p, r)
    }

    func housePath(_ p: CGPoint, _ r: CGFloat) -> CGPath {
        let h = CGMutablePath()
        let s = r * 0.5
        h.move(to: CGPoint(x: p.x, y: p.y - s * 1.0))
        h.addLine(to: CGPoint(x: p.x + s * 1.0, y: p.y - s * 0.05))
        h.addLine(to: CGPoint(x: p.x + s * 0.72, y: p.y - s * 0.05))
        h.addLine(to: CGPoint(x: p.x + s * 0.72, y: p.y + s * 0.85))
        h.addLine(to: CGPoint(x: p.x - s * 0.72, y: p.y + s * 0.85))
        h.addLine(to: CGPoint(x: p.x - s * 0.72, y: p.y - s * 0.05))
        h.addLine(to: CGPoint(x: p.x - s * 1.0, y: p.y - s * 0.05))
        h.closeSubpath()
        let rounded = h.copy(strokingWithWidth: r * 0.12, lineCap: .round, lineJoin: .round, miterLimit: 1).union(h)
        let door = rr(CGRect(x: p.x - s * 0.22, y: p.y + s * 0.25, width: s * 0.44, height: s * 0.7), s * 0.2)
        return rounded.subtracting(door)
    }

    func embossedIcon(_ path: CGPath, _ col: CGColor) {
        c.saveGState(); shadow(0, 3, 4, gray(0, 0.35)); fill(path, col); c.restoreGState()
        innerShadow(path, gray(0, 0.25), -2, -3, 3)
    }

    func restartPath(_ p: CGPoint, _ r: CGFloat) -> CGPath {
        let a = CGMutablePath()
        a.addArc(center: p, radius: r * 0.42, startAngle: -0.25 * .pi, endAngle: 1.35 * .pi, clockwise: false)
        let stroke = a.copy(strokingWithWidth: r * 0.17, lineCap: .round, lineJoin: .round, miterLimit: 1)
        let tip = CGPoint(x: p.x + cos(-0.25 * .pi) * r * 0.42, y: p.y + sin(-0.25 * .pi) * r * 0.42)
        let head = CGMutablePath()
        head.move(to: CGPoint(x: tip.x + r * 0.22, y: tip.y + r * 0.08))
        head.addLine(to: CGPoint(x: tip.x - r * 0.12, y: tip.y - r * 0.26))
        head.addLine(to: CGPoint(x: tip.x - r * 0.18, y: tip.y + r * 0.2))
        head.closeSubpath()
        let hr = head.copy(strokingWithWidth: r * 0.06, lineCap: .round, lineJoin: .round, miterLimit: 1).union(head)
        return stroke.union(hr)
    }

    func playPath(_ p: CGPoint, _ r: CGFloat) -> CGPath {
        let t = CGMutablePath()
        t.move(to: CGPoint(x: p.x - r * 0.28, y: p.y - r * 0.42))
        t.addLine(to: CGPoint(x: p.x + r * 0.46, y: p.y))
        t.addLine(to: CGPoint(x: p.x - r * 0.28, y: p.y + r * 0.42))
        t.closeSubpath()
        return t.copy(strokingWithWidth: r * 0.16, lineCap: .round, lineJoin: .round, miterLimit: 1).union(t)
    }

    func badge(_ p: CGPoint, _ r: CGFloat, _ n: String, dim: Bool = false) {
        let d = circle(p, r)
        lacquer(d, dim ? RGB(0.80, 0.76, 0.68) : CREAM, lift: r * 0.25, grainAlpha: 0.25, seed: 3)
        text(n, CGPoint(x: p.x, y: p.y + r * 0.02), size: r * 1.2, color: dim ? INK.cg(0.55) : INK.cg())
    }

    func goldStar(_ p: CGPoint, _ r: CGFloat, filled: Bool, rot: CGFloat = 0, lift: CGFloat? = nil) {
        let s = starPath(p, r, r * 0.48, rot: rot)
        if filled {
            lacquer(s, RGB(1.0, 0.80, 0.18), lift: lift ?? r * 0.2, grainAlpha: 0.3, shade: WARM)
            clipped(s) { radial([RGB(1, 0.98, 0.8).cg(0.6), gray(1, 0)], [0, 1], CGPoint(x: p.x - r * 0.3, y: p.y - r * 0.3), 0,
                                CGPoint(x: p.x - r * 0.3, y: p.y - r * 0.3), r * 0.8, extend: false) }
        } else {   // not yet earned: a star carved into the plaque, in the plaque's own wood
            c.saveGState(); c.setBlendMode(.multiply); fill(s, RGB(0.90, 0.84, 0.76).cg()); c.restoreGState()
            innerShadow(s, RGB(0.32, 0.17, 0.06).cg(0.80), r * 0.09, r * 0.13, r * 0.10)   // shade under the top-left wall
            innerShadow(s, RGB(1.0, 0.96, 0.88).cg(0.75), -r * 0.05, -r * 0.07, r * 0.04)  // lit lip on the bottom-right wall
            var t = CGAffineTransform(translationX: r * 0.035, y: r * 0.05)
            c.saveGState(); c.addPath(s.copy(using: &t)!); c.addPath(s); c.clip(using: .evenOdd)   // lit outer edge below-right
            c.addPath(s.copy(using: &t)!); c.setFillColor(gray(1, 0.45)); c.fillPath(); c.restoreGState()
        }
    }

    /// "Pieces used" icon: a small ramp silhouette (the commonest tray piece) on its two pegs.
    func piecesIcon(_ p: CGPoint, _ sz: CGFloat) {
        withLocal(p, 0.45) {
            lacquer(rr(CGRect(x: -sz * 0.62, y: -sz * 0.15, width: sz * 1.24, height: sz * 0.30), sz * 0.15), RED, lift: 3, gloss: true, seed: 17)
            peg(CGPoint(x: -sz * 0.42, y: 0), sz * 0.10)
            peg(CGPoint(x: sz * 0.42, y: 0), sz * 0.10)
        }
    }

    /// Go button as a turned wooden knob: bare beech rim with end-grain rings, green lacquered dome inset.
    func goKnob(_ p: CGPoint, _ r: CGFloat) {
        let outer = circle(p, r)
        castShadow(outer, lift: r * 0.22)
        clipped(outer) {
            radial([RGB(0.98, 0.88, 0.70).cg(), RGB(0.90, 0.75, 0.55).cg(), RGB(0.66, 0.46, 0.28).cg()], [0, 0.6, 1],
                   CGPoint(x: p.x - r * 0.3, y: p.y - r * 0.35), 0, p, r * 1.05)
            grain(outer.boundingBox, alpha: 0.55, mode: .multiply, scale: 0.5)
            // turning / end-grain rings on the rim
            for (k, a) in [(0.83, 0.30), (0.87, 0.18), (0.915, 0.28), (0.955, 0.16)] {
                c.addEllipse(in: CGRect(x: p.x - r * k, y: p.y - r * k, width: 2 * r * k, height: 2 * r * k))
                c.setStrokeColor(RGB(0.50, 0.30, 0.14).cg(a)); c.setLineWidth(max(1.5, r * 0.012)); c.strokePath()
            }
        }
        innerShadow(outer, gray(1, 0.55), r * 0.03, r * 0.04, r * 0.06)
        innerShadow(outer, RGB(0.35, 0.18, 0.06).cg(0.6), -r * 0.03, -r * 0.05, r * 0.08)
        // the inset well the dome sits in
        let well = circle(p, r * 0.80)
        fill(well, RGB(0.30, 0.16, 0.06).cg(0.5))
        let dome = circle(CGPoint(x: p.x, y: p.y), r * 0.76)
        lacquer(dome, GREEN, lift: r * 0.05, seed: 13, shade: RGB(0.05, 0.28, 0.12))
        embossedIcon(playPath(CGPoint(x: p.x + r * 0.04, y: p.y), r * 0.9), CREAM.cg())
    }

    // MARK: Tray icons (pieces resting in compartments, each centred on `ctr`)

    func trayPiece(_ kind: Int, _ ctr: CGPoint, _ s: CGFloat, bare: Bool = false) {
        switch kind {
        case 0:
            ramp(from: CGPoint(x: ctr.x - u * 0.68 * s, y: ctr.y - u * 0.30 * s), to: CGPoint(x: ctr.x + u * 0.68 * s, y: ctr.y + u * 0.30 * s), color: RED, scale: s)
        case 1: seesaw(at: CGPoint(x: ctr.x, y: ctr.y - u * 0.18 * s), scale: s * 0.68, tilt: 0.2)
        case 2:
            let fp = CGPoint(x: ctr.x, y: ctr.y - u * 0.04 * s)
            if bare {   // out of stock: the same yellow fan at half saturation, still clearly a fan
                let r = CGRect(x: fp.x - u * 1.2 * s, y: fp.y - u * 1.3 * s, width: u * 2.4 * s, height: u * 2.6 * s).integral
                let img = offscreen(r) { fan(at: fp, scale: s * 0.92, blur: false) }
                let cc = CIFilter(name: "CIColorControls")!
                cc.setValue(CIImage(cgImage: img), forKey: kCIInputImageKey)
                cc.setValue(0.5, forKey: kCIInputSaturationKey); cc.setValue(0.0, forKey: kCIInputBrightnessKey)
                let ext = CIImage(cgImage: img).extent
                let grey = CIContext(options: [.workingColorSpace: sRGB]).createCGImage(cc.outputImage!.cropped(to: ext), from: ext)!
                drawUpright(grey, in: r, alpha: 0.80)
            } else {
                fan(at: fp, scale: s * 0.92, blur: false)
            }
        default: spring(at: CGPoint(x: ctr.x, y: ctr.y + u * 0.36 * s), scale: s * 0.92, height: u * 0.80 * s)
        }
    }
}

// MARK: - Scene

struct Layout {
    var board: CGRect
    var tray: CGRect
    var trayVertical: Bool
    var home: CGPoint, restart: CGPoint, buttonR: CGFloat
    var plaque: CGRect
    var go: CGPoint, goR: CGFloat
    var goInTray = false    // the Go knob sits in its own socket at the tray's right end
}

func bezier(_ p0: CGPoint, _ c1: CGPoint, _ c2: CGPoint, _ p3: CGPoint, _ t: CGFloat) -> CGPoint {
    let m = 1 - t
    let a = m * m * m, b = 3 * m * m * t, c = 3 * m * t * t, d = t * t * t
    return CGPoint(x: a * p0.x + b * c1.x + c * c2.x + d * p3.x, y: a * p0.y + b * c1.y + c * c2.y + d * p3.y)
}

func render(_ w: Int, _ h: Int, _ L: Layout, _ out: String) {
    let P = Painter(w, h)
    let c = P.c
    let B = L.board
    P.u = B.height / 8.8        // pieces are sized in u: big, touchable, readable
    let u = P.u
    let holeU = B.height / 10

    // Peg-hole grid; every dowel peg below sits on a hole gp(col, row).
    let step = holeU * 0.9
    let gx0 = B.minX + (B.width - floor(B.width / step - 0.5) * step) / 2
    let gy0 = B.minY + step * 0.55
    func gp(_ col: CGFloat, _ row: CGFloat) -> CGPoint { CGPoint(x: gx0 + col * step, y: gy0 + row * step) }   // hole (col, row)

    // Table: warm walnut planks, calmer than the board (straighter, lower-contrast grain), darkening into the corners
    var tableWood = WALNUT
    tableWood.warp = 1.6; tableWood.contrast = 0.55; tableWood.ring = 84
    let table = woodImage(w, h, tableWood, planks: 4)
    c.draw(table, in: CGRect(x: 0, y: 0, width: P.W, height: P.H))
    let tmid = CGPoint(x: P.W / 2, y: P.H * 0.48)
    P.radial([gray(0, 0), gray(0, 0.10), gray(0.02, 0.48)], [0, 0.45, 1], tmid, 0, tmid, hypot(P.W, P.H) * 0.56)

    // Board: beech panel in a raised frame. Bevels are soft gradients, never a hairline.
    let frameR = B.insetBy(dx: -u * 0.32, dy: -u * 0.32)
    let framePath = rr(frameR, u * 0.6)
    P.castShadow(framePath, lift: u * 0.30, strength: 1.0)
    c.saveGState(); P.shadow(0, 0, u * 0.16, gray(0.02, 0.55)); P.fill(framePath, gray(0, 1)); c.restoreGState()   // ambient occlusion ring
    let boardTex = woodImage(Int(frameR.width), Int(frameR.height), BEECH)
    P.clipped(framePath) {
        c.draw(boardTex, in: frameR)
        P.linear([gray(1, 0.22), gray(1, 0)], [0, 1], CGPoint(x: 0, y: frameR.minY), CGPoint(x: 0, y: frameR.minY + u * 0.35))
    }
    P.innerShadow(framePath, gray(1, 0.35), u * 0.06, u * 0.08, u * 0.22)
    P.innerShadow(framePath, RGB(0.4, 0.22, 0.08).cg(0.5), -u * 0.05, -u * 0.08, u * 0.18)
    let panel = rr(B, u * 0.35)
    P.innerShadow(panel, RGB(0.35, 0.18, 0.06).cg(0.5), u * 0.07, u * 0.10, u * 0.20)
    P.innerShadow(panel, gray(1, 0.30), 0, 0, u * 0.04)   // the lip highlight: same width and falloff on all four sides

    var yy = gy0
    while yy < B.maxY - step * 0.3 {
        var xx = gx0
        while xx < B.maxX - step * 0.3 { P.hole(CGPoint(x: xx, y: yy), holeU * 0.065); xx += step }
        yy += step
    }

    // ---- Level layout (all pegs on holes) ----
    // The board has the same proportions on every device, so this level is identical on iPad and iPhone.
    // Chain: dispenser -> marble rolls down the ramp -> drops onto the spring -> spring launches it UP ->
    // the fan's airstream bends the climb to the RIGHT, over the wall -> lands on the seesaw, which tips ->
    // it rolls off the low end into the cup. Without the fan it would fall straight back onto the spring.
    let mr = u * 0.42                 // marble radius
    let trailOff = u * 0.14           // the trail is drawn just above the surfaces it rolls on

    // Stations are spread across the whole grid (16 x 11 holes), left to right, top to bottom.
    let tubeOut = CGPoint(x: gp(1, 0).x, y: B.minY + u * 2.35)
    let pegA = gp(1, 4), pegB = gp(4, 5)
    let S = gp(6, 0).x                                      // spring column
    let lowPegY = gp(0, 9).y                                // shelf peg row
    let springShelf = CGRect(x: S - step - u * 0.26, y: lowPegY - u * 0.24, width: 2 * step + u * 0.52, height: u * 0.48)
    let springBase = CGPoint(x: S, y: springShelf.minY - u * 0.42)
    let springH = u * 1.2
    let capTopY = springBase.y - springH - u * 0.34

    let pivot = gp(11, 6)
    let tilt: CGFloat = 0.2                                  // right end has just dipped
    let SL = u * 3.0, ST = u * 0.3
    func onBeam(_ lx: CGFloat, _ ly: CGFloat) -> CGPoint {
        CGPoint(x: pivot.x + lx * cos(tilt) - ly * sin(tilt), y: pivot.y + lx * sin(tilt) + ly * cos(tilt))
    }
    let cupX = gp(14, 0).x
    let shelfL = gp(13, 9), shelfRp = gp(15, 9)
    let shelf = CGRect(x: shelfL.x - u * 0.38, y: lowPegY - u * 0.24, width: shelfRp.x - shelfL.x + u * 0.76, height: u * 0.48)
    let shelfY = shelf.minY
    let cupH = u * 1.35
    let rimTopY = shelfY - cupH - u * 0.16

    // fixed parts: oiled beech shelves
    P.beechPart(rr(springShelf, u * 0.14), lift: u * 0.07, seed: 1)
    P.peg(CGPoint(x: S - step, y: lowPegY), u * 0.11)
    P.peg(CGPoint(x: S + step, y: lowPegY), u * 0.11)
    P.beechPart(rr(shelf, u * 0.14), lift: u * 0.07, seed: 3)
    P.peg(shelfL, u * 0.11); P.peg(shelfRp, u * 0.11)

    // the wall between spring and seesaw: a turned walnut post with a red painted cap, so it reads as an obstacle
    let wx = gp(8, 0).x
    let wTop = gp(0, 6).y, wBot = lowPegY
    let wb = CGRect(x: wx - u * 0.30, y: wTop - u * 0.30, width: u * 0.60, height: wBot - wTop + u * 0.62)
    c.saveGState()
    c.translateBy(x: wb.midX, y: wb.midY); c.rotate(by: .pi / 2)
    let postR = CGRect(x: -wb.height / 2, y: -wb.width / 2, width: wb.height, height: wb.width)
    let post = rr(postR, u * 0.14)
    // rotated a quarter turn: local y runs right-to-left on screen, so the lit band sits at 0.7
    P.beechPart(post, lift: u * 0.22, seed: 2, tint: RGB(0.62, 0.40, 0.22), turned: true, acrossY: true, lightAt: 0.7)
    P.latheRings(post, postR, at: [postR.minX + u * 0.22, postR.minX + u * 0.34, postR.maxX - u * 0.26], RGB(0.25, 0.12, 0.04), acrossY: true)
    c.restoreGState()
    P.peg(CGPoint(x: wx, y: wBot - step), u * 0.11)
    P.peg(CGPoint(x: wx, y: wBot), u * 0.11)
    let capR = CGRect(x: wx - u * 0.48, y: wTop - u * 0.50, width: u * 0.96, height: u * 0.40)
    P.lacquer(rr(capR, u * 0.16), RED, lift: u * 0.26, seed: 21, turned: true)
    P.peg(CGPoint(x: wx, y: capR.midY), u * 0.10)

    // ---- Player pieces (lacquered) ----
    P.ramp(from: pegA, to: pegB, color: RED)
    P.startTube(at: tubeOut, scale: 1)
    P.spring(at: springBase, scale: 1, height: springH)

    // fan sits left of the spring column at launch height and blows across the climb
    let fanH = u * 1.55
    let fanFootL = gp(3, 3)
    let fanP = CGPoint(x: fanFootL.x + step / 2, y: fanFootL.y - fanH * 0.38)
    let airY = fanP.y - fanH * 0.06                           // centre of the fan opening
    P.fan(at: fanP, scale: 1)

    P.seesaw(at: pivot, scale: 1, tilt: tilt)

    // goal: cup on its shelf, star above and to the RIGHT of the marble's way in
    let goalStarP = CGPoint(x: cupX + u * 0.45, y: rimTopY - u * 1.05)
    P.radial([RGB(1, 0.90, 0.55).cg(0.38), RGB(1, 0.85, 0.4).cg(0)], [0, 1], goalStarP, 0, goalStarP, u * 1.05, extend: false)
    P.goldStar(goalStarP, u * 0.5, filled: true, rot: 0.12, lift: u * 0.45)
    P.goalCup(at: CGPoint(x: cupX, y: shelfY), scale: 1)

    // ---- The run in progress: one continuous trail ----
    let mlx = SL / 2 - u * 0.62
    let marbleP = onBeam(mlx, -ST - mr)
    let rampN: CGPoint = { let n = CGPoint(x: pegB.y - pegA.y, y: -(pegB.x - pegA.x)); let l = hypot(n.x, n.y); return CGPoint(x: n.x / l, y: n.y / l) }()
    let onRamp = { (t: CGFloat) -> CGPoint in
        CGPoint(x: pegA.x + (pegB.x - pegA.x) * t + rampN.x * (u * 0.18 + trailOff), y: pegA.y + (pegB.y - pegA.y) * t + rampN.y * (u * 0.18 + trailOff))
    }
    let rampLen = hypot(pegB.x - pegA.x, pegB.y - pegA.y)
    let tIn = (tubeOut.x - pegA.x) / (pegB.x - pegA.x)
    let tEnd = 1 + u * 0.40 / rampLen
    let capPt = CGPoint(x: S - u * 0.12, y: capTopY - trailOff)
    let landPt = onBeam(mlx, -ST - trailOff)
    let riseTop = CGPoint(x: capPt.x, y: airY + u * 0.62)                  // straight up out of the spring...
    let arcC1 = CGPoint(x: capPt.x + u * 0.30, y: airY - u * 0.40)         // ...bent right where it enters the airstream
    let arcC2 = CGPoint(x: landPt.x - u * 1.5, y: airY - u * 1.05)
    let travelled = CGMutablePath()
    travelled.move(to: CGPoint(x: tubeOut.x, y: tubeOut.y + u * 0.12))
    travelled.addLine(to: onRamp(tIn))
    travelled.addLine(to: onRamp(tEnd))
    let rEnd = onRamp(tEnd)
    travelled.addQuadCurve(to: capPt, control: CGPoint(x: rEnd.x + (capPt.x - rEnd.x) * 0.8, y: rEnd.y - u * 0.05))
    // dots stop where the motion copies begin, so the copies stay clean
    func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
    let tCut: CGFloat = 0.80
    travelled.addLine(to: riseTop)
    let q01 = lerp(riseTop, arcC1, tCut), q12 = lerp(arcC1, arcC2, tCut), q23 = lerp(arcC2, landPt, tCut)
    let q012 = lerp(q01, q12, tCut), q123 = lerp(q12, q23, tCut)
    travelled.addCurve(to: lerp(q012, q123, tCut), control1: q01, control2: q012)
    let ahead = CGMutablePath()
    let beamEnd = onBeam(SL / 2 + u * 0.05, -ST - trailOff)
    ahead.move(to: landPt)
    ahead.addLine(to: beamEnd)
    let rimIn = CGPoint(x: cupX - u * 0.25, y: rimTopY + u * 0.10)
    ahead.addQuadCurve(to: rimIn, control: CGPoint(x: beamEnd.x + u * 0.50, y: beamEnd.y - u * 0.05))

    // the airstream: streamers tied to the fan plus faint streaks that cross the marble's climb
    let fanFace = fanP.x + u * 0.55
    P.windStreaks(from: fanFace + u * 0.55, to: S + u * 1.6, ys: [airY - u * 0.42, airY + u * 0.02, airY + u * 0.44],
                  ticksAt: [S + u * 0.42, S + u * 0.95])
    for (path, alpha) in [(travelled as CGPath, 0.85), (ahead as CGPath, 0.42)] {
        c.saveGState()
        P.shadow(u * 0.015, u * 0.02, u * 0.03, gray(0.2, 0.25 * alpha))
        c.addPath(path); c.setLineDash(phase: 0, lengths: [0.001, u * 0.27]); c.setLineWidth(u * 0.11)
        c.setStrokeColor(RGB(1, 0.98, 0.93).cg(alpha)); c.strokePath()
        c.restoreGState()
    }
    P.streamers(from: CGPoint(x: fanFace - u * 0.05, y: airY), length: u * 0.95)

    // a small wooden bird stands on the wall's cap (scenery) and watches the marble sail over
    let bs: CGFloat = 0.62
    P.bird(at: CGPoint(x: wx + u * 0.02, y: capR.minY - u * 0.70 * bs), scale: bs, look: marbleP, lift: u * 0.10)

    // marble motion: copies in the marble's own colours along its path, fading with age, then the marble
    for (t, a, k) in [(0.865, 0.38, 0.76), (0.93, 0.45, 0.88)] {
        let q = bezier(riseTop, arcC1, arcC2, landPt, CGFloat(t))
        P.marbleGhost(CGPoint(x: q.x, y: q.y - (mr - trailOff)), mr * CGFloat(k), alpha: CGFloat(a))
    }
    P.marble(marbleP, mr, shadowLift: u * 0.40)

    // the cheering doll stands on its own little pegged shelf in the lower left, watching the whole run
    let dShelf = CGRect(x: gp(1, 9).x - u * 0.30, y: lowPegY - u * 0.24, width: 2 * step + u * 0.60, height: u * 0.48)
    P.beechPart(rr(dShelf, u * 0.14), lift: u * 0.07, seed: 6)
    P.peg(gp(1, 9), u * 0.11); P.peg(gp(3, 9), u * 0.11)
    P.pegDoll(at: CGPoint(x: gp(2, 9).x, y: dShelf.minY), scale: 1, look: marbleP)

    // ---- Tray ----
    let T = L.tray
    let trayPath = rr(T, u * 0.4)
    P.castShadow(trayPath, lift: u * 0.25)
    let trayTex = woodImage(Int(T.width), Int(T.height), CHERRY)
    P.clipped(trayPath) {
        c.draw(trayTex, in: T)
        P.linear([gray(1, 0.18), gray(1, 0), gray(0, 0.15)], [0, 0.4, 1], CGPoint(x: 0, y: T.minY), CGPoint(x: 0, y: T.maxY))
    }
    P.innerShadow(trayPath, gray(1, 0.3), u * 0.06, u * 0.08, u * 0.2)
    P.innerShadow(trayPath, RGB(0.25, 0.1, 0.03).cg(0.5), -u * 0.05, -u * 0.07, u * 0.16)
    let counts = ["2", "1", "0", "1"]
    let n = 4
    let pad = u * 0.22
    let wellsW = L.goInTray ? T.width - 2 * L.goR - 2 * pad : T.width
    var badges: [(CGPoint, String, Bool)] = []
    for i in 0..<n {
        var cell: CGRect
        if L.trayVertical {
            let cols = 2, rows = 2
            let cw = (wellsW - pad * CGFloat(cols + 1)) / CGFloat(cols), ch = (T.height - pad * CGFloat(rows + 1)) / CGFloat(rows)
            cell = CGRect(x: T.minX + pad + CGFloat(i % cols) * (cw + pad), y: T.minY + pad + CGFloat(i / cols) * (ch + pad), width: cw, height: ch)
        } else {
            let cw = (wellsW - pad * CGFloat(n + 1)) / CGFloat(n)
            cell = CGRect(x: T.minX + pad + CGFloat(i) * (cw + pad), y: T.minY + pad, width: cw, height: T.height - 2 * pad)
        }
        let empty = counts[i] == "0"
        let well = rr(cell, u * 0.28)
        P.clipped(well) {
            P.fill(well, (empty ? RGB(0.56, 0.35, 0.20) : RGB(0.66, 0.42, 0.24)).cg())
            P.grain(cell, alpha: 0.5, mode: .multiply, scale: 0.6)
        }
        P.innerShadow(well, RGB(0.2, 0.08, 0.02).cg(0.7), u * 0.07, u * 0.11, u * 0.16)
        P.innerShadow(well, gray(1, 0.18), -u * 0.03, -u * 0.05, u * 0.14)
        if empty {   // empty slot: a dashed outline pressed into the well floor
            c.saveGState()
            c.addPath(rr(cell.insetBy(dx: u * 0.13, dy: u * 0.13), u * 0.18)); c.setLineDash(phase: 0, lengths: [u * 0.10, u * 0.09])
            c.setLineWidth(u * 0.035); c.setStrokeColor(CREAM.cg(0.55)); c.strokePath()
            c.restoreGState()
        }
        // the piece fills about 70% of its well; the count badge overlaps the well's top-right corner
        let ext = [(2.15, 1.0), (2.1, 0.9), (1.15, 1.45), (1.24, 1.6)][i]   // piece extents in u at scale 1
        let ps = min(cell.width * 0.74 / (u * CGFloat(ext.0)), cell.height * 0.74 / (u * CGFloat(ext.1)))
        P.trayPiece(i, CGPoint(x: cell.midX, y: cell.midY), ps, bare: empty)
        badges.append((CGPoint(x: cell.maxX - u * 0.10, y: cell.minY + u * 0.10), counts[i], empty))
    }
    for (bp, txt, empty) in badges { P.badge(bp, u * 0.34, txt, dim: empty) }

    // ---- HUD ----
    P.roundButton(L.home, L.buttonR, RGB(0.93, 0.80, 0.62)) { p, r in P.embossedIcon(P.housePath(p, r), BLUE.cg()) }
    P.roundButton(L.restart, L.buttonR, RGB(0.93, 0.80, 0.62)) { p, r in P.embossedIcon(P.restartPath(p, r), RED.scaled(0.95).cg()) }

    // plaque: pieces used (ramp icon + count) | three stars that light while the count stays low
    let used = 4
    let PL = L.plaque
    let plaque = rr(PL, PL.height * 0.42)
    P.beechPart(plaque, lift: u * 0.16, seed: 5)
    let ph = PL.height
    let icx = PL.minX + ph * 0.55
    P.piecesIcon(CGPoint(x: icx, y: PL.midY), ph * 0.60)
    P.text("\(used)", CGPoint(x: icx + ph * 0.66, y: PL.midY), size: ph * 0.56, color: INK.cg())
    c.move(to: CGPoint(x: icx + ph * 1.08, y: PL.minY + ph * 0.18)); c.addLine(to: CGPoint(x: icx + ph * 1.08, y: PL.maxY - ph * 0.18))
    c.setStrokeColor(RGB(0.45, 0.25, 0.1).cg(0.35)); c.setLineWidth(ph * 0.035); c.strokePath()
    let starsX0 = icx + ph * 1.62
    let sGap = min((PL.maxX - ph * 0.55 - starsX0) / 2, ph * 0.95)
    let limits = [5, 4, 3]
    for i in 0..<3 {
        let sc = CGPoint(x: starsX0 + CGFloat(i) * sGap, y: PL.midY + ph * 0.02)
        P.goldStar(sc, ph * 0.33, filled: used <= limits[i], rot: CGFloat(i - 1) * 0.08)
    }

    // Go button: a turned wooden knob with a green lacquered dome
    P.goKnob(L.go, L.goR)

    // ---- Lighting: soft key-light pool from top-left, gentle falloff (the table grain stays visible) ----
    c.saveGState()
    c.setBlendMode(.softLight)
    P.radial([RGB(1, 0.92, 0.76).cg(0.7), gray(0.5, 0), gray(0, 0.3)], [0, 0.55, 1],
             CGPoint(x: P.W * 0.3, y: P.H * 0.15), 0, CGPoint(x: P.W * 0.3, y: P.H * 0.15), hypot(P.W, P.H) * 0.9)
    c.restoreGState()
    // a light edge falloff, centred on the frame (not a hard black ring)
    let mid = CGPoint(x: P.W / 2, y: P.H / 2)
    P.radial([gray(0, 0), gray(0, 0), gray(0.05, 0.22)], [0, 0.6, 1], mid, 0, mid, hypot(P.W, P.H) * 0.55)

    // ---- Post: colour ----
    let img = c.makeImage()!
    var ci = CIImage(cgImage: img)
    let ext = ci.extent
    let cc = CIFilter(name: "CIColorControls")!
    cc.setValue(ci, forKey: kCIInputImageKey); cc.setValue(1.08, forKey: kCIInputSaturationKey); cc.setValue(1.03, forKey: kCIInputContrastKey)
    ci = cc.outputImage!.cropped(to: ext)
    let ctx = CIContext(options: [.workingColorSpace: sRGB])
    let final = ctx.createCGImage(ci, from: ext, format: .RGBA8, colorSpace: sRGB)!

    let url = URL(fileURLWithPath: out)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, final, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
    CGImageDestinationFinalize(dest)
    print("wrote \(out)")
}

// MARK: - Layouts

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."

// Every device shows the same board proportions (and so the same peg grid and the same level).
let boardAspect: CGFloat = 1555.0 / 1055.0

// iPad 2388x1668: board centred on top; the tray spans the board frame's full width, Go knob inset at its right end.
do {
    let W: CGFloat = 2388
    let bh: CGFloat = 1062, bw = (bh * boardAspect).rounded()
    let board = CGRect(x: ((W - bw) / 2).rounded(), y: 214, width: bw, height: bh)
    let u = bh / 8.8
    let trayW = bw + u * 0.64, goR: CGFloat = 114
    let x0 = (W - trayW) / 2
    let trayY: CGFloat = 1348, trayH: CGFloat = 272
    let tray = CGRect(x: x0, y: trayY, width: trayW, height: trayH)
    render(2388, 1668, Layout(
        board: board,
        tray: tray,
        trayVertical: false,
        home: CGPoint(x: 150, y: 110), restart: CGPoint(x: W - 150, y: 110), buttonR: 76,
        plaque: CGRect(x: W / 2 - 330, y: 34, width: 660, height: 132),
        go: CGPoint(x: tray.maxX - u * 0.22 - goR, y: tray.midY), goR: goR, goInTray: true), "\(outDir)/ipad.jpg")
}

// iPhone 2556x1179: board left, side panel right. Both stay inside the safe area:
// at least 59 pt (177 px) from either long edge and 21 pt (63 px) above the bottom edge.
do {
    let px0: CGFloat = 1790, pw: CGFloat = 2376 - 1790
    let bh: CGFloat = 1010
    let board = CGRect(x: 216, y: 66, width: (bh * boardAspect).rounded(), height: bh)
    render(2556, 1179, Layout(
        board: board,
        tray: CGRect(x: px0, y: 340, width: pw, height: 540),
        trayVertical: true,
        home: CGPoint(x: px0 + 76, y: 106), restart: CGPoint(x: px0 + pw - 76, y: 106), buttonR: 68,
        plaque: CGRect(x: px0, y: 190, width: pw, height: 122),
        go: CGPoint(x: px0 + pw / 2, y: 993), goR: 100), "\(outDir)/iphone.jpg")
}
