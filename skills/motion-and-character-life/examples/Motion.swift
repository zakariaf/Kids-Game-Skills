// Motion.swift: the vocabulary every timeline and animator uses.
// Pure: no engine, no clock. Times are milliseconds (Double) in timelines, seconds in springs.
// Generalised from a shipped SpriteKit game; works with any engine.

import Foundation

/// Named eases. Each key's ease describes the move that ARRIVES at that key.
public enum Ease: Sendable {
    case linear, hold
    case inQuad, outQuad
    case inOut                          // cubic: peak speed 3x the mean. Body moves inside a beat only.
    case smooth                         // smoothstep: peak 1.5x. Camera, light, anything that moves the whole screen.
    case outCubic, inCubic, outExpo
    case outBack(Double)                // overshoot amount; 1.7 is the classic, 1.2-1.6 is gentler
    case spring(response: Double, damping: Double)   // SwiftUI meaning, seconds

    /// `x` is progress 0...1 through the segment, `ms` the segment length (springs need real time).
    public func callAsFunction(_ x: Double, duration ms: Double) -> Double {
        let x = min(max(x, 0), 1)
        switch self {
        case .linear: return x
        case .hold: return x >= 1 ? 1 : 0
        case .inQuad: return x * x
        case .outQuad: return 1 - (1 - x) * (1 - x)
        case .inOut: return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
        case .smooth: return x * x * (3 - 2 * x)
        case .outCubic: return 1 - pow(1 - x, 3)
        case .inCubic: return x * x * x
        case .outExpo: return x >= 1 ? 1 : 1 - pow(2, -10 * x)
        case .outBack(let s): let u = x - 1; return 1 + (s + 1) * u * u * u + s * u * u
        case .spring(let r, let z): return springStep(x * ms / 1000, response: r, damping: z)
        }
    }
}

/// Closed-form 0 -> 1 step response of a damped spring. `t` in seconds.
/// response = period of the undamped swing; damping = fraction of critical (1 = no overshoot).
public func springStep(_ t: Double, response r: Double, damping z: Double) -> Double {
    if t <= 0 { return 0 }
    let w = 2 * Double.pi / r
    if z >= 1 { return 1 - exp(-w * t) * (1 + w * t) }
    let wd = w * sqrt(1 - z * z)
    return 1 - exp(-z * w * t) * (cos(wd * t) + z * w / wd * sin(wd * t))
}

/// Ring-down after a knock: 0 -> peak -> 0. Slosh, jiggle, wobble. `ms` since the knock.
public func springKick(_ ms: Double, response r: Double, damping z: Double) -> Double {
    if ms <= 0 { return 0 }
    let t = ms / 1000, w = 2 * Double.pi / r, wd = w * sqrt(max(1e-6, 1 - z * z))
    return exp(-z * w * t) * sin(wd * t)
}

public struct Key: Sendable {
    public var ms, v: Double
    public var e: Ease
    public init(_ ms: Double, _ v: Double, _ e: Ease = .inOut) { self.ms = ms; self.v = v; self.e = e }
}

/// Keyframe track. Before the first key: its value; after the last: its value.
/// A spring ease keeps ringing until the next key starts, so motion never stops dead.
public func track(_ ms: Double, _ keys: [Key]) -> Double {
    guard let first = keys.first else { return 0 }
    if ms <= first.ms { return first.v }
    for i in 1..<keys.count where ms < keys[i].ms {
        let a = keys[i - 1], b = keys[i]
        return a.v + (b.v - a.v) * b.e((ms - a.ms) / (b.ms - a.ms), duration: b.ms - a.ms)
    }
    return keys[keys.count - 1].v
}

/// 0 before `a`, 1 after `b`, eased between.
public func ramp(_ ms: Double, _ a: Double, _ b: Double, _ e: Ease = .inOut) -> Double {
    e((ms - a) / (b - a), duration: b - a)
}

/// A spring that starts at `at` and settles forever after; no end time needed.
public func springFrom(_ ms: Double, at: Double, response: Double, damping: Double) -> Double {
    springStep((ms - at) / 1000, response: response, damping: damping)
}

@inlinable public func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

/// Smoothstep between two edges (any unit).
@inlinable public func smooth(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
    let t = min(max((x - e0) / (e1 - e0), 0), 1)
    return t * t * (3 - 2 * t)
}

/// Interactive, interruptible spring for anything a finger can push. Change `target` any frame.
/// Integrated on sub-steps of at most 4 ms, with the frame time capped, so a long frame cannot explode it.
public struct LiveSpring: Sendable {
    public var value, velocity, target, response, damping: Double
    public init(_ v: Double = 0, response: Double = 0.38, damping: Double = 0.5) {
        value = v; velocity = 0; target = v; self.response = response; self.damping = damping
    }
    public mutating func step(_ dt: Double) {
        let dt = dt.isFinite ? min(max(dt, 0), 0.05) : 0
        guard dt > 0 else { return }
        let w = 2 * Double.pi / response, n = max(1, Int((dt / 0.004).rounded(.up))), h = dt / Double(n)
        for _ in 0..<n {
            velocity += (w * w * (target - value) - 2 * damping * w * velocity) * h   // semi-implicit Euler
            value += velocity * h
        }
    }
}
