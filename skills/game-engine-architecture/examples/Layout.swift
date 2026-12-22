// Layout as a pure function of (size, safe area, points per cm).
//
// Lives in a pure module (no UIKit, no SpriteKit): CoreGraphics only for CGRect/CGSize.
// Everything is in scene points, origin bottom-left, y up. Rotation, split view and resizable
// windows all go through the same `init`; nothing branches on a device model.
//
// Neutral example: a row of tool buttons along the bottom (paint pots, instruments, stamps...),
// two corner toys at the top, and the play area that is left for critters. Rename to your game.

import CoreGraphics
import simd

// MARK: core geometry (in a real project these live in the pure core module)

public typealias Vec2 = SIMD2<Float>

public struct Box: Equatable, Sendable {
    public var min: Vec2, max: Vec2
    public init(min: Vec2, max: Vec2) { self.min = min; self.max = max }
    public init(_ r: CGRect) { self.init(min: Vec2(Float(r.minX), Float(r.minY)), max: Vec2(Float(r.maxX), Float(r.maxY))) }
    public var size: Vec2 { max - min }
    public var center: Vec2 { (min + max) / 2 }
    public var shortest: Float { Swift.min(size.x, size.y) }
    public func intersects(_ b: Box) -> Bool { min.x < b.max.x && b.min.x < max.x && min.y < b.max.y && b.min.y < max.y }
    public func contains(_ p: Vec2) -> Bool { p.x >= min.x && p.x <= max.x && p.y >= min.y && p.y <= max.y }
    public func clamp(_ p: Vec2) -> Vec2 { simd_clamp(p, min, max) }
}

/// The screen as the engine sees it: the shared geometry contract between layout, placement and play.
public struct PlayArea: Equatable, Sendable {
    public var screen: Box
    /// Safe-area insets already removed.
    public var safe: Box
    /// UI that characters must not stand behind or be born under.
    public var keepOut: [Box]
    public var pointsPerCm: Float

    /// Physical sizes derive from `pointsPerCm`, never from a device name.
    public var brushRadius: Float { Swift.min(0.6 * pointsPerCm, screen.shortest * 0.085) }
    /// How many critters share the screen: grows with area, inside fixed bounds.
    public var crowdLimit: Int { Int(Swift.min(Swift.max(screen.size.x * screen.size.y / 65_000, 4), 8)) }

    /// Nearest spot to `p` where a thing with this reach box is on screen and clear of `keepOut`.
    /// A NaN position (a bug upstream) falls back to the middle instead of crashing or vanishing.
    public func home(near p: Vec2, reach: Box) -> Vec2 {
        var room = Box(min: safe.min - reach.min, max: safe.max - reach.max)
        if room.min.x > room.max.x { room.min.x = room.center.x; room.max.x = room.min.x }
        if room.min.y > room.max.y { room.min.y = room.center.y; room.max.y = room.min.y }
        let q = room.clamp(p.x.isFinite && p.y.isFinite ? p : safe.center)
        func blocked(_ c: Vec2) -> Bool { keepOut.contains { $0.intersects(Box(min: c + reach.min, max: c + reach.max)) } }
        guard blocked(q) else { return q }
        // Slide out along each side of every blocked box; take the nearest free candidate.
        var xs = [q.x, room.min.x, room.max.x], ys = [q.y, room.min.y, room.max.y]
        for k in keepOut { xs += [k.min.x - reach.max.x - 1, k.max.x - reach.min.x + 1]; ys += [k.min.y - reach.max.y - 1, k.max.y - reach.min.y + 1] }
        var best = q, least = Float.infinity
        for x in xs { for y in ys {
            let c = room.clamp(Vec2(x, y)), d = simd_distance(c, q)
            if d < least, !blocked(c) { least = d; best = c }
        } }
        return best
    }
}

// MARK: device scale

public struct Insets: Equatable, Sendable {
    public var top, left, bottom, right: Double
    public init(top: Double = 0, left: Double = 0, bottom: Double = 0, right: Double = 0) {
        self.top = top; self.left = left; self.bottom = bottom; self.right = right
    }
}

public enum DeviceScale {
    /// iOS reports no physical screen size. The native pixel short side tells a small tablet from a big one.
    /// Values: phones and small tablets about 64 pt/cm (163 ppi at 1 pt per 1/163 in), large tablets about 52 (132 ppi).
    /// Keep this table next to its test; add a row when a new screen ships.
    public static func pointsPerCm(isPad: Bool, nativeShortSide: Int) -> Double {
        let smallTablet: Set<Int> = [1488, 1536]
        return !isPad || smallTablet.contains(nativeShortSide) ? 64 : 52
    }
}

// MARK: the layout

public struct Layout: Equatable, Sendable {
    /// The physical floor for anything a child touches, in cm. The number is an age-band rule
    /// (owned by the concept and its rules table); this file only turns it into points.
    public static let minTargetCm = 2.0
    /// Points for that floor on the densest screen in the matrix (the largest pt/cm): 2 cm x about 65.1 pt/cm
    /// on a 5.4-inch phone (375 pt across 1080 px at 476 ppi) = 130.1, rounded up to 131.
    /// Fixed rather than per device so a target never shrinks on a denser screen.
    public static let minTarget = 131.0

    public let size: CGSize, safe: Insets, pointsPerCm: Double
    /// Touch frames (what the finger hits) and drawn frames (what the eye sees) are separate on purpose.
    public private(set) var toolHits: [CGRect] = [], toolsDrawn: [CGRect] = []
    public private(set) var leftToy: CGRect = .zero, rightToy: CGRect = .zero
    /// A small corner for grown-ups. What it guards is out of scope here; only its frame is layout.
    public private(set) var grownUpCorner: CGRect = .zero

    /// Size classes from size only: no device-model checks anywhere.
    public var isLarge: Bool { min(size.width, size.height) >= 700 }
    public var isPortrait: Bool { size.height > size.width }
    /// A phone on its side: height is precious.
    public var isLow: Bool { !isLarge && !isPortrait }

    public init(size s: CGSize, safe: Insets, pointsPerCm: Double, tools: Int = 3) {
        size = s; self.safe = safe; self.pointsPerCm = pointsPerCm
        let u = CGFloat(Self.minTarget), big = min(s.width, s.height) >= 700, low = !big && s.width >= s.height
        let w = big ? min(176, s.width * 0.21) : u, h = big ? w * 1.08 : u + 6
        // Side insets matter in landscape (camera housing). Symmetric, so centred things stay centred.
        let side = max(safe.left, safe.right), usable = s.width - 2 * side
        let floor: CGFloat = low ? 0 : safe.bottom > 0 ? safe.bottom : 6
        let n = CGFloat(tools)
        if usable >= n * w {
            let gap = min(big ? 26 : 14, (usable - n * w) / (n + 1)), x0 = s.width / 2 - (n * w + (n - 1) * gap) / 2
            toolHits = (0..<tools).map { CGRect(x: x0 + CGFloat($0) * (w + gap), y: floor, width: w, height: h) }
        } else {
            // Too narrow for one row: the middle ones step up. Targets never shrink below the floor.
            toolHits = (0..<tools).map { i in
                let x = n > 1 ? (s.width - u) * CGFloat(i) / (n - 1) : (s.width - u) / 2
                return CGRect(x: x, y: floor + (i == 0 || i == tools - 1 ? 0 : h), width: u, height: h)
            }
        }
        // Drawn smaller on a phone on its side; the touch frame stays as large as ever.
        toolsDrawn = toolHits.map { low ? $0.insetBy(dx: $0.width * 0.15, dy: $0.height * 0.15) : $0 }
        let top = s.height - max(safe.top, 8), inset = max(side, 8)
        leftToy = CGRect(x: inset, y: top - u, width: u, height: u)
        rightToy = CGRect(x: s.width - inset - u, y: top - u, width: u, height: u)
        // 44 pt: deliberately small and out of the way, below the right toy.
        grownUpCorner = CGRect(x: s.width - inset - 44, y: rightToy.minY - 8 - 44, width: 44, height: 44)
    }

    /// Every child-facing touch frame, named for test messages.
    public var childTargets: [(String, CGRect)] {
        toolHits.enumerated().map { ("tool \($0)", $1) } + [("left toy", leftToy), ("right toy", rightToy)]
    }

    public var playArea: PlayArea {
        let inner = CGRect(x: safe.left, y: safe.bottom, width: size.width - safe.left - safe.right, height: size.height - safe.top - safe.bottom)
        return PlayArea(screen: Box(CGRect(origin: .zero, size: size)), safe: Box(inner),
                        keepOut: (toolsDrawn + [leftToy, rightToy]).map(Box.init), pointsPerCm: Float(pointsPerCm))
    }
}
