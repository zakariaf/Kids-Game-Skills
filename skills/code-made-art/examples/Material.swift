// Material.swift - ONE function owns the look.
//
// Every prop, plant, building and creature calls `material(_:_:)` and nothing else to put paint down.
// Changing the game's look therefore means changing this one function (plus the style filter and the
// ramps), never hunting through 40 prop functions.
//
// A real game has ONE look and so one recipe. This example carries two very different recipes,
// felt-and-stitch and three-ink linocut, only to show that the same props and the same call site
// produce unrelated styles. (The worked example game's version of this function made cut paper:
// contact shadow, pale card core shown as thickness, brush streaks, fold shade, lit bevel.)
import CoreGraphics

/// Bitmap context in BGRA8 premultiplied sRGB, y up, 1 unit = 1 pixel. Keep ONE factory so every canvas agrees.
func bitmap(_ w: Int, _ h: Int) -> CGContext {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    c.interpolationQuality = .high
    return c
}

/// What a surface is, independent of the look.
struct Surface {
    var ramp: Ramp3
    /// How far the piece floats above what is behind it, in design units. Drives the contact shadow.
    var lift: CGFloat = 4
    /// Colour of the shadow this piece throws: chosen per SURFACE it falls on (grass, sky, water), never black.
    var shadowInk: RGB
}

/// Everything that makes a look, as data. Written from the art bible (owned by `art-direction`).
struct LookRecipe {
    enum Kind { case felt, linocut }
    var kind: Kind
    var filter: StyleFilter
    /// The colour of the ground the art sits on (felt backing, printing paper).
    var paper: RGB
    /// Light comes FROM this direction (unit vector, y up). Same numbers as the runtime light rig.
    var lightFrom = CGPoint(x: -0.55, y: 0.83)

    static let felt = LookRecipe(kind: .felt, filter: .feltFuzz(step: 3.2, amp: 0.9), paper: RGB(hex: 0xE9DFCB))
    static let linocut = LookRecipe(kind: .linocut, filter: .inkWobble(wavelength: 60, amp: 1.6), paper: RGB(hex: 0xF3EBDD))
}

final class Canvas {
    let ctx: CGContext, u: CGFloat, look: LookRecipe
    var rng: RNG
    init(width: Int, height: Int, u: CGFloat, look: LookRecipe, name: String) {
        ctx = bitmap(width, height); self.u = u; self.look = look; rng = RNG(named: name)
    }

    /// Clean path in, finished paint out. The only drawing call props are allowed to make.
    func material(_ clean: CGPath, _ s: Surface) {
        let path = look.filter.apply(clean, &rng, u: u)
        switch look.kind {
        case .felt: felt(path, s)
        case .linocut: linocut(path, s)
        }
    }

    // MARK: felt and stitch

    private func felt(_ path: CGPath, _ s: Surface) {
        let c = ctx, box = path.boundingBoxOfPath, L = s.lift * u
        // 1. soft contact shadow in the surface's own ink, offset away from the light, softer the higher it floats
        c.saveGState()
        c.setShadow(offset: CGSize(width: -look.lightFrom.x * L * 0.9, height: -look.lightFrom.y * L * 0.9),
                    blur: L * 1.6, color: s.shadowInk.cg(0.38))
        c.addPath(path); c.setFillColor(s.ramp.base.cg()); c.fillPath()
        c.restoreGState()
        // 2. face: ramp position from the light direction (0.38 turned away ... 0.62 toward), never a multiply
        c.saveGState(); c.addPath(path); c.clip()
        let mid = CGPoint(x: box.midX, y: box.midY), reach = max(box.width, box.height) * 0.6
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                           colors: [s.ramp.at(0.62).cg(), s.ramp.at(0.5).cg(), s.ramp.at(0.36).cg()] as CFArray,
                           locations: [0, 0.5, 1])!
        c.drawLinearGradient(g, start: mid + look.lightFrom * reach, end: mid - look.lightFrom * reach,
                             options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        // 3. pile: short fibres in the ramp's light and shadow stops, count scales with area so density is constant
        let fibres = Int(box.width * box.height / (26 * u * u))
        c.setLineCap(.round)
        for _ in 0..<fibres {
            let p = CGPoint(x: rng.f(box.minX, box.maxX), y: rng.f(box.minY, box.maxY))
            let d = CGPoint.polar(rng.f(0, 2 * .pi), rng.f(1.5, 4) * u)
            c.setStrokeColor((rng.chance(0.5) ? s.ramp.light : s.ramp.shadow).cg(rng.f(0.10, 0.28)))
            c.setLineWidth(rng.f(0.5, 1.1) * u)
            c.move(to: p); c.addLine(to: p + d); c.strokePath()
        }
        c.restoreGState()
        // 4. hairs that cross the edge (what makes felt read as felt rather than a flat fill)
        c.saveGState(); c.setLineWidth(0.7 * u)
        for ring in densePoints(path, spacing: 2.5 * u) {
            for p in ring where rng.chance(0.55) {
                let d = CGPoint.polar(rng.f(0, 2 * .pi), rng.f(1, 3.2) * u)
                c.setStrokeColor(s.ramp.at(rng.f(0.35, 0.6)).cg(0.7))
                c.move(to: p); c.addLine(to: p + d); c.strokePath()
            }
        }
        // 5. running stitch inside the edge, thread from the light stop
        c.setStrokeColor(s.ramp.light.mix(look.paper, 0.4).cg(0.95)); c.setLineWidth(1.4 * u)
        c.addPath(stitches(path, inset: 5, dash: 4, gap: 3, u: u)); c.strokePath()
        c.restoreGState()
    }

    // MARK: three-ink linocut

    private func linocut(_ path: CGPath, _ s: Surface) {
        let c = ctx, box = path.boundingBoxOfPath
        // 1. key block printed slightly out of register in the shadow ink: hard offset, no blur
        let reg = CGPoint(x: rng.f(1.5, 3), y: -rng.f(1.5, 3)) * u
        c.saveGState(); c.translateBy(x: reg.x, y: reg.y)
        c.addPath(path); c.setFillColor(s.ramp.shadow.cg()); c.fillPath(); c.restoreGState()
        // 2. flat colour block
        c.saveGState(); c.addPath(path); c.clip()
        c.setFillColor(s.ramp.base.cg()); c.fill(box.insetBy(dx: -2, dy: -2))
        // 3. carved lines: where the light falls, the block was cut away and paper shows; lines thicken toward the light
        let along = look.lightFrom, across = along.perp, mid = CGPoint(x: box.midX, y: box.midY)
        let reach = max(box.width, box.height), spacing = 6 * u
        var t = -reach / 2
        while t < reach / 2 {
            let k = Float((t / (reach / 2) + 1) / 2)                            // 0 away from the light, 1 toward it
            let w = CGFloat(smoothstep(0.45, 1, k)) * 2.6 * u
            if w > 0.25 * u {
                let p = mid + along * t
                c.setStrokeColor(s.ramp.light.mix(look.paper, 0.5).cg()); c.setLineWidth(w)
                c.move(to: p - across * reach); c.addLine(to: p + across * reach); c.strokePath()
            }
            t += spacing
        }
        // 4. ink that did not take: tiny paper-coloured specks, seeded
        let specks = Int(box.width * box.height / (900 * u * u))
        c.setFillColor(look.paper.cg(0.85))
        for _ in 0..<specks {
            let r = rng.f(0.4, 1.2) * u
            c.fillEllipse(in: CGRect(x: rng.f(box.minX, box.maxX), y: rng.f(box.minY, box.maxY), width: r, height: r))
        }
        c.restoreGState()
    }
}
