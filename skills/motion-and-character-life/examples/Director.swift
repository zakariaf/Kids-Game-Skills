// Director.swift: two neutral directors.
// Every choreography is a pure function of time in milliseconds. The scene advances `ms`; tests and strips
// sample it. Nothing here blocks touch: any director can be dropped or restarted at any moment.
// `calm: true` gives the Reduce Motion version. A critter's own pose belongs to its animator (Animator.swift);
// a director gives the animator inputs, it never writes the pose.
//
// The numbers are illustrative. Tune your own from strips and pin them once judged.

import Foundation

/// A critter is called to a new spot on the stage: it crouches, leaps on an arc, lands with weight, settles,
/// and the stage light lifts for it. Beat table (write yours in the design doc):
///
/// | ms        | Beat         | Motion                                  | Sound, haptic        |
/// |-----------|--------------|-----------------------------------------|----------------------|
/// | 0-220     | Anticipation | squash to 0.86 (outQuad)                | crouch               |
/// | 220-350   | Take-off     | stretch to 1.18 (outQuad)               | leap, tick 0.3 @350  |
/// | 350-900   | Flight       | parabolic hop, travel on smooth         |                      |
/// | 900-980   | Landing      | squash 0.84, then settle (0.36, 0.40)   | land, thud 0.5 @900  |
/// | 1300      | Pleased      | face only (animator act)                | giggle (caller picks)|
/// | 0-1800    | Light        | stage light up 0-500, down 1200-1800    |                      |
///
/// Calm (900 ms): the critter fades out and in at its new spot, the light breathes once, it smiles. Nothing travels.
public enum ArrivalDirector {
    public static let total = 1800.0
    public static let calmTotal = 900.0

    public static let cues = [
        TimedCue(0, SoundCue(.crouch)),
        TimedCue(350, SoundCue(.leap), .tick(0.3)),
        TimedCue(900, SoundCue(.land), .thud(0.5)),
        TimedCue(1300, SoundCue(.giggle, index: 0)),
    ]
    /// Follows the calm picture: no leap, no landing thud.
    public static let calmCues = [
        TimedCue(0, SoundCue(.shimmer)),
        TimedCue(450, SoundCue(.giggle, index: 0), .tick(0.2)),
    ]

    /// Height above the ground as a fraction of the hop height (the caller scales it, e.g. 30 % of body length).
    /// A parabola: gravity, not an ease.
    public static func height(_ ms: Double) -> Double {
        let k = min(max((ms - 350) / 550, 0), 1)
        return 4 * k * (1 - k)
    }

    /// 0 at the old spot, 1 at the new one. Starts a little before take-off so the body leans into it.
    public static func travel(_ ms: Double, calm: Bool = false) -> Double {
        calm ? (ms < calmTotal / 2 ? 0 : 1)     // calm: the spot changes while the critter is invisible (see `presence`)
             : track(ms, [Key(0, 0), Key(330, 0), Key(900, 1, .smooth)])
    }

    /// Height factor of the body (width follows as 1 / sqrt so the volume stays). The animator adds this to its idle.
    public static func squash(_ ms: Double, calm: Bool = false) -> Double {
        if calm { return track(ms, [Key(0, 1), Key(300, 0.98, .smooth), Key(700, 1, .smooth)]) }
        return track(ms, [Key(0, 1), Key(220, 0.86, .outQuad), Key(350, 1.18, .outQuad), Key(900, 1.0, .inOut),
                          Key(980, 0.84, .outQuad), Key(total, 1, .spring(response: 0.36, damping: 0.40))])
    }

    /// Calm only: how visible the critter is. It fades out at the old spot and in at the new one.
    /// Normal: always 1. The hand-over happens at 0, so two copies are never seen at once.
    public static func presence(_ ms: Double, calm: Bool = false) -> Double {
        calm ? track(ms, [Key(0, 1), Key(calmTotal / 2, 0, .smooth), Key(calmTotal, 1, .smooth)]) : 1
    }

    /// Stage light lift, 0...1. A whole-screen track: kept under 6 % of its range per frame.
    public static func light(_ ms: Double, calm: Bool = false) -> Double {
        if calm { return track(ms, [Key(0, 0), Key(450, 1, .smooth), Key(calmTotal, 0, .smooth)]) }
        return track(ms, [Key(0, 0), Key(500, 1, .smooth), Key(1200, 1), Key(total, 0, .smooth)])
    }
}

/// What a pressed prop shows: squash and a wobble after release.
public struct PressPose: Equatable, Sendable {
    public var sx = 1.0, sy = 1.0, wobble = 0.0
    public init() {}
}

/// A prop the child presses (a drum, a button, a soft block). Shows the input-moment pattern:
/// the finger lands at 0; `away` is when it leaves (`.infinity` while it is still down).
public enum PressDirector {
    public static let cues = [TimedCue(0, SoundCue(.press), .thud(0.45))]
    /// Played by the scene at the moment the finger leaves; the hand sets that moment, not the clock.
    public static let release = TimedCue(0, SoundCue(.release), .tick(0.3))

    public static func pose(_ ms: Double, away: Double, calm: Bool = false) -> PressPose {
        var p = PressPose()
        if calm {
            p.sy = 1 - 0.03 * track(ms, [Key(0, 0), Key(120, 1, .smooth), Key(420, 0, .smooth)])
            p.sx = 2 - p.sy
            return p
        }
        // The press always finishes, however quickly the finger leaves;
        // the way back starts from wherever the prop is then.
        let back = max(away, 90)
        let down = track(min(ms, back), [Key(0, 0), Key(90, 1, .outQuad), Key(220, 0.86, .inOut)])
        let press = down * (1 - springFrom(ms, at: back, response: 0.40, damping: 0.36))
        p.sy = 1 - 0.15 * press
        p.sx = 1 + 0.095 * press
        p.wobble = 0.3 * springKick(ms - away, response: 0.62, damping: 0.13)
        return p
    }
}
