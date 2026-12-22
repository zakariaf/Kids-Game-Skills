// The one way out of the game world: every outward effect is a value sent through this protocol.
//
// Put this file in the world module (the one that owns the scene). The world module imports no audio,
// haptics or UI framework; the app implements this protocol with real sound, haptics and voice; tests and the
// review tool implement it by RECORDING each call with its simulated time. The recording is the test oracle
// and the review film's event log.
//
// Keep the `Sound` and `Bed` enums in GameMotion (a pure module), so the SoundBake tool can name every file
// without importing the scene; the protocol itself stays in the world module.
//
// Rename the cases to your game. Keep every type here a plain value (enum or struct, Equatable, Sendable).

import Foundation

// MARK: shared vocabulary (defined once, used by every stream)

/// A sound file the game may play. The file name derives from the case, so a test can assert every file exists
/// and a bake tool can generate them from the same list.
public enum Sound: String, CaseIterable, Sendable {
    case pop, boing, splash, chime, whoosh
    /// How many takes exist (`pop_1` ... `pop_n`); variation without a random file name.
    public var takes: Int { self == .pop ? 4 : 1 }
    public func file(_ take: Int) -> String { takes == 1 ? rawValue : "\(rawValue)_\(take % takes + 1)" }
    public static var allFiles: [String] { allCases.flatMap { s in (0..<s.takes).map(s.file) } }
}

public struct SoundCue: Equatable, Sendable {
    public var sound: Sound, take: Int, gain: Double, pan: Double
    public init(_ sound: Sound, take: Int = 0, gain: Double = 1, pan: Double = 0) { self.sound = sound; self.take = take; self.gain = gain; self.pan = pan }
}

/// A looping background bed. Which loop plays is the world's decision; how it fades is the app's.
public enum Bed: String, CaseIterable, Sendable { case day, evening, sleep }

/// A spoken line. The world decides when; a pure gate decides whether (not too often, never nagging).
public enum VoiceLine: String, CaseIterable, Sendable { case hello, wellDone, goodnight }

/// Keep the haptic vocabulary tiny and named by meaning, not by engine API.
public enum Haptic: Sendable { case light, soft, success }

/// Things that happened, for the app (and for tests to assert on). Not analytics: if your game sends
/// analytics, that is another implementation of this sink, and that layer is out of scope here.
public enum WorldEvent: Equatable, Sendable {
    case made(id: UInt32)
    case changed(id: UInt32)
    case arrived(scene: String)
    case sessionEnded
}

// MARK: the sink

@MainActor public protocol WorldDelegate: AnyObject {
    func play(_ cue: SoundCue)
    /// `fade` in seconds.
    func setBed(_ bed: Bed, fade: Double)
    func speak(_ line: VoiceLine)
    func haptic(_ h: Haptic)
    func announce(_ event: WorldEvent)
    /// The world's persistent state changed. The pure core hands over a value it can encode; where the
    /// bytes go (a file, a database, a sync service) is the app's choice. Saving and syncing are out of
    /// scope here; use your own skill for that layer.
    func stateChanged(_ snapshot: [UInt8])
}

// MARK: a recording sink for tests and review tools

@MainActor public final class RecordingSink: WorldDelegate {
    public enum Call: Equatable, Sendable {
        case sound(SoundCue), bed(Bed, Double), voice(VoiceLine), haptic(Haptic), event(WorldEvent), saved(Int)
    }
    /// The simulated clock of whoever drives the scene; set by the harness each frame.
    public var now: () -> Double
    public private(set) var log: [(time: Double, call: Call)] = []
    public init(now: @escaping () -> Double) { self.now = now }

    public func play(_ cue: SoundCue) { log.append((now(), .sound(cue))) }
    public func setBed(_ bed: Bed, fade: Double) { log.append((now(), .bed(bed, fade))) }
    public func speak(_ line: VoiceLine) { log.append((now(), .voice(line))) }
    public func haptic(_ h: Haptic) { log.append((now(), .haptic(h))) }
    public func announce(_ event: WorldEvent) { log.append((now(), .event(event))) }
    public func stateChanged(_ snapshot: [UInt8]) { log.append((now(), .saved(snapshot.count))) }

    /// Convenience views for assertions.
    public var sounds: [Sound] { log.compactMap { if case .sound(let c) = $0.call { c.sound } else { nil } } }
    public var events: [WorldEvent] { log.compactMap { if case .event(let e) = $0.call { e } else { nil } } }
    public func time(of sound: Sound, since t0: Double = 0) -> Double? {
        log.first { if case .sound(let c) = $0.call { c.sound == sound && $0.time >= t0 } else { false } }?.time
    }

    /// The review film's `events.txt`: what should be heard and felt, with its time.
    public var eventsText: String {
        log.map { e in
            let t = e.time.formatted(.number.precision(.fractionLength(2)))
            return switch e.call {
            case .sound(let c): "\(t)  sound \(c.sound.file(c.take)) gain \(c.gain)"
            case .bed(let b, let f): "\(t)  bed \(b.rawValue) fade \(f)"
            case .voice(let v): "\(t)  voice \(v.rawValue)"
            case .haptic(let h): "\(t)  haptic \(h)"
            case .event(let w): "\(t)  event \(w)"
            case .saved(let n): "\(t)  state \(n) bytes"
            }
        }.joined(separator: "\n")
    }
}
