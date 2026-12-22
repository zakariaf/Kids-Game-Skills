// Ring.swift: a stereo ring buffer for seamless music loops. Needs Synth.swift and Recipes.swift (for `palette`).
//
// Every note is written modulo the loop length, so a note near the end rings on into the start.
// Every filter and reverb is run twice round the ring and only the second pass is kept, so their
// state at the end equals their state at the start. The loop closes by itself: no cross-fade, no seam.

import Foundation

final class Ring {
    let seconds: Double, n: Int
    var l: [Double], r: [Double]

    init(_ seconds: Double) {
        self.seconds = seconds
        n = Int((seconds * sampleRate).rounded())
        l = [Double](repeating: 0, count: n); r = l
    }

    /// Mixes a voice in at `at` seconds for `length` seconds. `pan` -1...1, constant power.
    /// `voice` gets the time since its own start. Notes past the end wrap to the start.
    func add(_ at: Double, _ length: Double, pan: Double, gain: Double, _ voice: (Double) -> Double) {
        let a = (pan + 1) * .pi / 4, gl = cos(a) * gain, gr = sin(a) * gain
        let from = Int((at * sampleRate).rounded()) + n          // + n: a start a little before 0 also wraps
        for i in 0..<Int(length * sampleRate) {
            let x = voice(Double(i) / sampleRate), k = (from + i) % n
            l[k] += x * gl; r[k] += x * gr
        }
    }

    /// Runs a stateful process twice round; the first pass only warms its state up.
    func run(_ f: (Double, Double, Double) -> (Double, Double)) {
        for i in 0..<n { _ = f(l[i], r[i], Double(i) / sampleRate) }
        for i in 0..<n { (l[i], r[i]) = f(l[i], r[i], Double(i) / sampleRate) }
    }

    /// The same sound in a hall whose slow drift has the loop length as its period.
    /// One hall per side, each heard mostly on its own side, keeps the place of every note.
    func hall(seconds s: Double, size: Double, tone: Double) -> Ring {
        let out = Ring(seconds)
        out.l = l; out.r = r
        var a = Reverb(seconds: s, size: size, tone: tone, period: seconds)
        var b = Reverb(seconds: s, size: size * 1.06, tone: tone, period: seconds)
        out.run { x, y, _ in
            let p = a(x), q = b(y)
            return (p.left + 0.6 * q.left, q.right + 0.6 * p.right)
        }
        return out
    }

    func add(_ other: Ring, _ gain: Double) {
        for i in 0..<n { l[i] += other.l[i] * gain; r[i] += other.r[i] * gain }
    }

    func roll(low cutoff: Double) {
        var a = Filter(cutoff), b = Filter(cutoff)
        run { x, y, _ in (a(x).low, b(y).low) }
    }

    /// Interleaved stereo, with a 38 Hz high-pass and a 7 kHz low-pass, levelled to the palette's loop
    /// loudness twice through a soft knee (the second pass after the crests are rounded).
    func finished() -> [Float] {
        var low = (Filter(38), Filter(38)), high = (Filter(7000), Filter(7000))
        run { x, y, _ in (high.0(low.0(x).high).low, high.1(low.1(y).high).low) }
        var out = [Float](repeating: 0, count: n * 2)
        for i in 0..<n { out[2 * i] = Float(l[i]); out[2 * i + 1] = Float(r[i]) }
        for _ in 0..<2 {
            let up = Float(gain(palette.loopLoudness - loudness(out, channels: 2).whole))
            for i in out.indices { out[i] = Ring.knee(out[i] * up) }
        }
        return out
    }

    /// Straight up to -9.5 dBFS, then bends gently (tanh) and never reaches -6.5.
    static func knee(_ x: Float) -> Float {
        let knee: Float = 0.335, top: Float = 0.473, a = abs(x)
        return a <= knee ? x : (x < 0 ? -1 : 1) * (knee + (top - knee) * tanh((a - knee) / (top - knee)))
    }
}

// MARK: a small example loop

/// 16 s, 60 bpm: a music-box arpeggio over a breathing pad, every note from the palette, a few
/// humanised start times, a hall whose drift fits the loop. A real loop is longer (48-72 s for one that
/// plays under everything) and has a melody with phrases; this only shows the mechanics.
func exampleLoop() -> [Float] {
    let seconds = 16.0, beat = 1.0
    let chords = [["C3", "G3", "E4"], ["A2", "E3", "C4"], ["F2", "C4", "A4"], ["G2", "D4", "G4"]]
    var dice = Dice(100)
    let notes = Ring(seconds), pad = Ring(seconds)
    for (bar, chord) in chords.enumerated() {
        let at = Double(bar) * 4 * beat
        for (k, name) in (chord + chord.reversed().dropFirst()).enumerated() {
            let f = palette.pitch(name), start = at + Double(k) * 0.66 + dice.between(-0.008, 0.014)
            var tooth = Mode(f, 0.8, decay: 1.4), twin = Mode(f * 1.0008, 0.3, decay: 1.7)
            notes.add(start, 2.4, pan: max(-0.6, min(0.6, log2(f / 330) * 0.4)), gain: 0.2) { t in
                (tooth.next() + twin.next()) * rise(t, 0.007) * (1 - rise(t - 1.5, 0.9))
            }
        }
        for name in chord {
            let f = palette.pitch(name)
            for side in [-0.75, 0.75] {
                // Three voices a few cents apart: the chord breathes by itself.
                var voices = [-5.0, 0.6, 5.5].map { Mode(f * pow(2, ($0 + dice.between(-1.2, 1.2)) / 1200), 0.3, decay: 1e6, phase: dice.between(0, 6.28)) }
                pad.add(at - 0.7, 4 + 1.9, pan: side, gain: 0.05) { t in
                    var x = 0.0
                    for i in voices.indices { x += voices[i].next() }
                    return x * sin(0.5 * .pi * min(1, t / 1.5)) * (t > 4 ? cos(0.5 * .pi * min(1, (t - 4) / 1.9)) : 1)
                }
            }
        }
    }
    pad.roll(low: 1200)
    let out = Ring(seconds)
    out.add(notes, 1); out.add(notes.hall(seconds: 2.4, size: 1, tone: 3000), 0.5)
    out.add(pad, 1)
    return out.finished()
}
