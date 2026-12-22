// MotionLintTests.swift: the motion lints as Swift Testing tests.
// One table of every track of every director, normal and calm, at every input moment a child can produce.
// Pure: no renderer, no simulator. Runs in milliseconds.

import Testing
@testable import CritterMotion   // the module holding Motion.swift, CueTrack.swift, Director.swift, Animator.swift

@Suite struct MotionLintTests {
    struct Track {
        var name: String, end: Double, from: Double, to: Double, limit: Double, f: (Double) -> Double
        /// `limit`: the largest part of its range the track may cross in one 60 fps frame.
        init(_ name: String, _ end: Double, _ from: Double, _ to: Double, limit: Double = 0.35, _ f: @escaping (Double) -> Double) {
            self.name = name; self.end = end; self.from = from; self.to = to; self.limit = limit; self.f = f
        }
    }
    /// Camera, light, fades: anything that changes the whole screen.
    static let slow = 0.06

    static var tracks: [Track] {
        var t: [Track] = []
        for calm in [false, true] {
            let c = calm ? " calm" : "", end = calm ? ArrivalDirector.calmTotal : ArrivalDirector.total
            t.append(Track("arrival squash\(c)", end, 1, 1) { ArrivalDirector.squash($0, calm: calm) })
            t.append(Track("arrival light\(c)", end, 0, 0, limit: slow) { ArrivalDirector.light($0, calm: calm) })
            t.append(Track("arrival presence\(c)", end, 1, 1, limit: slow) { ArrivalDirector.presence($0, calm: calm) })
            if !calm {
                t.append(Track("arrival travel", end, 0, 1) { ArrivalDirector.travel($0) })
                t.append(Track("arrival height", end, 0, 0, ArrivalDirector.height))
            }
            // Calm travel is a step on purpose: it happens while presence is 0 (see `calmHandOverIsInvisible`).
            for away in [20.0, 60, 150, 260, 6000] {                   // flick, tap, press, long press, hold
                t.append(Track("press sx \(away)\(c)", 20_000, 1, 1) { PressDirector.pose($0, away: away, calm: calm).sx })
                t.append(Track("press sy \(away)\(c)", 20_000, 1, 1) { PressDirector.pose($0, away: away, calm: calm).sy })
                if !calm { t.append(Track("press wobble \(away)", 20_000, 0, 0) { PressDirector.pose($0, away: away).wobble }) }
            }
        }
        return t
    }

    @Test func nothingJumps() {
        for t in Self.tracks {
            let v = (0...Int(t.end) + 100).map { t.f(Double($0)) }
            #expect(v.allSatisfy { $0.isFinite }, "\(t.name)")
            let range = v.max()! - v.min()!
            guard range > 0 else { continue }
            var worst = 0.0, at = 0
            for i in 0..<(v.count - 17) {
                let d = abs(t.f(Double(i) + 1000.0 / 60) - v[i])
                if d > worst { worst = d; at = i }
            }
            #expect(worst / range <= t.limit, "\(t.name) crosses \(worst / range) of its range in one frame at \(at) ms")
        }
    }

    @Test func everyTrackStartsAndEndsOnItsValue() {
        for t in Self.tracks {
            #expect(abs(t.f(0) - t.from) < 1e-9, "\(t.name) starts at \(t.f(0))")
            #expect(abs(t.f(t.end) - t.to) < 0.004, "\(t.name) ends at \(t.f(t.end))")
        }
    }

    @Test func cuesAreInOrderAndInsideTheirTimeline() {
        let lists: [(String, [TimedCue], Double)] = [
            ("arrival", ArrivalDirector.cues, ArrivalDirector.total),
            ("arrival calm", ArrivalDirector.calmCues, ArrivalDirector.calmTotal),
            ("press", PressDirector.cues, 1000),
        ]
        for (name, cues, end) in lists {
            #expect(cues.map(\.ms) == cues.map(\.ms).sorted(), "\(name) out of order")
            #expect(cues.allSatisfy { (0...end).contains($0.ms) }, "\(name) outside its timeline")
            for c in cues { if let s = c.sound { #expect((0...s.sound.takes).contains(s.index), "\(name)") } }
        }
        // Calm cues follow the calm picture: nothing lands, so there is no landing sound.
        #expect(!ArrivalDirector.calmCues.contains { $0.sound?.sound == .land })
    }

    @Test func worldAndBodyAgreeOnLengths() {
        for calm in [false, true] {
            let body = CritterAnimator.length(of: .arrive, calm: calm) * 1000
            #expect(abs(body - (calm ? ArrivalDirector.calmTotal : ArrivalDirector.total)) < 0.01)
        }
        #expect(abs(CritterAnimator.length(of: .dance) - 6 * 60.0 / 110) < 1e-9, "dance = six beats at the music's bpm")
    }

    /// Tuned and judged: these numbers are spec now. Change them only together with the design doc table.
    @Test func tunedNumbersArePinned() {
        let p = PressDirector.pose(90, away: .infinity)
        #expect(abs(p.sy - 0.85) < 1e-9 && abs(p.sx - 1.095) < 1e-9)
        #expect(PressDirector.pose(90, away: 260, calm: true).sy > 0.969)
        #expect(ArrivalDirector.cues.map(\.ms) == [0, 350, 900, 1300])
        #expect(abs(ArrivalDirector.squash(980) - 0.84) < 1e-9)
    }

    /// A 20 ms tap still gets the whole press.
    @Test func thePressAlwaysFinishes() {
        #expect(abs(PressDirector.pose(90, away: 20).sy - 0.85) < 1e-9)
    }

    @Test func calmHandOverIsInvisible() {
        let mid = ArrivalDirector.calmTotal / 2
        #expect(ArrivalDirector.presence(mid, calm: true) == 0)
        #expect(ArrivalDirector.travel(mid - 1, calm: true) == 0 && ArrivalDirector.travel(mid, calm: true) == 1)
    }

    /// Reduce Motion: the body stays where it is while the act plays.
    @Test func calmStaysPut() {
        var a = CritterAnimator(seed: 7); a.calm = true
        a.play(.arrive)
        var worst = 0.0
        for _ in 0..<60 {
            let p = a.update(dt: 1.0 / 60, velocity: .zero)
            worst = max(worst, abs(p.offset.x), abs(p.offset.y))
        }
        #expect(worst < 4, "calm arrival moved the body \(worst) units")
    }

    @Test func animatorSurvivesBadInput() {
        var a = CritterAnimator(seed: 1)
        a.play(.dance)
        for dt in [3.0, .nan, -1, .infinity, 1.0 / 60] {
            let p = a.update(dt: dt, velocity: SIMD2(1e9, .nan))
            #expect(p.offset.x.isFinite && p.offset.y.isFinite && p.rotation.isFinite)
            #expect((0.72...1.32).contains(p.squash.y) && abs(p.rotation) <= 0.6)
        }
    }

    /// An act cut short blends: no field moves more than a small step in the frame the new act starts.
    @Test func interruptingBlendsFromTheLastPose() {
        var a = CritterAnimator(seed: 3)
        a.play(.dance)
        var before = Pose()
        for _ in 0..<40 { before = a.update(dt: 1.0 / 60, velocity: .zero) }
        a.play(.wave)
        let after = a.update(dt: 1.0 / 60, velocity: .zero)
        #expect(abs(after.offset.y - before.offset.y) < 3 && abs(after.arms - before.arms) < 0.2)
    }

    @Test func springsAnswerAndSettle() {
        var s = LiveSpring(0); s.target = 1
        for _ in 0..<180 { s.step(1.0 / 60) }
        #expect(abs(s.value - 1) < 0.001)
        s.target = 5; s.step(3); #expect(s.value.isFinite)
        for e: Ease in [.linear, .hold, .inQuad, .outQuad, .inOut, .smooth, .outCubic, .inCubic, .outExpo, .outBack(1.7)] {
            #expect(abs(e(0, duration: 100)) < 1e-9 && abs(e(1, duration: 100) - 1) < 1e-9)
        }
    }

    @Test func aHitchFiresEveryCueOnceInOrder() {
        var track = CueTrack(ArrivalDirector.cues)
        #expect(track.due(10).map(\.ms) == [0])
        #expect(track.due(1000).map(\.ms) == [350, 900])     // a 990 ms hitch: both, in order
        #expect(track.due(1000).isEmpty)                      // never twice
        #expect(track.due(5000).map(\.ms) == [1300] && track.isFinished)
    }
}
