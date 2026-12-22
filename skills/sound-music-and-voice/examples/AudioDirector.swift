// AudioDirector.swift: the one owner of the audio hardware (AVAudioEngine). Generalised skeleton from the
// worked example, neutral names. Needs SafePlay.h/.m through the bridging header.
//
// Graph: players -> one mixer per bus (voice, effects, music) -> a 1-band low-pass on effects and music
// (for a "muffled" moment such as under water) -> `all` -> Apple peak limiter (last) -> main mixer.
// Rules it keeps: a missing file is silence, never an error; every play goes through SafePlay; act on an
// interruption only when it has ended; at most one retry pending; restart everything on resume; players
// silent from creation and after every stop; equal-power cross-fades; a glide ticker that sleeps when idle.

import AVFAudio

struct Cue: Sendable { var name: String; var gain = 1.0; var pan = 0.0 }
struct Volumes: Sendable { var voice = 1.0, effects = 1.0, music = 1.0 }

@MainActor final class AudioDirector {
    private enum Level { static let duck = 0.5, gesture = 0.55, muffled = 1100.0, open = 20_000.0 }

    private let engine: AVAudioEngine, folder: URL
    private let voices = AVAudioMixerNode(), effectsBus = AVAudioMixerNode(), music = AVAudioMixerNode(), all = AVAudioMixerNode()
    private let limiter = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
        componentType: kAudioUnitType_Effect, componentSubType: kAudioUnitSubType_PeakLimiter,
        componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0))
    private let effectsEQ = AVAudioUnitEQ(numberOfBands: 1), musicEQ = AVAudioUnitEQ(numberOfBands: 1)
    private let voicePlayer = AVAudioPlayerNode(), gesturePlayer = AVAudioPlayerNode()
    private let players = (0..<12).map { _ in AVAudioPlayerNode() }     // round robin; enough for a crowd
    private var nextPlayer = 0, busy: [ObjectIdentifier: Int] = [:]
    private var loops: [LoopPlayer] = []

    private var volumes: Volumes
    private var clips: [String: AVAudioPCMBuffer] = [:]
    private let lineTakes: [String: [String]]                // voice line -> its take files
    private var take: [String: Int] = [:]
    /// A counter, not a Bool: the end of an old line must not end the new one.
    private var speaking: Int?, spoken = 0, waiting: String?

    private var wantedLoop: (name: String, fade: Double)?
    private var suspended = false, gestureRunning = false
    private var ducking = Glide(1), cutoff = Glide(log(Level.open)), gesture = Glide(0)
    private var ticker: Task<Void, Never>?, retry: Task<Void, Never>?

    static let mono = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
    static let stereo = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2)!

    /// `folder` holds `Audio/` (effects and loops) and `Voice/<lang>/`. Tests hand in an engine in manual rendering mode.
    init(folder: URL, lineTakes: [String: [String]], volumes: Volumes = Volumes(), engine: AVAudioEngine = AVAudioEngine()) {
        self.folder = folder; self.lineTakes = lineTakes; self.volumes = volumes; self.engine = engine
        ([voices, effectsBus, music, all, limiter, effectsEQ, musicEQ, voicePlayer, gesturePlayer] + players).forEach(engine.attach)
        loops = (0..<3).map { _ in LoopPlayer() }   // two cross-fade; the third for a change before a fade is over
        loops.forEach { engine.attach($0.node); engine.connect($0.node, to: music, format: Self.stereo) }
        for p in players + [gesturePlayer] { engine.connect(p, to: effectsBus, format: Self.mono) }
        engine.connect(voicePlayer, to: voices, format: Self.mono)
        for (mixer, eq) in [(effectsBus, effectsEQ), (music, musicEQ)] {
            eq.bands[0].filterType = .lowPass; eq.bands[0].frequency = Float(Level.open); eq.bands[0].bypass = false
            engine.connect(mixer, to: eq, format: Self.stereo)
            engine.connect(eq, to: all, format: Self.stereo)
        }
        engine.connect(voices, to: all, format: Self.stereo)
        engine.connect(all, to: limiter, format: Self.stereo)                 // the limiter is last
        engine.connect(limiter, to: engine.mainMixerNode, format: Self.stereo)
        gesturePlayer.volume = 0
        applyVolumes()
        listen()
        start()
    }

    // MARK: files

    /// Loads effects and one language's voice takes off the main actor. Loops are streamed, not loaded.
    func preload(effects: [String], lang: String) async {
        let folder = folder
        var files = effects.map { ($0, folder.appending(path: "Audio/\($0).caf")) }
        files += lineTakes.values.joined().map { ($0, folder.appending(path: "Voice/\(lang)/\($0).m4a")) }
        clips = await Self.load(files)
    }

    private struct Loaded: @unchecked Sendable { var clips: [String: AVAudioPCMBuffer] = [:] }   // written once, then read only
    private static func load(_ files: [(String, URL)]) async -> [String: AVAudioPCMBuffer] {
        await Task.detached(priority: .userInitiated) {
            var out = Loaded()
            for (name, url) in files { out.clips[name] = read(url) }          // missing or unreadable: nil, i.e. silence
            return out
        }.value.clips
    }

    /// A whole file as 48 kHz mono, whatever it was, so the graph has one fixed format.
    private nonisolated static func read(_ url: URL) -> AVAudioPCMBuffer? {
        let mono = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
        guard let file = try? AVAudioFile(forReading: url), file.length > 0,
              let raw = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: raw)) != nil else { return nil }
        if raw.format == mono { return raw }
        guard let converter = AVAudioConverter(from: raw.format, to: mono),
              let out = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: AVAudioFrameCount(Double(raw.frameLength) * 48_000 / raw.format.sampleRate) + 64)
        else { return nil }
        nonisolated(unsafe) var source: AVAudioPCMBuffer? = raw
        converter.convert(to: out, error: nil) { _, status in
            defer { source = nil }
            status.pointee = source == nil ? .endOfStream : .haveData
            return source
        }
        return out.frameLength > 0 ? out : nil
    }

    // MARK: engine life

    private func start() {
        guard !suspended else { return }
        if !engine.isRunning {
            #if os(iOS)
            // The session category is a design choice per game (the worked example chose .ambient: it obeys the
            // silent switch and lets other audio play on). Pick yours deliberately and write it in the design doc.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            try? AVAudioSession.sharedInstance().setActive(true)
            #endif
            try? engine.start()
        }
        // A loop asked for while the engine could not run is asked for again.
        if engine.isRunning, let w = wantedLoop, !loops.contains(where: { $0.name == w.name }) { wantedLoop = nil; setLoop(w.name, fade: w.fade) }
    }

    /// A configuration change, an ended interruption or a media-services reset stops the engine and forgets
    /// what was scheduled: stop everything, start again, loop included. If the hardware is still taken,
    /// one `last` attempt follows by itself.
    private func restart(last: Bool = false) {
        guard !suspended else { return }
        retry?.cancel(); retry = nil
        ([voicePlayer, gesturePlayer] + players).forEach { $0.stop() }
        loops.forEach { $0.stop() }
        speaking = nil; waiting = nil; gestureRunning = false; ducking.target = 1
        wantedLoop?.fade = 0.6
        start()
        wake()
        if !engine.isRunning, !last { retryLater(3, last: true) }
    }

    /// A sound is wanted while the hardware is taken: one more attempt later, never more than one pending.
    private func wanted() {
        guard !engine.isRunning, !suspended, retry == nil else { return }
        retryLater(3, last: true)
    }
    private func retryLater(_ seconds: Double, last: Bool) {
        retry?.cancel()
        retry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            self.retry = nil
            if !self.engine.isRunning || !last { self.restart(last: last) }
        }
    }

    /// The engine says it runs but the hardware does not answer: silence now, a new start in a second.
    private func stalled() { engine.stop(); retryLater(1, last: false) }

    private func listen() {
        let center = NotificationCenter.default
        func on(_ name: Notification.Name, _ object: AnyObject?, _ act: @escaping @MainActor @Sendable (AudioDirector) -> Void) {
            center.addObserver(forName: name, object: object, queue: .main) { [weak self] note in
                #if os(iOS)
                // The beginning of an interruption needs nothing: the system has already stopped the engine.
                if name == AVAudioSession.interruptionNotification,
                   note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt != AVAudioSession.InterruptionType.ended.rawValue { return }
                #endif
                MainActor.assumeIsolated { if let self { act(self) } }
            }
        }
        on(.AVAudioEngineConfigurationChange, engine) { $0.restart() }
        #if os(iOS)
        on(AVAudioSession.interruptionNotification, nil) { $0.restart() }
        // Apple advises rebuilding the audio objects after a media-services reset; restarting is the
        // minimum. The worked example restarted and did not test a rebuild. Decide and test yours.
        on(AVAudioSession.mediaServicesWereResetNotification, nil) { $0.restart() }
        #endif
    }

    func suspend() {
        suspended = true
        engine.pause()
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    /// The system may have stopped the engine meanwhile without a word, and then players only seem to play.
    /// So after any suspension everything starts again (the loop restarts from its beginning with a short fade).
    func resume() {
        let was = suspended
        suspended = false
        if was || !engine.isRunning { restart() } else { wake() }
    }

    // MARK: effects

    func play(_ cue: Cue) {
        wanted()
        guard engine.isRunning, let clip = clips[cue.name] else { return }
        let order = players.indices.map { (nextPlayer + $0) % players.count }
        let i = order.first { !players[$0].isPlaying } ?? nextPlayer     // a free player, or the oldest
        nextPlayer = (i + 1) % players.count
        let p = players[i]
        p.stop()
        p.volume = Float(min(1, max(0, cue.gain))); p.pan = Float(min(1, max(-1, cue.pan)))
        busy[ObjectIdentifier(p), default: 0] += 1
        p.scheduleBuffer(clip, at: nil, completionCallbackType: .dataRendered) { [weak self] _ in
            Task { @MainActor in self?.finished(p) }
        }
        if !SafePlay(p) { stalled() }
    }
    private func finished(_ p: AVAudioPlayerNode) {
        busy[ObjectIdentifier(p), default: 1] -= 1
        if busy[ObjectIdentifier(p)] == 0 { p.stop() }
    }

    /// A short loop that follows a continuous gesture (a brush, a slide): level from speed, fast attack,
    /// slower release, stopped once it has arrived at zero. `speed` in points per second.
    func setGesture(speed: Double, loop name: String) {
        gesture.target = speed <= 0 ? 0 : Level.gesture * pow(min(1, speed / 1400), 0.6)
        if gesture.target > 0, !gestureRunning, engine.isRunning, let loop = clips[name] {
            gestureRunning = true
            gesturePlayer.scheduleBuffer(loop, at: nil, options: .loops)
            if !SafePlay(gesturePlayer) { return stalled() }
        }
        if gestureRunning { wake() }
    }

    func setMuffled(_ on: Bool) { cutoff.target = log(on ? Level.muffled : Level.open); wake() }

    // MARK: music loops

    func setLoop(_ name: String, fade: Double) {
        if wantedLoop?.name == name, loops.contains(where: { $0.name == name && $0.gain.target == 1 }) { return }
        wantedLoop = (name, fade)
        wanted()
        guard engine.isRunning else { return }
        for l in loops { l.gain.glide(to: 0, seconds: fade) }
        // The quietest player takes the new loop; if that very loop is still fading out it just turns back.
        let next = loops.first { $0.name == name } ?? loops.min { $0.gain.value < $1.gain.value }!
        if next.name != name {
            next.stop()
            guard let file = try? AVAudioFile(forReading: folder.appending(path: "Audio/\(name).caf")) else { return }
            guard next.start(name, file) else { return stalled() }
        }
        next.gain.glide(to: 1, seconds: fade)
        wake()
    }

    // MARK: voice

    /// One line plays, at most one waits, a newer line replaces the waiting one. Takes alternate.
    func speak(_ line: String) {
        if speaking != nil { waiting = line; return }
        wanted()
        guard engine.isRunning else { return }
        let files = (lineTakes[line] ?? []).filter { clips[$0] != nil }
        guard !files.isEmpty else { return }
        let n = take[line, default: 0]
        take[line] = n + 1
        spoken += 1
        let id = spoken
        speaking = id
        if volumes.voice > 0 { ducking.glide(to: Level.duck, seconds: 0.15); wake() }
        voicePlayer.scheduleBuffer(clips[files[n % files.count]]!, at: nil, completionCallbackType: .dataRendered) { [weak self] _ in
            Task { @MainActor in self?.said(id) }
        }
        if !SafePlay(voicePlayer) { stalled() }
    }
    private func said(_ id: Int) {
        guard speaking == id else { return }
        speaking = nil
        if let next = waiting { waiting = nil; speak(next) }
        if speaking == nil { ducking.glide(to: 1, seconds: 0.5); wake() }
    }

    func setVolumes(_ v: Volumes) { volumes = v; applyVolumes() }

    /// Sliders map by the square: half-way along sounds about half as loud. Under a voice the music
    /// drops by `duck` (6 dB) and the effects by duck^1.5 (9 dB), because effects compete with speech more.
    private func applyVolumes() {
        func curve(_ v: Double) -> Float { Float(v * v) }
        voices.outputVolume = curve(volumes.voice)
        effectsBus.outputVolume = curve(volumes.effects) * Float(pow(ducking.value, 1.5))
        music.outputVolume = curve(volumes.music) * Float(ducking.value)
    }

    // MARK: glides

    /// A 16 ms ticker that runs only while something is on its way.
    private func wake() {
        guard ticker == nil else { return }
        ticker = Task { [weak self] in
            var last = ContinuousClock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard let self else { return }
                let now = ContinuousClock.now, d = now - last
                last = now
                if !self.step(Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18) { self.ticker = nil; return }
            }
        }
    }

    /// Advances every glide by `dt` seconds. False when everything has arrived. Tests call it directly.
    @discardableResult func step(_ dt: Double) -> Bool {
        guard !suspended else { return false }
        ducking.step(dt); cutoff.step(dt, time: 0.25)
        gesture.step(dt, time: gesture.target > gesture.value ? 0.05 : 0.09)
        applyVolumes()
        for eq in [effectsEQ, musicEQ] { eq.bands[0].frequency = Float(exp(cutoff.value)) }     // log domain sweep
        gesturePlayer.volume = Float(gesture.value)
        if gestureRunning, gesture.arrived, gesture.target == 0 { gesturePlayer.stop(); gestureRunning = false }
        for l in loops {
            l.gain.step(dt)
            l.node.volume = Float(sin(l.gain.value * .pi / 2))      // equal power: no dip mid cross-fade
            if l.gain.arrived, l.gain.target == 0 { l.stop() }
        }
        return !(ducking.arrived && cutoff.arrived && gesture.arrived && loops.allSatisfy(\.gain.arrived))
    }
}

/// A level on its way: in a straight line over a given time, or as a soft exponential follow.
struct Glide {
    private(set) var value: Double
    var target: Double { didSet { rate = nil } }
    private var rate: Double?
    init(_ v: Double) { value = v; target = v }
    var arrived: Bool { value == target }
    mutating func glide(to t: Double, seconds: Double) { target = t; rate = abs(t - value) / max(seconds, 0.01) }
    mutating func step(_ dt: Double, time: Double = 0.1) {
        if let rate { value += min(rate * dt, abs(target - value)) * (target > value ? 1 : -1) }
        else { value += (target - value) * (1 - exp(-dt / time)) }
        if abs(target - value) < 0.002 { value = target }
    }
}

/// One music loop streamed from disk: the same file scheduled back to back, always two passes ahead.
@MainActor final class LoopPlayer {
    let node = AVAudioPlayerNode()
    var gain = Glide(0)
    private(set) var name: String?
    /// Changes with every start and stop, so passes of an earlier loop schedule nothing more.
    private var run = 0

    /// Silent from creation: a mixer volume set to 0 at the moment of start lets the old value through (a click).
    init() { node.volume = 0 }

    func start(_ name: String, _ file: AVAudioFile) -> Bool {
        self.name = name; run += 1
        schedule(file, run); schedule(file, run)
        return SafePlay(node)
    }
    private func schedule(_ file: AVAudioFile, _ id: Int) {
        node.scheduleSegment(file, startingFrame: 0, frameCount: AVAudioFrameCount(file.length), at: nil,
                             completionCallbackType: .dataConsumed) { [weak self] _ in
            Task { @MainActor in if let self, self.run == id { self.schedule(file, id) } }
        }
    }
    func stop() { run += 1; name = nil; gain = Glide(0); node.stop(); node.volume = 0 }
}
