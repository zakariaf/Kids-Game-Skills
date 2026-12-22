// Animator.swift: one owner per animated body.
// `CritterAnimator` is the ONLY thing that computes a critter's pose. Acts are layered over a breathing,
// blinking idle; an act that cuts another short blends out of the last pose; outputs are clamped in one place.
// `Critter` (scene side) holds the animator, a wish queue and the single funnel that writes the node.
// Pure Swift: the engine node is behind a one-method protocol.

import Foundation

/// Everything a node needs to draw one frame of a critter. Units are the body's own units.
public struct Pose: Equatable, Sendable {
    public var offset = SIMD2<Double>(0, 0)   // hop, bob
    public var rotation = 0.0                 // radians
    public var squash = SIMD2<Double>(1, 1)   // width, height; width = 1 / sqrt(height) keeps the volume
    public var lean = 0.0                     // sideways bend that follows velocity
    public var arms = 0.0                     // -1 down ... 1 up; loose follow-through
    public var lids = SIMD2<Double>(0, 0)     // 0 open ... 1 closed, left and right
    public var look = SIMD2<Double>(0, 0)     // -1...1
    public var pupil = 1.0
    public var mouth = 0.0                    // 0 closed ... 1 wide
    public var joy = 0.0                      // lower lids pushed up into a laugh
    public var alpha = 1.0
    public init() {}

    /// Blends every field out of the pose another act was left in. k: 0 = all `a`, 1 = all self.
    mutating func takeOver(from a: Pose, _ k: Double) {
        func m(_ x: Double, _ y: Double) -> Double { lerp(x, y, k) }
        offset = a.offset + (offset - a.offset) * k
        squash = a.squash + (squash - a.squash) * k
        lids = a.lids + (lids - a.lids) * k
        look = a.look + (look - a.look) * k
        lean = m(a.lean, lean); arms = m(a.arms, arms); pupil = m(a.pupil, pupil)
        mouth = m(a.mouth, mouth); joy = m(a.joy, joy); alpha = m(a.alpha, alpha)
    }
}

/// Deterministic per-body randomness (SplitMix64), so two critters never breathe or blink in step.
public struct SeededRandom: Sendable {
    private var s: UInt64
    public init(_ seed: UInt64) { s = seed }
    public mutating func next() -> UInt64 {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    public mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }
}

/// Second-order spring for the animator's internal state, always stepped on the fixed sub-step.
struct Spring: Sendable {
    var x: Double, v = 0.0
    let k: Double, c: Double
    init(_ x: Double, frequency f: Double, damping z: Double) {
        self.x = x; let w = 2 * Double.pi * f; k = w * w; c = 2 * z * w
    }
    mutating func step(to target: Double, _ h: Double) { v += (k * (target - x) - c * v) * h; x += v * h }
}

public struct CritterAnimator: Sendable {
    public enum Act: Equatable, Sendable { case none, arrive, dance, giggle, wave }

    public private(set) var act: Act = .none
    public private(set) var actTime = 0.0
    /// Reduce Motion: acts tell their story with light, colour and the face only. Passed in, never read from the system.
    public var calm = false
    /// Direction of something interesting (the child's finger), or nil to glance about.
    public var attention: SIMD2<Double>?
    /// Published for the roamer: body speed against its mean, slow while feet are down, quick in the air.
    /// The roamer's time runs at this rate, so no foot slides. Mean over a stride is about 1.
    public private(set) var pace = 1.0

    /// Seconds per beat of the music the dances lock to (tempo owned by the sound side).
    public static let beat = 60.0 / 110

    private var time: Double, breathing = 0.0, gait = 0.0, leftover = 0.0
    private var squashSpring = Spring(1, frequency: 2.6, damping: 0.32)   // answers, landings, giggles
    private var leanSpring = Spring(0, frequency: 1.7, damping: 0.35)     // follows velocity
    private var lag = Spring(0, frequency: 1.5, damping: 0.22)            // loose follow-through for arms
    private var gaze = (Spring(0, frequency: 2.2, damping: 0.9), Spring(0, frequency: 2.2, damping: 0.9))
    private var glance = SIMD2<Double>(0, 0), nextGlance = 1.0
    private var blink = -1.0, nextBlink: Double
    private var lastHop = 0.0, extraHop: Double?
    private var rng: SeededRandom
    private var last = Pose(), from: Pose?

    public init(seed: UInt64) {
        rng = SeededRandom(seed &* 77 &+ 5)
        time = rng.range(0, 10)
        nextBlink = rng.range(1, 4)
    }

    /// Seconds. Lengths shared with a world director are asserted equal in a test.
    public static func length(of act: Act, calm: Bool = false) -> Double {
        switch act {
        case .none: 0
        case .arrive: (calm ? ArrivalDirector.calmTotal : ArrivalDirector.total) / 1000
        case .dance: 6 * beat
        case .giggle: 1.1
        case .wave: 1.6
        }
    }

    /// Starts an act. The same act again extends it instead of starting over (a dancing critter adds a hop);
    /// only `arrive` always begins anew.
    public mutating func play(_ a: Act) {
        if a == act, a != .arrive {
            if a == .dance { extraHop = extraHop ?? 0 } else if a == .giggle { squashSpring.v += 1.6 }
            return
        }
        from = act == .none ? nil : last
        act = a; actTime = 0; extraHop = nil
    }

    /// The smallest answer to a touch, cutting nothing short: a blink now and a little bob (calm: the blink only).
    public mutating func answer() {
        blink = 0; nextBlink = max(nextBlink, 1)
        if !calm { squashSpring.v += 0.9 }
    }

    /// - Parameters:
    ///   - dt: seconds since the last frame; hitches and bad values are swallowed.
    ///   - velocity: body velocity in units per second, from the roamer.
    public mutating func update(dt rawDt: Double, velocity rawVelocity: SIMD2<Double>) -> Pose {
        // 1. Harden inputs.
        let dt = rawDt.isFinite ? min(max(rawDt, 0), 0.1) : 0
        let vel = rawVelocity.x.isFinite && rawVelocity.y.isFinite
            ? SIMD2(min(max(rawVelocity.x, -400), 400), min(max(rawVelocity.y, -400), 400)) : .zero
        time += dt
        if act != .none {
            actTime += dt
            if actTime >= Self.length(of: act, calm: calm) { act = .none; actTime = 0; from = nil; extraHop = nil }
        }

        // 2. Springs on a fixed 1/120 s sub-step, whatever the frame rate.
        let h = 1.0 / 120
        leftover += dt
        while leftover >= h {
            leftover -= h
            squashSpring.step(to: 1, h)
            leanSpring.step(to: min(max(-vel.x / 160, -0.5), 0.5), h)
            lag.step(to: min(max(-vel.x / 90, -0.6), 0.6), h)
            let want = attention ?? glance
            gaze.0.step(to: want.x, h); gaze.1.step(to: want.y, h)
        }

        // 3. The idle: breath, blink, glances, walk. It never stops; acts are added on top.
        let ms = actTime * 1000
        let carried = act == .arrive || act == .dance      // acts that carry the whole body turn the amble down
        let idle = carried ? 0.0 : 1.0
        let speed = (vel.x * vel.x + vel.y * vel.y).squareRoot()
        let moving = smooth(2, 14, speed) * idle

        nextGlance -= dt
        if nextGlance <= 0 {
            nextGlance = rng.range(0.9, 3.2)
            glance = rng.unit() < 0.4 ? .zero : SIMD2(rng.range(-0.8, 0.8), rng.range(-0.45, 0.5))
        }
        nextBlink -= dt
        if nextBlink <= 0 { blink = 0; nextBlink = rng.unit() < 0.2 ? 0.25 : rng.range(3, 6) }   // 1 in 5 doubles
        var lid = 0.0
        if blink >= 0 { blink += dt / 0.11; lid = blink >= 1 ? 0 : sin(blink * .pi); if blink >= 1 { blink = -1 } }

        breathing = (breathing + dt * 2.1).truncatingRemainder(dividingBy: 2 * .pi)   // about 3 s a breath
        var sq = 1 + sin(breathing) * 0.014
        gait = (gait + dt * 1.7 * (moving > 0.01 ? 1 : 0)).truncatingRemainder(dividingBy: 1)
        let cyc = gait * 2 * .pi
        let hop = abs(sin(cyc)) * moving * (calm ? 0.5 : 1)

        var p = Pose()
        p.offset.y = hop * 7
        sq += (hop - 0.35 * moving) * 0.11
        if lastHop > 0.25, hop < 0.12, moving > 0.5 { squashSpring.v -= 0.9 }   // landing thud on each step
        lastHop = hop
        pace = calm ? 1 : lerp(1, 0.35 + 1.02 * abs(sin(cyc)), moving)        // mean of |sin| is 2/pi
        p.rotation = sin(cyc) * 0.075 * moving
        p.lean = leanSpring.x * (calm ? 0.5 : 1)
        p.arms = sin(time * 1.6) * 0.08 + lag.x * 0.35
        p.look = SIMD2(gaze.0.x, gaze.1.x)
        p.lids = SIMD2(repeating: lid)
        let still = p, stillSq = sq

        // 4. The act, layered on top.
        switch act {
        case .none: break
        case .arrive:
            sq *= ArrivalDirector.squash(ms, calm: calm)
            p.offset.y += 30 * ArrivalDirector.height(ms) * (calm ? 0 : 1)
            p.alpha = ArrivalDirector.presence(ms, calm: calm)
            p.arms += track(ms, [Key(0, 0), Key(220, -0.4, .outQuad), Key(350, 0.9, .outBack(1.4)), Key(980, -0.2), Key(1400, 0)])
            p.joy = track(ms, [Key(1200, 0), Key(1320, 1, .outQuad), Key(1700, 0)])
        case .dance:
            let b = actTime / Self.beat * .pi                                   // half a turn per beat
            let w = smooth(0, 0.1, actTime) * (1 - smooth(5.6 * Self.beat, 6 * Self.beat, actTime))
            let first = actTime < Self.beat ? sin(.pi * actTime / Self.beat) : 0   // a hop on beat 1 answers the tap at once
            p.offset.y += (13 * abs(sin(b)) + 10 * first) * w
            p.rotation += 0.10 * sin(b / 2) * w
            p.arms = lerp(p.arms, 0.6 + 0.3 * sin(b * 2), w)
            p.joy = 0.75 * w; p.mouth = (0.55 + 0.25 * sin(b * 2)) * w
            sq *= 1 + 0.07 * sin(b * 2) * w
        case .giggle:
            let t = actTime, bounce = abs(sin(t * .pi * 7)), fade = exp(-t / 0.42) * min(1, t / 0.05)
            sq *= 1 + 0.085 * (bounce - 0.4) * fade
            p.offset.y += 4.5 * bounce * fade
            p.mouth += 0.16 * bounce * fade; p.joy = max(p.joy, fade)
        case .wave:
            let w = smooth(0, 0.2, actTime) * (1 - smooth(1.3, 1.6, actTime))
            p.arms = lerp(p.arms, 1.15 + 0.38 * sin(actTime * 2 * .pi * 2.6), w)
        }
        if let t = extraHop {                                                  // a tap on a dancing critter: one more hop
            let k = min(1, t / 0.42), up = 4 * k * (1 - k)
            p.offset.y += 13 * up; p.joy = max(p.joy, up)
            extraHop = t + dt < 0.42 ? t + dt : nil
        }

        // 5. Calm: the face, the light and a hint of the arms tell the story; nothing travels.
        if calm {
            p.offset = still.offset; p.rotation = still.rotation
            sq = stillSq + (sq - stillSq) * (act == .arrive ? 1 : 0.15)
            p.arms = lerp(still.arms, p.arms, 0.3)
        }

        // 6. Clamp every output in one place.
        sq = min(max(sq + (squashSpring.x - 1), 0.72), 1.32)
        p.rotation = min(max(p.rotation, -0.6), 0.6)
        p.offset = SIMD2(min(max(p.offset.x, -12), 12), min(max(p.offset.y, -16), 36))
        p.lids = SIMD2(min(max(p.lids.x, 0), 1), min(max(p.lids.y, 0), 1))
        p.look = SIMD2(min(max(p.look.x, -1), 1), min(max(p.look.y, -1), 1))
        p.mouth = min(max(p.mouth, 0), 1); p.joy = min(max(p.joy, 0), 1); p.alpha = min(max(p.alpha, 0), 1)
        p.squash = SIMD2(1 / sq.squareRoot(), sq)

        // 7. Take over from the pose an interrupted act left behind: no field ever jumps.
        if let from {
            let k = smooth(0, 0.18, actTime)
            if k < 1 { p.takeOver(from: from, k) } else { self.from = nil }
        }
        last = p
        return p
    }
}

/// Where the pose goes. The engine's node conforms (SpriteKit, a Godot bridge, a test recorder).
public protocol PoseNode: AnyObject {
    func apply(_ pose: Pose, at position: SIMD2<Double>)
}

/// Scene-side state of one critter. Everything that wants it to move expresses a wish or an input;
/// only `show` writes the node.
public final class Critter {
    public enum Wish: Equatable { case dance, wave, arrive(at: SIMD2<Double>) }

    public let node: PoseNode
    public var anim: CritterAnimator
    public private(set) var position: SIMD2<Double>
    public var velocity = SIMD2<Double>(0, 0)
    /// What the child asked for while it could not answer yet.
    public private(set) var wishes: [Wish] = []
    public private(set) var arrival: (ms: Double, from: SIMD2<Double>, to: SIMD2<Double>, cues: CueTrack)?

    public init(node: PoseNode, seed: UInt64, at p: SIMD2<Double>) {
        self.node = node; anim = CritterAnimator(seed: seed); position = p
    }

    /// Free once the child has seen the landing; define this by what must be seen, not by "nothing running".
    public var isFree: Bool { arrival.map { $0.ms >= 1100 } ?? true }

    /// Queue, never drop. Repeats of an idle wish are capped; wishes that change state are always kept.
    public func ask(_ w: Wish) {
        guard isFree else {
            if w == .dance, wishes.filter({ $0 == .dance }).count >= 3 { return }
            wishes.append(w); return
        }
        grant(w)
    }

    private func grant(_ w: Wish) {
        switch w {
        case .dance: anim.play(.dance)
        case .wave: anim.play(.wave)
        case .arrive(let to):
            let cues = anim.calm ? ArrivalDirector.calmCues : ArrivalDirector.cues
            arrival = (0, position, to, CueTrack(cues))
            anim.play(.arrive)
        }
    }

    /// One frame, in a fixed order: event state and cues, one wish, then the funnel.
    public func step(_ dt: Double, sink: CueSink) {
        if var a = arrival {
            a.ms += dt * 1000
            for c in a.cues.due(a.ms) {
                if let s = c.sound { sink.play(s) }
                if let h = c.haptic { sink.haptic(h) }
            }
            let k = ArrivalDirector.travel(a.ms, calm: anim.calm)
            position = a.from + (a.to - a.from) * k
            let total = anim.calm ? ArrivalDirector.calmTotal : ArrivalDirector.total
            arrival = a.ms >= total ? nil : a
        }
        if isFree, !wishes.isEmpty { grant(wishes.removeFirst()) }
        show(dt)
    }

    /// The single funnel: compute the pose, apply it once. Nothing else writes the node.
    private func show(_ dt: Double) {
        let v = arrival == nil ? velocity : .zero
        let pose = anim.update(dt: dt, velocity: v)
        node.apply(pose, at: position)
    }
}
