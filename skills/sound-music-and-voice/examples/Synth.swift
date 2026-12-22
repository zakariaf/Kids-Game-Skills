// Synth.swift: the DSP building blocks of a build-time sound bake tool.
// Plain Swift, no dependencies except AVFoundation for writing the file. Generalised from the
// worked example's bake tool. Every function is deterministic: the same seed writes the same bytes.

import AVFoundation

let sampleRate = 48_000.0

// MARK: pitch and level

/// "C4" -> 261.63 Hz. Accepts sharps ("F#3") and flats ("Bb2").
func hz(_ note: String) -> Double {
    let steps: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
    var rest = note.dropFirst(), semitone = steps[note.first!]!
    if rest.first == "#" { semitone += 1; rest = rest.dropFirst() }
    if rest.first == "b" { semitone -= 1; rest = rest.dropFirst() }
    let midi = semitone + (Int(rest)! + 1) * 12
    return 440 * pow(2, Double(midi - 69) / 12)
}

func decibels(_ gain: Double) -> Double { 20 * log10(max(gain, 1e-9)) }
func gain(_ decibels: Double) -> Double { pow(10, decibels / 20) }
func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * min(1, max(0, t)) }
/// A glide that sounds even to the ear: geometric, not linear, between two frequencies.
func glide(_ a: Double, _ b: Double, _ t: Double) -> Double { a * pow(b / a, min(1, max(0, t))) }

// MARK: envelopes (t in seconds)

/// Raised cosine 0 -> 1. Use it for every fade: it has no corner, so it never clicks.
func rise(_ t: Double, _ length: Double) -> Double { t <= 0 ? 0 : t >= length ? 1 : 0.5 - 0.5 * cos(.pi * t / length) }

/// The palette's shortest attack. The precondition makes a too-sharp recipe fail the bake, not ship.
let minimumAttack = 0.004

/// Struck: a soft attack, then `decay` seconds down to -26 dB.
func pluck(_ t: Double, attack: Double = 0.005, decay: Double) -> Double {
    precondition(attack >= minimumAttack, "attack \(attack) s is sharper than the palette allows")
    return t < 0 ? 0 : rise(t, attack) * exp(-3 * max(0, t - attack) / decay)
}
/// Up over `up` seconds and down over `down`.
func swell(_ t: Double, up: Double, down: Double) -> Double { t < up ? rise(t, up) : 1 - rise(t - up, down) }

// MARK: sources

/// SplitMix64. Seeded, so every bake is identical and a diff of the output means a recipe changed.
struct Dice {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 &+ 0xD1B5_4A32_D192_ED03 }
    mutating func unit() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((z ^ (z >> 31)) >> 11) / 9_007_199_254_740_992
    }
    mutating func between(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }
    mutating func white() -> Double { unit() * 2 - 1 }
}

/// Keeps its phase, so the pitch may change on every sample without a click.
struct Osc {
    var phase = 0.0
    mutating func callAsFunction(_ hz: Double) -> Double {
        defer { phase += hz / sampleRate; if phase >= 1 { phase -= 1 } }
        return sin(2 * .pi * phase)
    }
    /// With harmonics on top (`levels[0]` is the octave). Harmonics above `ceiling` are left out:
    /// the palette's spectral ceiling is enforced here, not remembered.
    mutating func callAsFunction(_ hz: Double, _ levels: [Double], ceiling: Double = 6000) -> Double {
        var out = sin(2 * .pi * phase)
        for (i, a) in levels.enumerated() where hz * Double(i + 2) < ceiling { out += a * sin(2 * .pi * phase * Double(i + 2)) }
        phase += hz / sampleRate
        if phase >= 1 { phase -= 1 }
        return out
    }
}

/// Smooth random movement 0...1, `rate` new values a second: flutter, bristles, gusts.
struct Wander {
    var dice: Dice
    private var a = 0.5, b = 0.5, t = 1.0
    init(_ seed: UInt64) { dice = Dice(seed) }
    mutating func callAsFunction(_ rate: Double) -> Double {
        t += rate / sampleRate
        if t >= 1 { t -= t.rounded(.down); a = b; b = dice.unit() }
        return a + (b - a) * rise(t, 1)
    }
}

/// A sine that dies away by itself: a complex rotation, four multiplies a sample and no `sin`.
/// Cheap enough for hundreds of partials (bells, piano strings, vibes, music-box teeth).
struct Mode {
    private var re: Double, im: Double
    private let c: Double, s: Double
    /// `decay`: seconds down to -26 dB. Use a huge decay (1e6) for a steady partial.
    init(_ hz: Double, _ level: Double, decay: Double, phase: Double = 0) {
        re = level * cos(phase); im = level * sin(phase)
        let d = exp(-3 / decay / sampleRate), w = 2 * .pi * hz / sampleRate
        c = d * cos(w); s = d * sin(w)
    }
    mutating func next() -> Double {
        defer { (re, im) = (re * c - im * s, re * s + im * c) }
        return im
    }
}

// MARK: filters

/// State-variable filter (low, band and high at once); the cutoff may move on every sample.
/// `band` peaks at 1, so a resonant band-pass on noise is a level you can reason about.
struct Filter {
    private var s1 = 0.0, s2 = 0.0, g = 0.0, k = 1.0
    init(_ cutoff: Double = 1000, q: Double = 0.707) { set(cutoff, q: q) }
    mutating func set(_ cutoff: Double, q: Double) { g = tan(.pi * min(cutoff, 20_000) / sampleRate); k = 1 / q }
    mutating func callAsFunction(_ x: Double) -> (low: Double, band: Double, high: Double) {
        let v1 = (s1 + g * (x - s2)) / (1 + g * (g + k)), v2 = s2 + g * v1
        s1 = 2 * v1 - s1; s2 = 2 * v2 - s2
        return (v2, k * v1, x - k * v1 - v2)
    }
    mutating func band(_ x: Double, _ cutoff: Double, q: Double) -> Double { set(cutoff, q: q); return self(x).band }
    mutating func low(_ x: Double, _ cutoff: Double, q: Double = 0.707) -> Double { set(cutoff, q: q); return self(x).low }
    mutating func high(_ x: Double, _ cutoff: Double, q: Double = 0.707) -> Double { set(cutoff, q: q); return self(x).high }
}

/// A small room or a wide hall: 16 crossed delay lines (Hadamard mix) that lose their highs as they fade,
/// four allpass diffusers in front, stereo out. `period` is the loop length in seconds: the slow drift
/// of the lines then fits it a whole number of times, so a reverb on a loop is itself loopable.
struct Reverb {
    private static let lengths = [887, 1013, 1151, 1277, 1423, 1559, 1693, 1831, 1987, 2131, 2287, 2423, 2591, 2741, 2917, 3089]
    private var lines: [[Float]], at = 0, damp = [Double](repeating: 0, count: 16)
    private let delays: [Double], gains: [Double], drift: [Double], depth: Double, tone: Double
    private var time = 0, v = [Double](repeating: 0, count: 16)
    private var diffuse: [[Float]], spots = [0, 0, 0, 0]

    init(seconds: Double, size: Double, tone: Double, period: Double = 8) {
        delays = Self.lengths.map { Double($0) * size }
        gains = delays.map { pow(10, -3 * $0 / sampleRate / seconds) }
        drift = (0..<16).map { 2 * .pi * ((0.13 + 0.031 * Double($0)) * period).rounded(.up) / period }
        depth = 5 * size
        self.tone = 1 - exp(-2 * .pi * tone / sampleRate)
        lines = [[Float]](repeating: [Float](repeating: 0, count: 8192), count: 16)
        diffuse = [241, 337, 461, 613].map { [Float](repeating: 0, count: max(8, Int(Double($0) * size))) }
    }

    mutating func callAsFunction(_ x: Double) -> (left: Double, right: Double) {
        var x = x
        for i in 0..<4 {
            let old = Double(diffuse[i][spots[i]]), into = x + 0.6 * old
            diffuse[i][spots[i]] = Float(into)
            spots[i] = (spots[i] + 1) % diffuse[i].count
            x = old - 0.6 * into
        }
        let t = Double(time) / sampleRate
        for i in 0..<16 {
            let back = delays[i] + depth * (1 + sin(drift[i] * t + Double(i)))
            let whole = Int(back), part = back - Double(whole)
            let a = Double(lines[i][(at - whole) & 8191]), b = Double(lines[i][(at - whole - 1) & 8191])
            damp[i] += tone * (a + (b - a) * part - damp[i])
            v[i] = damp[i] * gains[i]
        }
        let left = v[0] - v[2] + v[4] - v[6] + v[8] - v[10] + v[12] - v[14]
        let right = v[1] - v[3] + v[5] - v[7] + v[9] - v[11] + v[13] - v[15]
        var step = 1
        while step < 16 {
            for i in stride(from: 0, to: 16, by: step * 2) {
                for j in i..<(i + step) { let a = v[j], b = v[j + step]; v[j] = a + b; v[j + step] = a - b }
            }
            step *= 2
        }
        for i in 0..<16 { lines[i][at] = Float(v[i] * 0.25 + x * (i % 3 == 0 ? -0.25 : 0.25)) }
        at = (at + 1) & 8191; time += 1
        return (left * 0.5, right * 0.5)
    }
}

// MARK: measurement

func peak(_ samples: [Float]) -> Double { Double(samples.reduce(0) { max($0, abs($1)) }) }

/// Loudness after ITU-R BS.1770 at 48 kHz: K-weighting, 400 ms blocks every 100 ms, gates at -70 LUFS
/// and 10 LU below the ungated mean. Returns the gated whole (for beds and voice) and the loudest
/// 400 ms (for short effects, which are shorter than the integrating window). Interleaved input.
/// A mono file counts as played on both speakers (power x2).
func loudness(_ samples: [Float], channels: Int) -> (whole: Double, loudest: Double) {
    let frames = samples.count / channels, hop = 4800
    var power = [Double](repeating: 0, count: frames / hop + 1)
    for c in 0..<channels {
        var a1 = 0.0, a2 = 0.0, b1 = 0.0, b2 = 0.0
        for i in 0..<frames {
            // Stage 1: high shelf (head), stage 2: high-pass (RLB). Coefficients for 48 kHz.
            let v = Double(samples[i * channels + c]) + 1.69065929318241 * a1 - 0.73248077421585 * a2
            let shelf = 1.53512485958697 * v - 2.69169618940638 * a1 + 1.19839281085285 * a2
            a2 = a1; a1 = v
            let w = shelf + 1.99004745483398 * b1 - 0.99007225036621 * b2
            let y = w - 2 * b1 + b2
            b2 = b1; b1 = w
            power[i / hop] += y * y * (channels == 1 ? 2 : 1) / Double(hop)
        }
    }
    let blocks = power.count < 4 ? [power.reduce(0, +) / 4]
        : (0...(power.count - 4)).map { (power[$0] + power[$0 + 1] + power[$0 + 2] + power[$0 + 3]) / 4 }
    func lufs(_ p: Double) -> Double { -0.691 + 10 * log10(max(p, 1e-12)) }
    func mean(_ x: [Double]) -> Double { x.isEmpty ? 0 : x.reduce(0, +) / Double(x.count) }
    let heard = blocks.filter { lufs($0) > -70 }, gate = lufs(mean(heard)) - 10
    return (lufs(mean(heard.filter { lufs($0) > gate })), lufs(blocks.max() ?? 0))
}

/// The seam test. From the last sample back to the first, neither the value (`jump`) nor the slope (`bend`)
/// may change by more than the file's own 99.9th percentile sample-to-sample step (`limit`).
/// Self-calibrating: the same test works for a sparse bell loop and a noise loop.
func seam(_ samples: [Float], channels: Int) -> (jump: Double, bend: Double, limit: Double) {
    var worst = (jump: 0.0, bend: 0.0, limit: Double.infinity)
    for c in 0..<channels {
        let x = stride(from: c, to: samples.count, by: channels).map { Double(samples[$0]) }, n = x.count
        let steps = (1..<n).map { abs(x[$0] - x[$0 - 1]) }.sorted()
        let jump = x[0] - x[n - 1]
        worst.jump = max(worst.jump, abs(jump))
        worst.bend = max(worst.bend, abs(jump - (x[n - 1] - x[n - 2])), abs((x[1] - x[0]) - jump))
        worst.limit = min(worst.limit, steps[Int(Double(steps.count) * 0.999)])
    }
    return worst
}

// MARK: file

/// Mono effects as 16-bit PCM (loaded into memory, ends in true silence, no dither);
/// stereo loops as 16-bit Apple Lossless (streamed) with half a bit of triangular dither,
/// so quiet tails fade instead of buzzing. Both in a `.caf` container.
func write(_ samples: [Float], channels: Int, to url: URL) throws {
    var settings: [String: Any] = [AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: channels]
    if channels == 1 {
        settings[AVFormatIDKey] = kAudioFormatLinearPCM
        settings[AVLinearPCMBitDepthKey] = 16
        settings[AVLinearPCMIsFloatKey] = false
        settings[AVLinearPCMIsBigEndianKey] = false
    } else {
        settings[AVFormatIDKey] = kAudioFormatAppleLossless
        settings[AVEncoderBitDepthHintKey] = 16
    }
    let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatInt16, interleaved: true)
    let frames = samples.count / channels
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(frames))!
    buffer.frameLength = AVAudioFrameCount(frames)
    let out = buffer.int16ChannelData![0]
    var dice = Dice(16)
    for i in samples.indices {
        let dither = channels == 1 ? 0 : (dice.unit() + dice.unit() - 1)
        out[i] = Int16(max(-32767, min(32767, (Double(samples[i]) * 32767 + dither).rounded())))
    }
    try file.write(from: buffer)
    file.close()
}
