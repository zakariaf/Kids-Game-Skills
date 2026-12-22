// Session.swift - one run of the real game on the review tool's own clock.
//
// The scene is built as the app builds it, driven only through the public input API, and every outward
// effect (sound, voice, haptic, music bed, scene event) is recorded with the tool's time. Strips anchor on
// that log; films write it out as events.txt. Generalised from the worked example (Scribble Friends);
// the protocols below stand in for your game's own scene and effects sink.

import CoreGraphics
import Foundation
import SpriteKit

// MARK: what the tool needs from the game

/// Outward effects as data, through one sink (owned by game-engine-architecture).
enum Effect {
    case sound(String, gain: Double), voice(String), haptic(String), bed(String), event(String)
}

@MainActor protocol EffectSink: AnyObject { func play(_ effect: Effect) }

struct Insets { var top = 0.0, left = 0.0, bottom = 0.0, right = 0.0 }

/// Your scene type conforms (add the conformance in the tool if the methods already exist).
@MainActor protocol ReviewableScene: SKScene {
    var sink: EffectSink? { get set }
    /// Sum of on-screen quad areas over screen area (shaders-and-rendering).
    var overdraw: Double { get }
    /// Compile shaders and reserve buffers on a still first frame.
    func warmUp()
    func relayout(to size: CGSize, safe: Insets)
    func touchBegan(id: Int, at p: CGPoint, radius: CGFloat, time: Double)
    func touchMoved(id: Int, at p: CGPoint, time: Double)
    func touchEnded(id: Int, time: Double)
    /// Interactive things with a stable id and a frame: the VoiceOver surface doubles as the test locator.
    func accessibilityItems() -> [(id: String, frame: CGRect)]
}

// MARK: device sizes

/// A canonical device size. Take yours from the devices you support; these are the worked example's four sizes.
/// Points per cm = pixels per inch / scale / 2.54 (about 264 ppi tablet, 460 ppi phone here).
struct DeviceSize {
    var name: String, pixels: CGSize, scale: CGFloat, safe: Insets, pointsPerCm: Double

    static let all = [
        DeviceSize(name: "tablet_wide", pixels: CGSize(width: 2360, height: 1640), scale: 2, safe: Insets(top: 24, bottom: 20), pointsPerCm: 52),
        DeviceSize(name: "tablet_tall", pixels: CGSize(width: 1640, height: 2360), scale: 2, safe: Insets(top: 24, bottom: 20), pointsPerCm: 52),
        DeviceSize(name: "phone_tall", pixels: CGSize(width: 1206, height: 2622), scale: 3, safe: Insets(top: 62, bottom: 34), pointsPerCm: 60),
        DeviceSize(name: "phone_wide", pixels: CGSize(width: 2622, height: 1206), scale: 3, safe: Insets(left: 62, bottom: 20, right: 62), pointsPerCm: 60),
    ]
    var points: CGSize { CGSize(width: pixels.width / scale, height: pixels.height / scale) }
    var isTall: Bool { pixels.height > pixels.width }
    /// The same device turned round.
    var turned: DeviceSize { Self.all.first { $0.scale == scale && $0.isTall != isTall }! }
}

// MARK: the log

/// What the scene told the app, with the time on the tool's clock.
@MainActor final class EffectLog: EffectSink {
    var now = 0.0
    private(set) var lines: [(time: Double, text: String)] = []

    func play(_ e: Effect) {
        let text: String
        switch e {
        case let .sound(name, gain): text = "sound \(name) gain \(gain)"
        case let .voice(line): text = "voice \(line)"
        case let .haptic(kind): text = "haptic \(kind)"
        case let .bed(name): text = "bed \(name)"
        case let .event(name): text = "event \(name)"
        }
        lines.append((now, text))
    }

    /// When a line starting with `prefix` was first logged at or after `since`.
    func time(of prefix: String, since: Double) -> Double? { lines.first { $0.text.hasPrefix(prefix) && $0.time >= since }?.time }
}

// MARK: the session

@MainActor final class Session<Scene: ReviewableScene> {
    private(set) var size: DeviceSize, studio: Studio
    let scene: Scene, log = EffectLog()
    private(set) var now = 100.0
    private(set) var peakOverdraw = 0.0
    /// Called after every 1/60 s step; a film hangs on this.
    var onStep: (() -> Void)?
    /// Where fingers are, so a film can draw them.
    private(set) var fingers: [Int: CGPoint] = [:]

    var points: CGSize { size.points }

    /// `make` builds the scene exactly as the app does for this size: real art, real quality tier (one fixed tier
    /// for the tool, stated in reports), Reduce Motion on or off, a seeded starting state.
    init(_ size: DeviceSize, make: (DeviceSize) -> Scene) {
        self.size = size
        scene = make(size)
        studio = Studio(scene, pixels: size.pixels)
        scene.sink = log
        scene.warmUp()
        step()
    }

    /// The device turned: lay the scene out again and render at the other size.
    func turn(to other: DeviceSize) {
        scene.relayout(to: other.points, safe: other.safe)
        size = other
        studio = Studio(scene, pixels: other.pixels)
    }

    // MARK: time

    /// `pace`: real seconds given to background work per step, because decoding takes real time while this clock is made up.
    func step(pace: Double = 0.003) {
        now += 1 / 60.0
        log.now = now
        studio.update(now)
        peakOverdraw = max(peakOverdraw, scene.overdraw)
        pump(pace)
        onStep?()
    }
    func run(_ seconds: Double, pace: Double = 0.003) { run(until: now + seconds, pace: pace) }
    func run(until t: Double, pace: Double = 0.003) { while now < t - 0.004 { step(pace: pace) } }

    /// Steps until `time` returns the event's time; nil, and a printed line, if it never comes. Never a hang.
    func wait(_ what: String, _ seconds: Double = 5, pace: Double = 0.016, for time: () -> Double?) -> Double? {
        let end = now + seconds
        while now < end {
            if let t = time() { return t }
            step(pace: pace)
        }
        print("  \(size.name): waited \(seconds) s for \(what), it did not come")
        return nil
    }

    // MARK: fingers, through the public input API only

    func down(_ id: Int, _ p: CGPoint, radius: CGFloat = 12) { fingers[id] = p; scene.touchBegan(id: id, at: p, radius: radius, time: now) }
    func move(_ id: Int, _ p: CGPoint) { fingers[id] = p; scene.touchMoved(id: id, at: p, time: now) }
    func up(_ id: Int) { fingers[id] = nil; scene.touchEnded(id: id, time: now) }

    func tap(_ p: CGPoint) { down(0, p); step(); step(); step(); up(0); step() }

    /// Several fingers at once, one point each per step (`every` skips samples); `lift: false` leaves them down.
    func draw(_ ways: [[CGPoint]], every n: Int = 1, lift: Bool = true) {
        let ways = ways.map { w in w.enumerated().filter { $0.offset % n == 0 || $0.offset == w.count - 1 }.map(\.element) }
        for (i, w) in ways.enumerated() { down(i, w[0]) }
        for k in 1..<(ways.map(\.count).max() ?? 1) {
            step()
            for (i, w) in ways.enumerated() where k < w.count { move(i, w[k]) }
        }
        step()
        if lift { for i in ways.indices { up(i) } }
    }

    /// Find a target by its accessibility id, so scripts work at every size.
    func frame(_ id: String) -> CGRect? { scene.accessibilityItems().first { $0.id == id }?.frame }
    func frames(prefix: String) -> [CGRect] { scene.accessibilityItems().filter { $0.id.hasPrefix(prefix) }.map(\.frame) }
}

extension CGRect { var center: CGPoint { CGPoint(x: midX, y: midY) } }

// MARK: a strip anchored on an event

extension Session {
    /// Do `input`, find t0 from the logged cue, shoot at each beat time after it.
    /// Returns labelled frames for `Pictures.strip`. Beat times come from the design doc's beat table.
    func strip(after cue: String, beats: [(ms: Double, label: String)], input: () -> Void) -> [(CGImage, String)] {
        let start = now
        input()
        let t0 = wait(cue, 3) { log.time(of: cue, since: start) } ?? now
        return beats.map { b in
            run(until: t0 + b.ms / 1000, pace: 0.016)
            return (studio.shoot().image, "\(Int(b.ms)) ms  \(b.label)")
        }
    }
}
