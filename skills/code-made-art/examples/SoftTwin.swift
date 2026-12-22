// SoftTwin.swift - a quarter-resolution, pre-blurred copy of every baked layer, and the plane shadow.
//
// Depth of field and "focus moves to the overlay" are then a cross-fade between two textures the game
// already has, instead of a blur at run time. The twin costs 1/16 of the sharp layer's pixels.
import CoreGraphics

/// Quarter size, then three box passes per channel. Blur ALL FOUR premultiplied channels together:
/// premultiplied blur is correct; un-premultiplying first gives dark or bright fringes.
func softTwin(_ img: CGImage, radius: Int = 3) -> CGImage {
    let w = max(img.width / 4, 1), h = max(img.height / 4, 1), n = w * h
    let c = bitmap(w, h)
    c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))      // downsample first: the blur becomes cheap
    let d = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow
    for k in 0..<4 {
        var a = [Float](repeating: 0, count: n)
        for y in 0..<h { for x in 0..<w { a[y * w + x] = Float(d[y * row + x * 4 + k]) } }
        a = boxBlur3(a, w, h, radius: radius)                      // edges clamp, so borders do not darken
        for y in 0..<h { for x in 0..<w { d[y * row + x * 4 + k] = UInt8(min(max(a[y * w + x].rounded(), 0), 255)) } }
    }
    return c.makeImage()!
}

/// The shadow a whole plane throws on the plane behind it: its own small sprite, quarter resolution,
/// in the shadow ink, near and dark at the edge, wide and pale further out.
struct Drop {
    var shift: CGPoint               // stage px, y up
    var blur: CGFloat                // crisp part, stage px; the wide part is 2.6 times softer
    var ink: RGB
    var strength: CGFloat = 0.35
}

func planeShadow(of caster: CGImage, _ d: Drop) -> CGImage {
    let w = max(caster.width / 4, 1), h = max(caster.height / 4, 1)
    let c = bitmap(w, h); c.draw(caster, in: CGRect(x: 0, y: 0, width: w, height: h))
    let p = c.data!.assumingMemoryBound(to: UInt8.self), row = c.bytesPerRow
    var mask = [Float](repeating: 0, count: w * h)
    for y in 0..<h { for x in 0..<w { mask[y * w + x] = Float(p[y * row + x * 4 + 3]) / 255 } }
    let crisp = boxBlur3(mask, w, h, radius: Int((d.blur / 4).rounded()))
    let wide = boxBlur3(mask, w, h, radius: Int((d.blur * 2.6 / 4).rounded()))
    let dx = Int((d.shift.x / 4).rounded()), dy = Int((d.shift.y / 4).rounded())   // rows run downwards
    func at(_ m: [Float], _ x: Int, _ y: Int) -> Float { m[min(max(y, 0), h - 1) * w + min(max(x, 0), w - 1)] }
    let k = Float(d.strength), ink = [Float(d.ink.b), Float(d.ink.g), Float(d.ink.r)]
    var out = [UInt8](repeating: 0, count: w * h * 4)
    for y in 0..<h { for x in 0..<w {
        // two shadows combined as "light left": a near, crisp one and a wide one shifted half as far again
        let a = 1 - (1 - 0.72 * k * at(crisp, x - dx, y + dy)) * (1 - 0.5 * k * at(wide, x - dx * 3 / 2, y + dy * 3 / 2))
        let i = (y * w + x) * 4
        for j in 0..<3 { out[i + j] = UInt8((ink[j] * a * 255).rounded()) }      // premultiplied ink
        out[i + 3] = UInt8((a * 255).rounded())
    } }
    return image(fromBGRA: out, w, h)
}

/// Focus change as data: soft twins fade in over the sharp layers plane by plane from the BACK,
/// so only one or two planes are ever doubled (overdraw). Worked example timing: 300 ms fade, 60 ms stagger.
/// Returns the soft twin's alpha for `plane` (0 = farthest) at `ms` after focus was asked for.
func softAlpha(plane: Int, ms: Double, fade: Double = 300, stagger: Double = 60) -> Double {
    let t = (ms - Double(plane) * stagger) / fade
    let c = min(max(t, 0), 1)
    return c * c * (3 - 2 * c)
}
/// Hide the sharp layer once its twin is fully in: otherwise both are drawn and both cost.
func sharpVisible(plane: Int, ms: Double, fade: Double = 300, stagger: Double = 60) -> Bool {
    softAlpha(plane: plane, ms: ms, fade: fade, stagger: stagger) < 1
}
