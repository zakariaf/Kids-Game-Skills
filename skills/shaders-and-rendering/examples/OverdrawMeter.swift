// OverdrawMeter.swift - overdraw in screens and texture memory in bytes, computed by the scene itself.
//
// Overdraw: SpriteKit shades every pixel of a sprite's quad, transparent ones included. So the cost of scenery is the
// sum of the quad areas on screen, divided by the screen area: "screens". A full-screen opaque backdrop is 1.0; a
// ring-shaped sheet whose middle is empty still costs its whole rectangle.
//
// The scene computes the number, so a test, a review tool and a debug overlay all read the same value.
// Budgets in the worked example (guidance, pick your own): at most 3.5 screens of scenery at rest, 6 during any
// cross-fade or transition, where a sheet counts twice while it fades to its soft copy.
//
// Texture memory: decoded size, not file size. A texture costs width x height x 4 bytes once decoded, whatever the
// compressed file weighs. Decode at the pixels it will be drawn with (screen points x render scale), then memory
// follows the overdraw cap instead of the art's source resolution.

import SpriteKit

@MainActor enum OverdrawMeter {
    /// Screens of quad area that `sprites` shade inside `screen` (scene coordinates). Hidden and fully transparent sprites
    /// cost nothing. A rotated quad counts with its own area, not its bounding frame's.
    static func screens(_ sprites: [SKSpriteNode], in scene: SKScene) -> Double {
        let screen = CGRect(origin: .zero, size: scene.size)
        var sum = 0.0
        for s in sprites where !s.isHidden && s.alpha > 0 && s.parent != nil && s.inParentHierarchy(scene) {
            sum += area(of: s, on: screen, in: scene)
        }
        return sum / Double(screen.width * screen.height)
    }

    /// Pixels (in points squared) a sprite shades on screen, scaled for the part that lies on screen.
    static func area(of n: SKSpriteNode, on screen: CGRect, in root: SKNode) -> Double {
        guard let p = n.parent else { return 0 }
        let f = n.frame
        let a = p.convert(f.origin, to: root), b = p.convert(CGPoint(x: f.maxX, y: f.maxY), to: root)
        let r = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
        let seen = r.intersection(screen)
        guard r.width > 0, r.height > 0, !seen.isNull else { return 0 }
        var scale = CGSize(width: 1, height: 1), node: SKNode? = n
        while let m = node, m !== root { scale.width *= m.xScale; scale.height *= m.yScale; node = m.parent }
        let quad = abs(n.size.width * n.size.height * scale.width * scale.height / (n.xScale * n.yScale))
        return Double(quad * (seen.width * seen.height) / (r.width * r.height))
    }

    /// Bytes a set of decoded textures takes on the GPU (8-bit RGBA).
    static func bytes(_ textures: [SKTexture]) -> Int {
        textures.reduce(0) { $0 + Int($1.size().width * $1.size().height) * 4 }
    }

    /// Bytes a sheet will take before decoding it, from the manifest size and the scale it will be decoded at.
    /// Lets a test check the memory cap of a place without loading any art.
    static func plannedBytes(pixelSize: CGSize, decodeScale: CGFloat) -> Int {
        Int((pixelSize.width * decodeScale).rounded(.up) * (pixelSize.height * decodeScale).rounded(.up)) * 4
    }
}

// A test that samples overdraw every frame through the moments that stack the most layers, and says where the peak was:
//
//   @Test func neverMoreThanSixScreensOfScenery() async {
//       var peak = 0.0, at = ""
//       func sample(_ what: String) { let o = OverdrawMeter.screens(game.scenerySprites, in: game.scene); if o > peak { peak = o; at = what } }
//       for (name, act) in game.busiestMoments { await act(); for _ in 0..<120 { await game.run(seconds: 1.0 / 60); sample(name) } }
//       #expect(peak <= 6, "\(peak) screens at \(at)")
//   }
//
// What brings the number down, in order of value: crop every sheet to its ink box (alpha above a small threshold,
// padded for blur, snapped to an 8 px grid so half- and quarter-size copies stay whole); cut ring-shaped sheets into
// edge strips; merge sheets that never move against each other; cross-fade to soft copies plane by plane, not all at once.
