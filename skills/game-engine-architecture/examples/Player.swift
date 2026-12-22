// The simulated-time play harness: drives the real scene through its PUBLIC input API on a made-up clock
// and records everything the scene sends out. Lives in the world module's test target.
//
// Uses `WorldDelegate`, `RecordingSink`, `Sound` from templates/WorldDelegate.swift and `Sample`,
// `SeededRandom`, `TouchSample`, `Box` from Samples.swift / Layout.swift.
//
// `PlayableScene` is the surface the harness needs. Your real scene (an SKScene subclass, a Godot node
// behind a bridge, a web canvas controller) conforms to it; nothing here is engine specific.

import CoreGraphics
import Foundation
import Testing

@MainActor public protocol PlayableScene: AnyObject {
    var worldDelegate: WorldDelegate? { get set }
    var size: CGSize { get }
    /// The caller passes the time. Inside, dt = min(gap, 1/15): a hitch slows the world, it never jumps.
    func update(_ currentTime: TimeInterval)
    func touchBegan(id: Int, at p: CGPoint, radius: CGFloat, time: TimeInterval)
    func touchMoved(id: Int, to p: CGPoint, time: TimeInterval)
    func touchEnded(id: Int)
    func touchCancelled(id: Int)
    /// Rotation, split view, window resize: one path. Lifts every finger first.
    func resize(to size: CGSize, safe: Insets)
    /// Anything still being made, moving to a seat, or loading.
    var isBusy: Bool { get }
    /// Counts the soak loop watches: they must stay flat.
    var liveCounts: [String: Int] { get }
}

@MainActor final class Player {
    let scene: PlayableScene
    let sink: RecordingSink
    /// Simulated seconds. Starts above zero so "time since launch" maths never sees 0.
    private(set) var t = 100.0
    private var ids = 0

    init(_ scene: PlayableScene) {
        self.scene = scene
        sink = RecordingSink { 0 }
        scene.worldDelegate = sink
        // Every recorded call carries the harness's simulated time.
        sink.now = { [unowned self] in self.t }
    }

    // MARK: time

    /// Simulated seconds at 60 fps. Gives a millisecond of real time away every 6 frames so background work
    /// (decoding art, growing bodies off the main thread) can land while the simulated clock races ahead.
    func run(_ seconds: Double, yields: Bool = true) async {
        for i in 0..<Int((seconds * 60).rounded()) {
            t += 1.0 / 60
            scene.update(t)
            if yields, i % 6 == 0 { try? await Task.sleep(for: .milliseconds(1)) }
        }
    }

    /// Runs in 0.1 s steps of SIMULATED time until `done` or `limit`. Use for things the game decides.
    @discardableResult func until(_ limit: Double = 20, _ done: () -> Bool) async -> Bool {
        var left = limit
        while !done(), left > 0 { await run(0.1); left -= 0.1 }
        return done()
    }

    /// Runs until `done` with a REAL-time ceiling. Use where loading is involved: loading takes real time,
    /// which the simulated clock runs far ahead of on a busy machine. Returns false instead of hanging.
    @discardableResult func wait(realSeconds: Int = 90, _ what: String, _ done: () -> Bool) async -> Bool {
        let end = ContinuousClock.now + .seconds(realSeconds)
        while !done(), ContinuousClock.now < end { await run(0.1) }
        if !done() { print("waited \(realSeconds) s for \(what), it did not come") }
        return done()
    }

    /// Everything has come alive and calmed down.
    func settle() async { await run(0.2); await until(40) { !scene.isBusy } }

    // MARK: input, only through the public API

    func down(_ p: CGPoint, radius: CGFloat = 12) -> Int {
        ids += 1
        scene.touchBegan(id: ids, at: p, radius: radius, time: t)
        return ids
    }
    func tap(_ p: CGPoint, for seconds: Double = 0.06) async { let id = down(p); await run(seconds); scene.touchEnded(id: id) }
    func stroke(_ points: [CGPoint], over seconds: Double = 0.5) async {
        let id = down(points[0]), n = max(1, Int(seconds * 60))
        for i in 1...n {
            let p = points[min(points.count - 1, i * (points.count - 1) / n)]
            scene.touchMoved(id: id, to: p, time: t)
            await run(1.0 / 60, yields: i % 6 == 0)
        }
        scene.touchEnded(id: id)
    }

    /// Plays one imitated-input sample: all its fingers interleaved, at the times the sample says.
    func play(_ sample: Sample, seed: UInt64) async {
        var rng = SeededRandom(seed)
        let s = scene.size, tracks = sample.tracks(&rng, screen: Box(min: .zero, max: Vec2(Float(s.width), Float(s.height))))
        func point(_ x: TouchSample) -> CGPoint { CGPoint(x: CGFloat(x.position.x), y: CGFloat(x.position.y)) }
        var live: [Int: Int] = [:]   // track index -> touch id
        let start = t, end = tracks.map { $0.last?.time ?? 0 }.max() ?? 0
        var next = Array(repeating: 0, count: tracks.count)
        while t - start <= end + 1.0 / 60 {
            for (k, track) in tracks.enumerated() {
                while next[k] < track.count, track[next[k]].time <= t - start {
                    let x = track[next[k]]
                    if let id = live[k] { scene.touchMoved(id: id, to: point(x), time: t) } else { live[k] = down(point(x), radius: CGFloat(x.radius)) }
                    next[k] += 1
                }
                if next[k] == track.count, let id = live[k] {
                    sample.endsCancelled ? scene.touchCancelled(id: id) : scene.touchEnded(id: id)
                    live[k] = nil; next[k] += 1
                }
            }
            await run(1.0 / 60, yields: false)
        }
    }
}

// MARK: example tests (names read as sentences; each comment carries its design-doc check number)

@MainActor @Suite(.serialized) struct PlayExamples {
    /// Your factory: the real scene at a given size, with blank or tiny generated art.
    static func scene(size: CGSize = CGSize(width: 1180, height: 820)) -> PlayableScene { fatalError("return your scene here") }

    /// C-12. Forty taps in ten seconds on empty space: at most two things are being made at once, and the
    /// "busy" sound plays only when busyness rises from zero.
    @Test(.disabled("sketch: wire `scene(size:)` first")) func fortyTapsStayCalm() async {
        let p = Player(Self.scene())
        for i in 0..<40 { await p.tap(CGPoint(x: CGFloat(300 + (i % 8) * 80), y: 400)); await p.run(0.19) }
        await p.settle()
        #expect(p.sink.sounds.filter { $0 == .whoosh }.count <= 2)
    }

    /// C-13. Every sample in the corpus, three seeds each, at two sizes: nothing crashes, everything settles,
    /// and no sound is emitted that the bake did not make.
    @Test(.disabled("sketch"), arguments: Sample.allCases) func everySampleSettles(_ sample: Sample) async {
        for size in [CGSize(width: 1180, height: 820), CGSize(width: 402, height: 874)] {
            for seed: UInt64 in [1, 2, 3] {
                let p = Player(Self.scene(size: size))
                await p.play(sample, seed: seed)
                #expect(await p.wait("\(sample) \(seed) to settle") { !p.scene.isBusy })
                #expect(p.sink.sounds.allSatisfy { Sound.allFiles.contains($0.file(0)) })
            }
        }
    }
}
