// Imitated input: plausible but nasty finger tracks with fixed seeds, used as a regression corpus.
//
// In a real project this is its own module (for example `GameSamples`) that depends only on the pure core,
// and is linked by tests and review tools, never by the app.
// Uses `Vec2` and `Box` from Layout.swift.

import simd

// MARK: determinism

/// SplitMix64: tiny, fast, seedable, identical on every platform. The only randomness the game model uses.
/// Passed `inout`; never a global, never `SystemRandomNumberGenerator` inside the model.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(_ seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    /// 24 bits of precision in 0..<1.
    public mutating func unit() -> Float { Float(next() >> 40) / Float(1 << 24) }
    public mutating func range(_ lo: Float, _ hi: Float) -> Float { lo + (hi - lo) * unit() }

    /// One stream per subsystem from one entity seed: reproducible, but the animator's blinks do not
    /// march in step with the walker's turns. Hash the tag in; plain `seed + 1` streams correlate.
    public static func stream(_ seed: UInt64, _ subsystem: Subsystem) -> SeededRandom {
        var mix = SeededRandom(seed ^ (subsystem.rawValue &* 0xD6E8_FEB8_6659_FD93))
        return SeededRandom(mix.next())
    }
    public enum Subsystem: UInt64 { case body = 1, animator, walker, placement, sound }
}

// MARK: one touch sample

public struct TouchSample: Equatable, Sendable {
    public var position: Vec2
    /// Seconds since the track began. The harness adds its own simulated clock.
    public var time: Double
    /// Contact radius in points. Palms and flat fingers are big; the engine must cope with both.
    public var radius: Float
    public init(_ p: Vec2, time: Double, radius: Float = 12) { position = p; self.time = time; self.radius = radius }
}

// MARK: the corpus

/// Shapes a small child actually makes, plus the cases that break engines.
/// Add a case whenever a review or a crash finds a new kind of input; never remove one.
public enum Sample: String, CaseIterable, Sendable {
    // Ordinary marks.
    case dot, tap, wiggle, line, slash, circle, spiral, zigzag, loops, star
    // Several fingers.
    case twoFingers, threeDots, fiveFingers
    // Nasty: these found real bugs in the worked example.
    case fullScreen   // one finger all over the screen for 25 s
    case offScreen    // starts and ends outside the screen
    case underUI      // drawn across the tool row
    case still        // finger down, not moving, 1.5 s
    case palm         // huge contact radius
    case cancelled    // the system takes the touch away mid-stroke (rotation, notification, gesture)
    case mash         // twenty taps in two seconds in one spot

    /// Finger tracks in points, y up. More than one track means several fingers at once.
    /// Tremble, uneven speed and random size, tilt and position make each seed a different child.
    public func tracks(_ rng: inout SeededRandom, screen: Box) -> [[TouchSample]] {
        let m = screen.shortest
        let c = screen.center + Vec2(rng.range(-0.15, 0.15), rng.range(-0.15, 0.15)) * m
        let s = m * rng.range(0.12, 0.30), tilt = rng.range(-0.35, 0.35), phase0 = rng.range(0, 6)
        var shakeRng = SeededRandom(rng.next()), phase = phase0
        func rotated(_ v: Vec2) -> Vec2 { Vec2(v.x * cosf(tilt) - v.y * sinf(tilt), v.x * sinf(tilt) + v.y * cosf(tilt)) }
        func trace(_ seconds: Float, radius: Float = 12, _ f: (Float) -> Vec2) -> [TouchSample] {
            let n = max(2, Int(seconds * 60))
            phase += 1
            return (0...n).map { i in
                let t = Float(i) / Float(n)
                let shake = Vec2(shakeRng.range(-1, 1), shakeRng.range(-1, 1)) * m * 0.0018
                let drift = Vec2(sinf(t * 9 + phase), cosf(t * 7 + phase * 2)) * s * 0.07
                return TouchSample(c + rotated(f(t)) * s + drift + shake, time: Double(t * seconds), radius: radius)
            }
        }
        func one(_ p: Vec2) -> [TouchSample] { [TouchSample(p, time: 0)] }
        let tau = Float.pi * 2
        switch self {
        case .dot: return [(0..<4).map { TouchSample(c + Vec2(Float($0) * 0.4, 0), time: Double($0) * 0.016) }]
        case .tap: return [one(c)]
        case .wiggle: return [trace(0.3) { Vec2(sinf($0 * 20), cosf($0 * 17)) * 0.12 }]
        case .line: return [trace(0.7) { Vec2(($0 * 2 - 1) * 1.6, 0.12 * sinf($0 * 5)) }]
        case .slash: return [trace(0.5) { Vec2($0 * 2 - 1, $0 * 2 - 1) * 1.1 }]
        case .circle: return [trace(1.2) { Vec2(cosf($0 * tau * 1.05), sinf($0 * tau * 1.05) * 0.85) * 0.8 }]
        case .spiral: return [trace(3) { Vec2(cosf($0 * tau * 3), sinf($0 * tau * 3)) * (0.15 + 1.3 * $0) }]
        case .zigzag: return [trace(2.2) { Vec2(($0 * 2 - 1) * 1.4, 0.9 * sinf($0 * 28)) }]
        case .loops: return [trace(2.5) { Vec2(($0 * 2 - 1) * 1.3 + 0.55 * cosf($0 * 26), 0.7 * sinf($0 * 26)) }]
        case .star:
            return [trace(2) { t in
                let k = Float(Int(t * 5)), u = t * 5 - floorf(t * 5), a = k * tau * 0.4, b = (k + 1) * tau * 0.4
                let p = Vec2(sinf(a), cosf(a)), q = Vec2(sinf(b), cosf(b))
                return (p + (q - p) * u) * 1.3
            }]
        case .twoFingers:
            return [trace(1.4) { Vec2(-0.8 + 0.4 * sinf($0 * 14), 1 - $0 * 2) }, trace(1.4) { Vec2(0.1 + 0.4 * sinf($0 * 12), 1 - $0 * 2) }]
        case .threeDots: return [one(c), one(c + Vec2(m * 0.12, m * 0.02)), one(c + Vec2(m * 0.05, m * 0.10))]
        case .fiveFingers: return (0..<5).map { i in trace(1.0) { Vec2(Float(i) * 0.35 - 0.7, 0.5 - $0) } }
        case .fullScreen:
            var p = screen.center, v = Vec2(1, 0.6) * m * 0.05, out: [TouchSample] = []
            for i in 0..<1500 {
                v += Vec2(rng.range(-1, 1), rng.range(-1, 1)) * m * 0.02
                v = v * 0.97 + (screen.center - p) * 0.004
                p = screen.clamp(p + v)
                out.append(TouchSample(p, time: Double(i) / 60))
            }
            return [out]
        case .offScreen: return [trace(1.6) { Vec2(-4 + 9 * $0, 2.2 * sinf($0 * 16)) }]
        case .underUI:
            // Pinned to the bottom edge, where tool rows live.
            return [trace(1) { Vec2(($0 * 2 - 1) * 1.2, 0.4 * sinf($0 * 18)) }.map {
                TouchSample(Vec2($0.position.x, screen.min.y + m * 0.08 + ($0.position.y - c.y)), time: $0.time)
            }]
        case .still: return [(0..<90).map { TouchSample(c, time: Double($0) / 60) }]
        case .palm: return [trace(1.2, radius: 60) { Vec2(($0 * 2 - 1) * 0.5, 0.2 * sinf($0 * 4)) }]
        case .cancelled: return [Array(trace(1.5) { Vec2($0 * 2 - 1, sinf($0 * 9) * 0.5) }.prefix(20))]
        case .mash: return (0..<20).map { i in [TouchSample(c + Vec2(rng.range(-6, 6), rng.range(-6, 6)), time: Double(i) * 0.1)] }
        }
    }

    /// Whether the system should cancel this track instead of the finger lifting.
    public var endsCancelled: Bool { self == .cancelled }
}
