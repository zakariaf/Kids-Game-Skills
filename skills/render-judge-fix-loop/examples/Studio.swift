// Studio.swift - offscreen renderer for review shots (SpriteKit + Metal, macOS tool).
//
// Renders the game's REAL SKScene through SKRenderer, the renderer the app's view uses, without a window,
// at exact times the tool chooses. Generalised from the review tool of the worked example (Scribble Friends).
// Part of a never-shipped tool package that links the game's own modules.

import AppKit
import CoreText
import Metal
import SpriteKit
import UniformTypeIdentifiers

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

/// Lets the main queue work for a moment: decoding and other background work come back on it.
@MainActor func pump(_ seconds: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }

/// Runs async work to its end from the tool's straight-line code. Returns wall-clock milliseconds.
@MainActor @discardableResult func finish(_ work: @escaping @MainActor () async -> Void) -> Double {
    var done = false
    let start = CACurrentMediaTime()
    Task { @MainActor in await work(); done = true }
    while !done { pump(0.002) }
    return (CACurrentMediaTime() - start) * 1000
}

/// One rendered frame. BGRA, premultiplied, top row first.
struct Pixels {
    var w: Int, h: Int, bytes: Data

    var image: CGImage {
        CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: sRGB,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                provider: CGDataProvider(data: bytes as CFData)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }

    /// Colour (sRGB 0...1, as stored: premultiplied) and alpha of every pixel.
    func forEach(_ f: (_ i: Int, _ rgb: SIMD3<Double>, _ a: Double) -> Void) {
        bytes.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            for i in 0..<(w * h) {
                f(i, SIMD3(Double(b[i * 4 + 2]), Double(b[i * 4 + 1]), Double(b[i * 4])) / 255, Double(b[i * 4 + 3]) / 255)
            }
        }
    }

    func mask(alphaOver limit: Double) -> [Bool] {
        var m = [Bool](repeating: false, count: w * h)
        forEach { i, _, a in m[i] = a > limit }
        return m
    }
}

/// Runs one SKScene through SKRenderer with exact times and no window.
@MainActor final class Studio {
    private static let device = MTLCreateSystemDefaultDevice()!
    private static let queue = device.makeCommandQueue()!

    let scene: SKScene, w: Int, h: Int
    private let renderer: SKRenderer, target: MTLTexture
    private(set) var gpuMs = 0.0

    init(_ scene: SKScene, pixels: CGSize) {
        self.scene = scene
        scene.scaleMode = .fill
        w = Int(pixels.width); h = Int(pixels.height)
        renderer = SKRenderer(device: Self.device)
        // Match the app's view settings exactly, or z-order and the picture differ.
        renderer.ignoresSiblingOrder = true
        renderer.scene = scene
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        target = Self.device.makeTexture(descriptor: d)!
    }

    /// The only thing that moves time.
    func update(_ time: Double) { renderer.update(atTime: time) }

    private func draw() {
        let p = MTLRenderPassDescriptor()
        p.colorAttachments[0].texture = target
        p.colorAttachments[0].loadAction = .clear
        p.colorAttachments[0].storeAction = .store
        // SKRenderer leaves the scene's own background colour out: clear to it, premultiplied.
        let b = scene.backgroundColor.usingColorSpace(.sRGB)!, a = b.alphaComponent
        p.colorAttachments[0].clearColor = MTLClearColor(red: b.redComponent * a, green: b.greenComponent * a, blue: b.blueComponent * a, alpha: a)
        let c = Self.queue.makeCommandBuffer()!
        renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: c, renderPassDescriptor: p)
        c.commit(); c.waitUntilCompleted()
        if let e = c.error { print("GPU error: \(e)") }
        gpuMs = (c.gpuEndTime - c.gpuStartTime) * 1000
    }

    /// The scene as it stands.
    func shoot() -> Pixels {
        draw()
        var b = Data(count: w * h * 4)
        b.withUnsafeMutableBytes { target.getBytes($0.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0) }
        return Pixels(w: w, h: h, bytes: b)
    }

    /// GPU ms of this frame: the fastest of eight draws after one that uploads everything. A lower bound only.
    func time() -> Double {
        draw()
        return (0..<8).map { _ in draw(); return gpuMs }.min()!
    }

    /// Only these nodes and what is inside them, on transparent: an isolated layer for measuring.
    func shoot(only keep: [SKNode]) -> Pixels {
        var hidden: [SKNode] = []
        let keep = Set(keep.map(ObjectIdentifier.init))
        func visit(_ n: SKNode) -> Bool {
            if keep.contains(ObjectIdentifier(n)) { return true }
            let inside = n.children.map { ($0, visit($0)) }
            guard inside.contains(where: \.1) else { return false }
            for (c, has) in inside where !has && !c.isHidden { c.isHidden = true; hidden.append(c) }
            return true
        }
        let background = scene.backgroundColor
        scene.backgroundColor = .clear
        if !visit(scene) { for c in scene.children where !c.isHidden { c.isHidden = true; hidden.append(c) } }
        defer { hidden.forEach { $0.isHidden = false }; scene.backgroundColor = background }
        return shoot()
    }

    /// A few frames so shaders compile and textures upload before a picture a judge will see.
    func warm(at t: Double) { for i in 0..<3 { update(t + Double(i) / 60); _ = shoot() } }
}

extension SKNode {
    /// Every node below this one, depth first.
    var all: [SKNode] { children.flatMap { [$0] + $0.all } }
    /// Visible on screen, not only by its own flag.
    var isShown: Bool { !isHidden && alpha > 0.01 && (parent?.isShown ?? true) }
}

// MARK: pictures

@MainActor enum Pictures {
    private nonisolated static let writers = DispatchGroup(), slots = DispatchSemaphore(value: 6)

    /// PNGs are encoded in the background, six at a time; call `wait()` before the tool exits.
    static func write(_ i: CGImage, _ url: URL) {
        slots.wait()
        DispatchQueue.global(qos: .userInitiated).async(group: writers) {
            defer { slots.signal() }
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { print("cannot write \(url.path)"); return }
            CGImageDestinationAddImage(d, i, nil)
            if !CGImageDestinationFinalize(d) { print("cannot write \(url.path)") }
        }
    }
    static func wait() { writers.wait() }

    static func canvas(_ w: Int, _ h: Int) -> CGContext {
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.interpolationQuality = .high
        return c
    }

    static func label(_ s: String, at p: CGPoint, size: CGFloat, in c: CGContext, color: NSColor = NSColor(white: 0.93, alpha: 1)) {
        let l = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: .semibold), .foregroundColor: color]))
        c.textPosition = p
        CTLineDraw(l, c)
    }

    /// A crop given in scene points (y up) of a picture rendered at `points` size.
    static func crop(_ i: CGImage, _ r: CGRect, points: CGSize) -> CGImage {
        let k = CGFloat(i.width) / points.width, r = r.intersection(CGRect(origin: .zero, size: points))
        return i.cropping(to: CGRect(x: r.minX * k, y: (points.height - r.maxY) * k, width: r.width * k, height: r.height * k).integral) ?? i
    }

    /// Contact sheet: frames in reading order, a label bar over each, on a dark neutral background.
    static func strip(_ frames: [(CGImage, String)], columns: Int, tile: Int) -> CGImage {
        let gap = 10, bar = 34, th = tile * frames[0].0.height / frames[0].0.width
        let rows = (frames.count + columns - 1) / columns
        let c = canvas(columns * (tile + gap) + gap, rows * (th + gap + bar) + gap)
        c.setFillColor(CGColor(srgbRed: 0.13, green: 0.12, blue: 0.15, alpha: 1))
        c.fill(CGRect(x: 0, y: 0, width: c.width, height: c.height))
        for (i, f) in frames.enumerated() {
            let x = gap + i % columns * (tile + gap), y = c.height - (i / columns + 1) * (th + gap + bar)
            c.draw(f.0, in: CGRect(x: x, y: y, width: tile, height: th))
            label(f.1, at: CGPoint(x: x + 4, y: y + th + 9), size: 20, in: c)
        }
        return c.makeImage()!
    }
}
