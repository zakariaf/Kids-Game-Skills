// Ramps.swift - colour as three-stop ramps (shadow, base, light) instead of one colour times light.
//
// Lighting decides a POSITION s in 0...1 on a hand-authored ramp; the ramp returns the colour.
// So a red stays red in shade and a yellow turns orange, never mustard.
// Ramps are authored and indexed in sRGB display values; lighting maths that adds or multiplies
// light runs in linear (see LayerBake.swift). Say which space each stage uses in a comment.
import CoreGraphics

struct RGB: Equatable {
    var r: CGFloat, g: CGFloat, b: CGFloat
    init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) { self.r = r; self.g = g; self.b = b }
    init(hex: UInt32) {
        self.init(CGFloat((hex >> 16) & 255) / 255, CGFloat((hex >> 8) & 255) / 255, CGFloat(hex & 255) / 255)
    }
    func mix(_ o: RGB, _ t: CGFloat) -> RGB { RGB(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    func cg(_ a: CGFloat = 1) -> CGColor {
        CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [r, g, b, a])!
    }
    /// sRGB display value to linear light, per channel.
    var linear: SIMD3<Float> {
        func l(_ c: CGFloat) -> Float { Float(c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)) }
        return SIMD3(l(r), l(g), l(b))
    }
    init(linear v: SIMD3<Float>) {
        func s(_ c: Float) -> CGFloat { let c = max(c, 0); return CGFloat(c <= 0.0031308 ? c * 12.92 : 1.055 * powf(c, 1 / 2.4) - 0.055) }
        self.init(s(v.x), s(v.y), s(v.z))
    }
}

/// One pigment. Every stop is chosen by hand; nothing is derived by multiplying the base.
struct Ramp3: Equatable {
    var shadow: RGB, base: RGB, light: RGB

    /// s = 0 deepest shade, 0.5 the surface facing the viewer, 1 fully lit.
    /// The lower half eases (smoothstep) so the shade rolls in softly; the upper half is linear.
    func at(_ s: CGFloat) -> RGB {
        let s = min(max(s, 0), 1)
        if s < 0.5 { let t = s * 2; return shadow.mix(base, t * t * (3 - 2 * t)) }
        return base.mix(light, (s - 0.5) * 2)
    }

    /// Blend two ramps (wet mixing, a rainbow band). `t` runs across the join; where two bands meet
    /// (t near 0.5) the deep stop moves toward base and base toward light, so green + blue does not turn to mud.
    static func blend(_ a: Ramp3, _ b: Ramp3, _ t: CGFloat) -> Ramp3 {
        var m = Ramp3(shadow: a.shadow.mix(b.shadow, t), base: a.base.mix(b.base, t), light: a.light.mix(b.light, t))
        let meet = 4 * t * (1 - t)
        m.shadow = m.shadow.mix(m.base, 0.45 * meet)
        m.base = m.base.mix(m.light, 0.60 * meet)
        return m
    }
}

/// A starting point for authoring, never the final word: shadow shifts hue and gains saturation,
/// light shifts the other way and gains value. Then adjust every stop by eye on a rendered swatch.
/// `shadowHue` and `lightHue` are in turns (0.03 = about 11 degrees).
func draftRamp(base: RGB, shadowHue: CGFloat = 0.03, lightHue: CGFloat = -0.02,
               shadowValue: CGFloat = 0.58, lightValue: CGFloat = 1.18) -> Ramp3 {
    func shifted(_ c: RGB, hue dh: CGFloat, value k: CGFloat, sat ks: CGFloat) -> RGB {
        var (h, s, v) = c.hsv
        h = (h + dh).truncatingRemainder(dividingBy: 1); if h < 0 { h += 1 }
        return RGB(hsv: (h, min(s * ks, 1), min(v * k, 1)))
    }
    return Ramp3(shadow: shifted(base, hue: shadowHue, value: shadowValue, sat: 1.15),
                 base: base,
                 light: shifted(base, hue: lightHue, value: lightValue, sat: 0.85))
}

extension RGB {
    var hsv: (CGFloat, CGFloat, CGFloat) {
        let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
        var h: CGFloat = 0
        if d > 0 {
            if mx == r { h = ((g - b) / d).truncatingRemainder(dividingBy: 6) }
            else if mx == g { h = (b - r) / d + 2 } else { h = (r - g) / d + 4 }
            h /= 6; if h < 0 { h += 1 }
        }
        return (h, mx == 0 ? 0 : d / mx, mx)
    }
    init(hsv: (CGFloat, CGFloat, CGFloat)) {
        let (h, s, v) = hsv, i = floor(h * 6), f = h * 6 - i
        let p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s)
        switch Int(i) % 6 {
        case 0: self.init(v, t, p)
        case 1: self.init(q, v, p)
        case 2: self.init(p, v, t)
        case 3: self.init(p, q, v)
        case 4: self.init(t, p, v)
        default: self.init(v, p, q)
        }
    }
}

/// Two ramps from two DIFFERENT looks, to show the method is not one palette.
enum ExampleRamps {
    /// Worked example (the cut-paper game's red and yellow, from its art bible). Note the yellow's
    /// shadow stop is an orange, not a darker yellow.
    static let posterRed = Ramp3(shadow: RGB(hex: 0x8E0718), base: RGB(hex: 0xE2141F), light: RGB(hex: 0xFF4B3E))
    static let posterYellow = Ramp3(shadow: RGB(hex: 0xEE9200), base: RGB(hex: 0xFFC60A), light: RGB(hex: 0xFFE74F))
    /// A muted felt look: low saturation, shadows lean to plum, lights to cream. (Illustrative values.)
    static let feltMoss = Ramp3(shadow: RGB(hex: 0x3E4A3A), base: RGB(hex: 0x6F8A55), light: RGB(hex: 0xB9C98A))
    static let feltRose = Ramp3(shadow: RGB(hex: 0x7A3A4E), base: RGB(hex: 0xC97A82), light: RGB(hex: 0xF2C2B4))
}

/// Check a rendered picture against the table. The expected colour is TYPED AGAIN here on purpose:
/// a check that reads the numbers it checks proves nothing.
/// `pixels` are BGRA8 premultiplied; only fully covered pixels count.
func meanCoveredColour(_ pixels: [UInt8]) -> RGB? {
    var sum = SIMD3<Double>(0, 0, 0), n = 0.0
    var i = 0
    while i + 3 < pixels.count {
        if pixels[i + 3] == 255 {
            sum += SIMD3(Double(pixels[i + 2]), Double(pixels[i + 1]), Double(pixels[i]))
            n += 1
        }
        i += 4
    }
    guard n > 0 else { return nil }
    let m = sum / (n * 255)
    return RGB(CGFloat(m.x), CGFloat(m.y), CGFloat(m.z))
}
func colourOff(_ a: RGB, _ b: RGB) -> CGFloat { max(abs(a.r - b.r), abs(a.g - b.g), abs(a.b - b.b)) * 255 }
