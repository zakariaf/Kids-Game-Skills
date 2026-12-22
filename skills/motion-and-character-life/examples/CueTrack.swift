// CueTrack.swift: cues as data, emitted once as time passes.
// The game core never touches an audio or haptics API; it hands value types to one sink.
// The app's sink plays them; tests and the review tool record them with a timestamp.

import Foundation

/// One case per sound effect. The raw value is the file name; effects with several takes add _1, _2, ...
/// (Neutral names for this example. Your sound palette and files come from the sound skill.)
public enum Sound: String, CaseIterable, Sendable {
    case crouch, leap, land, giggle, shimmer, press, release
    public var takes: Int { self == .giggle ? 4 : 1 }
}

public struct SoundCue: Equatable, Sendable {
    public var sound: Sound
    /// Counts from 1. In a director's list, 0 means "the caller picks" (each critter's own giggle).
    public var index: Int
    public var gain: Double
    public init(_ sound: Sound, index: Int = 1, gain: Double = 1) { self.sound = sound; self.index = index; self.gain = gain }
}

/// A small haptic vocabulary: strength 0...1.
public enum Haptic: Equatable, Sendable { case tick(Double), thud(Double), swell(from: Double, to: Double, ms: Double) }

public enum VoiceLine: Hashable, Sendable { case name(String) }

/// What the ear and hand get at `ms` into a timeline.
public struct TimedCue: Equatable, Sendable {
    public var ms: Double
    public var sound: SoundCue?
    public var haptic: Haptic?
    public var voice: VoiceLine?
    public init(_ ms: Double, _ sound: SoundCue? = nil, _ haptic: Haptic? = nil, voice: VoiceLine? = nil) {
        self.ms = ms; self.sound = sound; self.haptic = haptic; self.voice = voice
    }
}

/// Hands out each cue exactly once, in order, as the timeline's clock passes it.
/// A 100 ms hitch fires every cue in between, in order. Never test `ms == cue.ms`.
public struct CueTrack: Sendable {
    private let cues: [TimedCue]
    private var next = 0
    public init(_ cues: [TimedCue]) { self.cues = cues.sorted { $0.ms < $1.ms } }
    public mutating func due(_ ms: Double) -> ArraySlice<TimedCue> {
        let from = next
        while next < cues.count, cues[next].ms <= ms { next += 1 }
        return cues[from..<next]
    }
    public var isFinished: Bool { next == cues.count }
}

/// The one door from the core to the outside world (owned by the engine architecture).
public protocol CueSink: AnyObject {
    func play(_ cue: SoundCue)
    func haptic(_ h: Haptic)
    func speak(_ line: VoiceLine)
}

/// Test and review-tool sink: records what would be heard, with the time. This log is the test oracle
/// and the film's events file.
public final class RecordingSink: CueSink {
    public private(set) var log: [(ms: Double, what: String)] = []
    public var now = 0.0
    public init() {}
    public func play(_ cue: SoundCue) { log.append((now, "sound \(cue.sound.rawValue) #\(cue.index)")) }
    public func haptic(_ h: Haptic) { log.append((now, "haptic \(h)")) }
    public func speak(_ line: VoiceLine) { log.append((now, "voice \(line)")) }
}

/// One running event: its own clock and its own cue track. The scene steps it each frame.
public struct RunningEvent: Sendable {
    public private(set) var ms = 0.0
    private var cues: CueTrack
    public init(cues: [TimedCue]) { self.cues = CueTrack(cues) }

    /// Advance by `dt` seconds and send what became due. `pick` resolves index 0 ("the caller picks").
    public mutating func step(_ dt: Double, to sink: CueSink, pick: (Sound) -> Int = { _ in 1 }) {
        let dt = dt.isFinite ? min(max(dt, 0), 0.1) : 0
        ms += dt * 1000
        for c in cues.due(ms) {
            if var s = c.sound { if s.index == 0 { s.index = pick(s.sound) }; sink.play(s) }
            if let h = c.haptic { sink.haptic(h) }
            if let v = c.voice { sink.speak(v) }
        }
    }
}
