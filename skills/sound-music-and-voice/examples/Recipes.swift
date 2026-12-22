// Recipes.swift: a sound palette enforced in code, one function per sound, a shared `finish` stage,
// and the bake gate that fails the build. Generalised from the worked example; names are neutral.
// Needs Synth.swift. The palette below is the worked example's (pentatonic, soft); swap in your own.

import Foundation

// MARK: palette

/// The rules every sound of one game obeys. Decide them before the first recipe; the code enforces them.
struct Palette {
    var name: String
    /// Pitch classes allowed (0 = C ... 11 = B). Any effect may then land on any moment of any loop.
    var pitchClasses: Set<Int>
    /// One extra pitch class allowed only below `below` Hz (a deep root colours and never rubs).
    var deepRoot: (pitchClass: Int, below: Double)?
    var effectCeiling = -6.5      // dBFS, baked a little under the -6 house rule
    var loopLoudness = -20.0      // LUFS, gated whole, for music loops
    var spectralCeiling = 6000.0  // Hz, harmonics above this are left out

    /// Worked example only: C major pentatonic with F as a deep root. Not a default.
    static let pentatonicMusicBox = Palette(name: "pentatonic music box", pitchClasses: [0, 2, 4, 7, 9], deepRoot: (5, 180))

    /// The pitch of a named note, or a precondition failure when the note is outside the palette.
    func pitch(_ note: String) -> Double {
        let f = hz(note)
        let pc = (Int((12 * log2(f / 440)).rounded()) + 69) % 12
        let ok = pitchClasses.contains(pc) || (deepRoot.map { $0.pitchClass == pc && f < $0.below } ?? false)
        precondition(ok, "\(note) is outside the \(name) palette and could rub against an effect")
        return f
    }
}

let palette = Palette.pentatonicMusicBox

// MARK: finish

enum Recipes {
    /// Every effect goes through here: a small room, nothing above the spectral ceiling, a rumble cut,
    /// the dry sound closed by itself, a raised-cosine fade to true silence, then the level.
    /// `loud` is the loudest 400 ms in LUFS, as heard next to a loop at the palette's loop loudness.
    static func finish(_ seconds: Double, loud: Double, room: Double = 0.45, tail: Double = 0.3, close: Double = 0.03,
                       _ dry: (Double) -> Double) -> [Float] {
        let n = Int((seconds + tail) * sampleRate), fade = max(0.03, tail * 0.7)
        var hall = Reverb(seconds: 0.42, size: 0.42, tone: 2600)
        var air1 = Filter(palette.spectralCeiling, q: 0.6), air2 = Filter(palette.spectralCeiling + 1000, q: 0.6), rumble = Filter(45)
        var out = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Double(i) / sampleRate
            let x = t < seconds ? dry(t) * (1 - rise(t - (seconds - close), close)) : 0
            let echo = hall(x), wet = x + room * (echo.left + echo.right)
            out[i] = Float(rumble(air2(air1(wet).low).low).high * (1 - rise(t - (seconds + tail - fade), fade)))
        }
        return level(out, loud: loud)
    }

    /// The lower of "gain to reach the loudness target" and "gain to reach the peak ceiling".
    static func level(_ x: [Float], loud: Double) -> [Float] {
        let up = min(gain(loud - loudness(x, channels: 1).loudest), gain(palette.effectCeiling) / max(peak(x), 1e-9))
        return x.map { $0 * Float(up) }
    }

    // MARK: shared parts

    /// A soft knock with a body of its own around 300-900 Hz, because that is the part a phone speaker plays.
    /// Most of the body is band-passed noise: a clear pitch there reads as a knock on wood.
    struct Knock {
        var low = Osc(), box = Osc(), felt = Filter(), felt2 = Filter(1100, q: 0.6), dice = Dice(7)
        mutating func callAsFunction(_ t: Double, from: Double, to: Double, decay: Double, body: Double) -> Double {
            low(to + (from - to) * exp(-max(0, t) / 0.018), [0.5, 0.3, 0.12]) * pluck(t, attack: 0.009, decay: decay) * 0.42
                + box(body * 0.8) * pluck(t, attack: 0.014, decay: decay * 0.6) * 0.1
                + felt2(felt.band(dice.white(), body, q: 1.1)).low * pluck(t, attack: 0.012, decay: decay * 0.8) * 2.8
        }
    }

    /// A bubble that closes: the pitch runs up while the sound dies. Sine plus a resonant band-pass on noise.
    static func plop(_ t: Double, _ osc: inout Osc, _ ring: inout Filter, _ noise: Double,
                     from: Double, to: Double, over: Double, decay: Double) -> Double {
        let f = glide(from, to, t / over)
        return (osc(f, [0.1]) + ring.band(noise, f, q: 9) * 0.7) * pluck(t, attack: 0.006, decay: decay)
    }

    // MARK: recipes (one function per sound, each with its own seed)

    /// Something falls and lands softly: a falling glide, a knock with a phone-audible body, a wet splat, a small bead.
    static func drop() -> [Float] {
        var fall = Osc(), low = Knock(), bead = Osc(), splat = Filter(), dice = Dice(1)
        return finish(0.62, loud: -20) { t in
            let falling = fall(glide(900, 300, t / 0.25), [0.12]) * rise(t, 0.09) * (1 - rise(t - 0.215, 0.045)) * 0.42
            let s = t - 0.252
            let hit = low(s, from: 150, to: 70, decay: 0.16, body: 350) * 0.9
            let wet = splat.low(dice.white(), glide(1500, 420, s / 0.12), q: 1.2) * pluck(s, decay: 0.09) * 0.5
            let tail = bead(glide(330, 620, (s - 0.09) / 0.07)) * pluck(s - 0.09, attack: 0.008, decay: 0.11) * 0.24
            return falling + hit + wet + tail
        }
    }

    /// Water says "water" when a smaller bubble always follows the first. `take` 1...3 changes the pitch.
    static func bubble(_ take: Int) -> [Float] {
        let up = [1, 1.13, 0.9][take - 1], after = [0.095, 0.075, 0.115][take - 1], small = [820.0, 940, 760][take - 1]
        var a = Osc(), b = Osc(), ra = Filter(), rb = Filter(), dice = Dice(UInt64(85 + take))
        return finish(0.24, loud: -26, room: 0.84, tail: 0.25) { t in
            let n = dice.white()
            return plop(t, &a, &ra, n, from: 520 * up, to: 1050 * up, over: 0.075, decay: 0.1)
                + plop(t - after, &b, &rb, n, from: small, to: small * 1.8, over: 0.055, decay: 0.07) * 0.5
        }
    }

    /// A finger in something thick: two noise bands open and close like a mouth (380-720 and 900-1500 Hz),
    /// a 35 Hz wobble, five tiny bubbles escape, a quiet low sine underneath.
    static func squish() -> [Float] {
        var dice = Dice(2), mud = Filter(), wet = Filter(), low = Osc(), body = Osc()
        let beads = (0..<5).map { k in (at: 0.03 + 0.032 * Double(k) + dice.between(-0.008, 0.008), f: dice.between(420, 760), a: dice.between(0.3, 0.55)) }
        var osc = [Osc](repeating: Osc(), count: 5), ring = [Filter](repeating: Filter(), count: 5)
        return finish(0.26, loud: -22, tail: 0.18) { t in
            let n = dice.white(), open = swell(t, up: 0.07, down: 0.13), wobble = 0.65 - 0.35 * cos(2 * .pi * 35 * t)
            var x = (mud.band(n, glide(380, 720, open), q: 3) * 1.3 + wet.band(n, glide(900, 1500, open), q: 2.5) * 0.45) * wobble * swell(t, up: 0.025, down: 0.17)
            x += (low(glide(180, 120, t / 0.13)) * 0.35 + body(glide(420, 300, t / 0.12), [0.2]) * 0.4) * pluck(t, attack: 0.008, decay: 0.15)
            for (k, b) in beads.enumerated() { x += plop(t - b.at, &osc[k], &ring[k], n, from: b.f, to: b.f * 1.6, over: 0.035, decay: 0.05) * b.a }
            return x
        }
    }

    /// A toy creature giggles (not a human sample): short "ha/he" notes at 7 a second, a soft triangle-ish
    /// voice plus 15 % breath through two formant band-passes (800 and 1400 Hz) that alternate open and
    /// less open; each note scoops up into its pitch and relaxes; the last is longer. Each take is a
    /// different tune inside the palette. Start no higher than A5: higher read as shrill to a listener.
    static func giggle(_ tune: [String], seed: UInt64) -> [Float] {
        let notes = tune.map(palette.pitch), period = 1 / 7.0
        var dice = Dice(seed), voice = Osc(), f1 = Filter(), f2 = Filter(), breath = Filter(), wide = Filter(3000, q: 0.7)
        let starts = notes.indices.map { $0 == 0 ? 0.0 : Double($0) * period + dice.between(-0.007, 0.007) }
        let force = notes.indices.map { (1 - 0.1 * Double($0)) * dice.between(0.88, 1.08) }
        let open = notes.indices.map { $0 % 2 == 0 ? 1.0 : dice.between(1.08, 1.2) }
        return finish(Double(notes.count) * period + 0.1, loud: -19, tail: 0.28) { t in
            let k = starts.lastIndex { t >= $0 } ?? 0, s = t - starts[k], last = k == notes.count - 1
            let long = last ? 0.13 : 0.082
            let f = notes[k] * pow(2, (-2.6 * exp(-s / 0.016) - (last ? 3.6 : 1.6) * pow(min(1, s / long), 2)) / 12)
            let note = voice(f, [0.3, 0.24, 0.1, 0.07]) * swell(s - 0.008, up: 0.022, down: long - 0.03)
            let air = dice.white() * 0.15 * (swell(s, up: 0.012, down: 0.05) * 1.6 + swell(s, up: 0.03, down: long))
            let x = (note + breath.band(air, 1700, q: 0.7) * 3) * force[k]
            return wide(x * 0.3 + f1.band(x, 800 * open[k], q: 2.2) + 1.1 * f2.band(x, 1400 * open[k], q: 2.6)).low
        }
    }

    /// A chord that opens like a flower: bell voices (sine pair a hair apart plus an inharmonic 2.76x partial),
    /// 24 ms from note to note, 1.2 s decay.
    static func bell(_ chord: [String]) -> [Float] {
        let notes = chord.enumerated().map { (f: palette.pitch($1), at: 0.024 * Double($0), a: 1 - 0.1 * Double($0)) }
        var low = [Osc](repeating: Osc(), count: notes.count), high = low, slow = low
        return finish(1.5, loud: -17.5, room: 0.84, tail: 0.5) { t in
            var x = 0.0
            for (i, n) in notes.enumerated() {
                let s = t - n.at
                x += n.a * ((low[i](n.f * 0.9994) + slow[i](n.f * 1.0006)) * 0.5 * pluck(s, attack: 0.007, decay: 1.2)
                    + high[i](n.f * 2.76) * 0.2 * pluck(s, attack: 0.005, decay: 0.3))
            }
            return x
        }
    }

    /// One felt-piano note as an effect: 8 harmonics, two strings a hair apart (a quick first fall and a
    /// long second one), hammer noise low-passed at 330 Hz. Built from `Mode`, so it is cheap.
    static func feltPiano(_ note: String, force: Double = 0.8, seed: UInt64 = 3) -> [Float] {
        let f = palette.pitch(note), bright = 0.30 + 0.16 * force, long = 5.5 * pow(262 / f, 0.45)
        var dice = Dice(seed), modes: [Mode] = []
        for h in 1...8 {
            let n = Double(h), fh = f * n * (1 + 0.00025 * n * n)      // a little stretch, like real strings
            if fh > palette.spectralCeiling { break }
            let a = pow(bright, n - 1) * (h == 2 ? 1.15 : 1), d = long / pow(n, 0.75), off = 1 + 0.00035 * dice.between(0.7, 1.3)
            modes.append(Mode(fh, a * 0.62, decay: d * 0.35))
            modes.append(Mode(fh * off, a * 0.38, decay: d, phase: dice.between(-0.5, 0.5)))
        }
        var hammer = Filter(330)
        return finish(1.6, loud: -21, room: 0.6, tail: 0.4) { t in
            var x = 0.0
            for i in modes.indices { x += modes[i].next() }
            return x * rise(t, 0.009) * 0.5 + hammer(dice.white()).low * pluck(t, attack: 0.006, decay: 0.05) * 0.5
        }
    }
}

// MARK: bake gate

/// Renders every job in parallel, writes it, prints one report line per file and returns the exit code.
/// The gate: finite and audible (peak above -60 dBFS), peak under the ceiling, loops without a seam.
enum Bake {
    struct Job { var name: String, channels: Int, loops: Bool, render: () -> [Float] }

    static func run(_ jobs: [Job], into folder: URL) -> Int32 {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var reports = [String](repeating: "", count: jobs.count), faults: [String] = []
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: jobs.count) { i in
            let job = jobs[i], samples = job.render()
            let top = decibels(peak(samples)), loud = loudness(samples, channels: job.channels)
            var line = job.name.padding(toLength: 16, withPad: " ", startingAt: 0)
                + String(format: "%6.2f s  peak %6.1f dBFS  loudest %6.1f  whole %6.1f LUFS",
                         Double(samples.count / job.channels) / sampleRate, top, loud.loudest, loud.whole)
            var bad: [String] = []
            if !samples.allSatisfy(\.isFinite) || top < -60 { bad.append("\(job.name): silent or broken") }
            if top > -6 { bad.append("\(job.name): peak \(String(format: "%.1f", top)) dBFS is over -6") }
            if job.loops {
                let s = seam(samples, channels: job.channels)
                line += String(format: "  seam %.5f, bend %.5f of %.5f", s.jump, s.bend, s.limit)
                if max(s.jump, s.bend) > s.limit { bad.append("\(job.name): the loop has a seam") }
            }
            do { try write(samples, channels: job.channels, to: folder.appendingPathComponent(job.name + ".caf")) }
            catch { bad.append("\(job.name): \(error)") }
            lock.lock(); reports[i] = line; faults += bad; lock.unlock()
        }
        print(reports.joined(separator: "\n"))
        faults.forEach { print("FAIL \($0)") }
        print(faults.isEmpty ? "RESULT: PASS (\(jobs.count) files)" : "RESULT: FAIL (\(faults.count) problems)")
        return faults.isEmpty ? 0 : 1
    }
}
