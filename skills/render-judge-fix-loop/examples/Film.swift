// Film.swift - scripted play rendered to an MP4 and PNG frames, with drawn fingers and an events.txt,
// so that motion and sound timing can be judged and not only stills.
//
// Raw BGRA frames are piped to ffmpeg. Generalised from the worked example (Scribble Friends).
// Gesture scripts find targets through accessibility ids, so one script works at every device size.

import CoreGraphics
import Foundation
import SpriteKit

@MainActor final class Film<Scene: ReviewableScene> {
    private let session: Session<Scene>, folder: URL, every: Int, small: CGSize
    private let ffmpeg = Process(), pipe = Pipe(), rate: Int
    private var steps = 0, frames = 0
    private var rings: [Int: SKSpriteNode] = [:]

    /// `rate` must divide 60 (the session steps at 60 fps). Frames are kept as PNGs at point size; the film is full size.
    init(_ s: Session<Scene>, _ out: URL, name: String, rate: Int = 30) throws {
        precondition(60 % rate == 0, "fps must divide 60")
        session = s; self.rate = rate; every = 60 / rate; small = s.points
        folder = out.appending(path: name)
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        // Stale frames from an earlier, longer run would mislead a judge.
        for old in try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) where old.lastPathComponent.hasPrefix("frame_") {
            try fm.removeItem(at: old)
        }
        guard let tool = ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg", "/usr/bin/ffmpeg"].first(where: fm.isExecutableFile) else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSLocalizedDescriptionKey: "ffmpeg not found; install it to render films"])
        }
        ffmpeg.executableURL = URL(fileURLWithPath: tool)
        ffmpeg.arguments = ["-y", "-loglevel", "error",
                            "-f", "rawvideo", "-pix_fmt", "bgra", "-s", "\(s.studio.w)x\(s.studio.h)", "-r", "\(rate)", "-i", "-",
                            "-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2",          // H.264 wants even sizes
                            "-c:v", "libx264", "-crf", "17", "-preset", "veryfast", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
                            out.appending(path: name + ".mp4").path]
        ffmpeg.standardInput = pipe
        try ffmpeg.run()
        s.onStep = { [unowned self] in self.frame() }
    }

    private func frame() {
        steps += 1
        guard steps % every == 0 else { return }
        drawFingers()
        let p = session.studio.shoot()
        pipe.fileHandleForWriting.write(p.bytes)
        let c = Pictures.canvas(Int(small.width), Int(small.height))
        c.draw(p.image, in: CGRect(origin: .zero, size: small))
        Pictures.write(c.makeImage()!, folder.appending(path: String(format: "frame_%04d.png", frames)))
        frames += 1
    }

    /// A translucent 40 pt ring per touching finger, above everything, so a judge sees what the "child" did.
    private func drawFingers() {
        for (id, ring) in rings where session.fingers[id] == nil { ring.isHidden = true }
        for (id, p) in session.fingers {
            let ring = rings[id] ?? {
                let c = Pictures.canvas(96, 96)
                c.setFillColor(CGColor(gray: 1, alpha: 0.35)); c.fillEllipse(in: CGRect(x: 6, y: 6, width: 84, height: 84))
                c.setStrokeColor(CGColor(gray: 0.1, alpha: 0.6)); c.setLineWidth(4); c.strokeEllipse(in: CGRect(x: 6, y: 6, width: 84, height: 84))
                let n = SKSpriteNode(texture: SKTexture(cgImage: c.makeImage()!), size: CGSize(width: 40, height: 40))
                n.zPosition = 5000
                session.scene.addChild(n)
                rings[id] = n
                return n
            }()
            ring.isHidden = false
            ring.position = p
        }
    }

    /// Closes the film and writes events.txt: every effect with its time in the film.
    func end(started: Double) throws {
        session.onStep = nil
        rings.values.forEach { $0.removeFromParent() }
        try pipe.fileHandleForWriting.close()
        ffmpeg.waitUntilExit()
        let text = session.log.lines.filter { $0.time >= started }.map { String(format: "%7.2f  %@", $0.time - started, $0.text) }.joined(separator: "\n")
        try (text + "\n").write(to: folder.appending(path: "events.txt"), atomically: true, encoding: .utf8)
        print("  \(frames) frames, \(Double(frames) / Double(rate)) s, ffmpeg exit \(ffmpeg.terminationStatus)")
        if ffmpeg.terminationStatus != 0 { throw CocoaError(.fileWriteUnknown) }
    }
}

// MARK: an example script (neutral names: a stage, props, critters)

extension Session {
    /// A smooth lead-in from a prop to the start of a drawing, a short hold first, then the drawing itself.
    func pull(from prop: CGPoint, along way: [CGPoint]) {
        let lead = (0...26).map { i -> CGPoint in
            let t = CGFloat(i) / 26, e = t * t * (3 - 2 * t)
            return CGPoint(x: prop.x + (way[0].x - prop.x) * e, y: prop.y + (way[0].y - prop.y) * e)
        }
        draw([[CGPoint](repeating: prop, count: 14) + lead + way])
    }

    /// "first": a first launch, one creation, a tap on it. Returns nothing; failures print through `wait`.
    func firstScript() {
        run(6, pace: 0.012)                                                   // the opening plays by itself
        guard let prop = frame("prop.0") else { print("  no prop.0 on screen"); return }
        let c = CGPoint(x: points.width * (size.isTall ? 0.5 : 0.3), y: points.height * 0.6)
        let loop = (0...90).map { i -> CGPoint in let a = Double(i) / 90 * 2 * .pi * 2.2
            return CGPoint(x: c.x + 90 * cos(a) + Double(i) * 0.8, y: c.y + 70 * sin(a)) }
        pull(from: prop.center, along: loop)
        run(5.5, pace: 0.012)                                                 // the creation comes alive
        if let newest = frames(prefix: "critter.").last { tap(newest.center) }
        run(3)
    }
}

// Usage inside the tool:
//   let s = Session(size) { makeStage(for: $0, firstLaunch: true) }
//   let film = try Film(s, out, name: "sequence_first_\(size.name)", rate: fps)
//   let t0 = s.now
//   s.firstScript()
//   try film.end(started: t0)
//   ledger.timing("sequence_first", size.name, rest: String(format: "overdraw %4.2f peak", s.peakOverdraw))
