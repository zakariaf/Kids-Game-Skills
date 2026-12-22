// AudioDirectorTests.swift: the real audio graph rendered into memory (manual rendering mode), with short
// made-up sine files instead of the baked ones. Every behaviour becomes a number: the level of one frequency.
// Generalised from the worked example. Add `@testable import YourApp` when the director lives in an app target.

import AVFAudio
import XCTest

@MainActor final class AudioDirectorTests: XCTestCase {
    /// Refuses to start as often as it is told, like hardware that a phone call holds. The fault injector.
    private final class BusyEngine: AVAudioEngine, @unchecked Sendable {
        var refusals = 0
        override func start() throws {
            guard refusals == 0 else { refusals -= 1; throw CocoaError(.featureUnsupported) }
            try super.start()
        }
    }
    private var folder: URL!, engine: BusyEngine!, audio: AudioDirector!
    private static let rate = 48_000.0

    /// Each file is a sine at its own frequency, so its level can be read out of the mix.
    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try write("Audio/pop.caf", seconds: 0.2, hertz: 440, channels: 1)
        try write("Audio/gesture_loop.caf", seconds: 0.5, hertz: 300, channels: 1)
        try write("Audio/loop_a.caf", seconds: 0.5, hertz: 200, channels: 2)
        try write("Audio/loop_b.caf", seconds: 0.5, hertz: 100, channels: 2)
        try write("Audio/loop_c.caf", seconds: 0.5, hertz: 3000, channels: 2)
        for (name, hz) in [("red_a", 500.0), ("red_b", 1000), ("blue_a", 1500), ("hello", 2000)] {
            try write("Voice/en/\(name).m4a", seconds: 0.3, hertz: hz, channels: 1)
        }
        engine = BusyEngine()
        try engine.enableManualRenderingMode(.offline, format: AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 2)!, maximumFrameCount: 512)
        audio = AudioDirector(folder: folder, lineTakes: ["red": ["red_a", "red_b"], "blue": ["blue_a"], "hello": ["hello"], "never": ["never_made"]], engine: engine)
        await audio.preload(effects: ["pop", "gesture_loop", "missing_effect"], lang: "en")
    }
    override func tearDown() async throws { engine.stop(); try? FileManager.default.removeItem(at: folder) }

    /// A sine at 0.25 of full level, a whole number of cycles long, so it closes on itself.
    private func write(_ path: String, seconds: Double, hertz: Double, channels: UInt32) throws {
        let url = folder.appending(path: path), format = AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: channels)!
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(seconds * Self.rate))!
        b.frameLength = b.frameCapacity
        for c in 0..<Int(channels) {
            for i in 0..<Int(b.frameLength) { b.floatChannelData![c][i] = Float(0.25 * sin(2 * .pi * hertz * Double(i) / Self.rate)) }
        }
        let aac = url.pathExtension == "m4a"
        let file = try AVAudioFile(forWriting: url, settings: [AVFormatIDKey: aac ? kAudioFormatMPEG4AAC : kAudioFormatLinearPCM,
                                                               AVSampleRateKey: Self.rate, AVNumberOfChannelsKey: channels])
        try file.write(from: b)
    }

    /// Left channel of the next `seconds`; the director's glides move along with the rendered time.
    private func render(_ seconds: Double) async throws -> [Float] {
        var out: [Float] = []
        let b = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 512)!
        while Double(out.count) < seconds * Self.rate {
            audio.step(512 / Self.rate)
            guard try engine.renderOffline(512, to: b) == .success else { continue }
            out += UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength))
            try await Task.sleep(for: .milliseconds(1))     // lets "this pass is consumed" callbacks reach the main actor
        }
        return out
    }

    /// Amplitude of one frequency (a single-bin DFT).
    private func level(_ x: ArraySlice<Float>, _ hertz: Double) -> Double {
        var s = 0.0, c = 0.0
        for (i, v) in x.enumerated() {
            let a = 2 * .pi * hertz * Double(i) / Self.rate
            s += Double(v) * sin(a); c += Double(v) * cos(a)
        }
        return 2 * (s * s + c * c).squareRoot() / Double(x.count)
    }

    func testLoopRunsWithoutAGap() async throws {
        audio.setLoop("loop_a", fade: 0.1)
        let x = try await render(3)                          // six passes of half a second
        for start in stride(from: 12_000, to: x.count - 2_400, by: 2_400) {
            XCTAssertEqual(level(x[start..<(start + 2_400)], 200), 0.25, accuracy: 0.02, "at \(Double(start) / Self.rate) s")
        }
    }

    func testLoopsCrossFade() async throws {
        audio.setLoop("loop_a", fade: 0.05); _ = try await render(0.3)
        audio.setLoop("loop_b", fade: 0.4)
        let x = try await render(1), end = x[(x.count - 9_600)...]
        XCTAssertLessThan(level(end, 200), 0.005)
        XCTAssertEqual(level(end, 100), 0.25, accuracy: 0.02)
    }

    /// The engine stopped while the app was away, with and without a notification. This test failed on the
    /// first version of the worked example (level 0.0 instead of 0.25): write it before the fix.
    func testMusicComesBackAfterTheEngineWasStoppedInTheBackground() async throws {
        audio.setLoop("loop_a", fade: 0.05); _ = try await render(0.3)
        for told in [false, true] {
            audio.suspend()
            engine.stop()
            if told { NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: engine) }
            audio.resume()
            let x = try await render(1.2)
            XCTAssertEqual(level(x[(x.count - 9_600)...], 200), 0.25, accuracy: 0.02, "told: \(told)")
        }
    }

    func testAStartThatFailsIsTriedOnceMore() async throws {
        audio.setLoop("loop_a", fade: 0.05); _ = try await render(0.3)
        engine.refusals = 1
        engine.stop()
        NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: engine)
        XCTAssertFalse(engine.isRunning)
        for _ in 0..<80 where !engine.isRunning { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(engine.isRunning, "no second attempt")
        let x = try await render(1.2)
        XCTAssertEqual(level(x[(x.count - 9_600)...], 200), 0.25, accuracy: 0.02)
    }

    func testMissingFilesAreSilence() async throws {
        audio.play(Cue(name: "missing_effect")); audio.speak("never"); audio.setLoop("no_such_loop", fade: 0.1)
        let quiet = try await render(0.2)
        XCTAssertLessThan(quiet.map(abs).max()!, 0.001)
        audio.play(Cue(name: "pop", gain: 0.5))
        let x = try await render(0.15)
        XCTAssertGreaterThan(level(x[1_000..<5_800], 440), 0.05)
    }

    /// AVFAudio raises an Objective-C exception for a player without an engine, as it does when hardware stalls.
    func testAPlayerThatCannotPlayDoesNotEndTheGame() {
        XCTAssertFalse(SafePlay(AVAudioPlayerNode()))
    }

    func testManyEffectsNeverRunOutOfPlayers() async throws {
        for _ in 0..<40 { audio.play(Cue(name: "pop", gain: 0.05)); _ = try await render(0.02) }
        audio.play(Cue(name: "pop"))
        let x = try await render(0.15)
        XCTAssertGreaterThan(level(x[1_000..<5_800], 440), 0.1)
    }

    func testOneLineAtATimeTakesAlternateAndOnlyTheNewestWaits() async throws {
        audio.speak("red"); audio.speak("blue"); audio.speak("hello")
        let x = try await render(1)
        XCTAssertGreaterThan(level(x[4_800..<9_600], 500), 0.1)
        XCTAssertLessThan(level(x[4_800..<9_600], 2000), 0.02, "two lines at once")
        let windows = stride(from: 0, to: x.count - 4_800, by: 2_400).map { x[$0..<($0 + 4_800)] }
        XCTAssertGreaterThan(windows.map { level($0, 2000) }.max()!, 0.1, "the newest line was dropped")
        XCTAssertLessThan(windows.map { level($0, 1500) }.max()!, 0.02, "the replaced line was spoken")
        audio.speak("red")
        let y = try await render(0.25)
        XCTAssertGreaterThan(level(y[4_800..<9_600], 1000), 0.1, "second take")
    }

    func testVoiceDucksTheMusicBy6dB() async throws {
        audio.setLoop("loop_a", fade: 0.05); _ = try await render(0.3)
        audio.speak("hello")
        let x = try await render(0.3)
        XCTAssertEqual(level(x[(x.count - 4_800)...], 200), 0.125, accuracy: 0.02)
        let y = try await render(1.2)
        XCTAssertEqual(level(y[(y.count - 4_800)...], 200), 0.25, accuracy: 0.02, "music comes back")
    }

    func testVoiceDucksTheEffectsBy9dB() async throws {
        audio.setGesture(speed: 1400, loop: "gesture_loop"); _ = try await render(0.5)
        let before = try await render(0.1)
        audio.speak("hello")
        let x = try await render(0.3)
        XCTAssertEqual(level(x[(x.count - 4_800)...], 300) / level(before[...], 300), 0.354, accuracy: 0.04)
    }

    /// Twelve sounds of 0.25 would reach three times full scale without the limiter at the end.
    func testManySoundsAtOnceDoNotClip() async throws {
        _ = try await render(0.1)
        for _ in 0..<12 { audio.play(Cue(name: "pop")) }
        let top = try await render(0.2).map(abs).max()!
        XCTAssertGreaterThan(top, 0.7)
        XCTAssertLessThanOrEqual(top, 1)
    }

    /// A player that has never played must not let the first moment of its file through at full level.
    /// Rendered at the pace of real time with only the director's own ticker: the click came between two ticks.
    func testANewLoopStartsFromSilence() async throws {
        let b = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 512)!
        func listen(_ blocks: Int) async throws -> [Float] {
            var x: [Float] = []
            for _ in 0..<blocks {
                try await Task.sleep(for: .milliseconds(10))
                if try engine.renderOffline(512, to: b) == .success { x += UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength)) }
            }
            return x
        }
        audio.setLoop("loop_a", fade: 0.05); _ = try await listen(100)
        audio.setLoop("loop_c", fade: 60)
        let x = try await listen(12)
        // loop_a's 200 Hz climbs about 0.007 a sample; 3000 Hz at full level would climb 0.1.
        XCTAssertLessThan(zip(x.dropFirst(), x).map { abs($0 - $1) }.max()!, 0.02)
    }

    func testGestureLoopFollowsAndStops() async throws {
        audio.setGesture(speed: 1400, loop: "gesture_loop")
        let x = try await render(0.5)
        XCTAssertGreaterThan(level(x[(x.count - 4_800)...], 300), 0.05)
        audio.setGesture(speed: 0, loop: "gesture_loop")
        _ = try await render(1)
        XCTAssertLessThan(try await render(0.1).map(abs).max()!, 0.001)
    }

    func testMusicSliderAtZeroIsSilent() async throws {
        audio.setLoop("loop_a", fade: 0.05)
        audio.setVolumes(Volumes(voice: 1, effects: 1, music: 0))
        _ = try await render(0.3)
        XCTAssertLessThan(try await render(0.2).map(abs).max()!, 0.001)
    }
}
