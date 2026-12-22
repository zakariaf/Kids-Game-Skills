// ShaderProbeTests.swift - prove every shader compiles, draws the right colour, and was warmed up (Swift Testing).
//
// Why these tests exist: in SpriteKit a shader that fails to compile says nothing. The sprite is drawn plain white,
// or as if it had no shader. No log line, no crash. A typo in a GLSL string ships unless a test looks at pixels.
//
// The probe renders a striped sprite offscreen with each shader and calls the result dead when it is all white or
// identical to the render with no shader. The negative control comes first: a deliberately broken shader must be
// judged dead, or the probe itself has stopped working and every other check would pass vacuously.
//
// Adapt: `makeGame()` stands for however your tests build the real scene; `allShaders` for the scene's list of
// every shader instance (the same list the warm-up uses). The play-driven tests need a simulated-time harness
// (see game-engine-architecture); they are sketched against a tiny protocol here.

import CoreGraphics
import Foundation
import Metal
import SpriteKit
import Testing

/// Draws a scene without a window: SKRenderer into a Metal texture, on a clock you own. BGRA, top row first.
@MainActor final class Offscreen {
    private let device = MTLCreateSystemDefaultDevice()!
    private lazy var queue = device.makeCommandQueue()!

    func pixels(_ scene: SKScene, frames: Int = 2, time: Double = 1) -> (px: [UInt8], w: Int, h: Int) {
        let w = Int(scene.size.width), h = Int(scene.size.height)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        let target = device.makeTexture(descriptor: d)!
        let r = SKRenderer(device: device)
        r.scene = scene
        for i in 0..<frames {
            r.update(atTime: time + Double(i) / 60)
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = target
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            // SKRenderer does not draw the scene's own background colour: clear to it yourself (premultiplied).
            pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
            let cb = queue.makeCommandBuffer()!
            r.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: cb, renderPassDescriptor: pass)
            cb.commit()
            cb.waitUntilCompleted()
        }
        var px = [UInt8](repeating: 0, count: w * h * 4)
        target.getBytes(&px, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        return (px, w, h)
    }
}

@MainActor enum Probe {
    /// A 64 x 64 striped sprite drawn with `shader`, attributes set by `prepare`.
    static func draw(_ shader: SKShader?, texture: SKTexture? = nil, prepare: (SKSpriteNode) -> Void = { _ in }) -> [UInt8] {
        let scene = SKScene(size: CGSize(width: 64, height: 64))
        scene.backgroundColor = .black
        let stripes = (0..<64).flatMap { i -> [UInt8] in i % 8 < 4 ? [200, 90, 30, 255] : [40, 120, 210, 255] }
        let tex = texture ?? SKTexture(data: Data(stripes), size: CGSize(width: 8, height: 8))
        let n = SKSpriteNode(texture: tex, size: CGSize(width: 64, height: 64))
        n.position = CGPoint(x: 32, y: 32)
        n.shader = shader
        prepare(n)
        scene.addChild(n)
        return Offscreen().pixels(scene).px
    }

    static func isDead(_ px: [UInt8], bare: [UInt8]) -> Bool { px == bare || px.allSatisfy { $0 == 255 } }

    /// Mean colour (r, g, b in 0...1) of a centred square, `half` pixels each way, of a 64 x 64 BGRA render.
    static func meanCentre(_ px: [UInt8], half: Int = 3) -> SIMD3<Double> {
        var sum = SIMD3<Double>.zero, n = 0.0
        for y in (32 - half)..<(32 + half) { for x in (32 - half)..<(32 + half) {
            let i = (y * 64 + x) * 4
            sum += SIMD3(Double(px[i + 2]), Double(px[i + 1]), Double(px[i])) / 255
            n += 1
        } }
        return sum / n
    }
}

@MainActor @Suite struct ShaderProbeTests {
    /// Every shader compiles. Negative control first.
    @Test func everyShaderCompiles() {
        let bare = Probe.draw(nil)
        let broken = Probe.draw(SKShader(source: "void main() { this does not compile }"))
        #expect(Probe.isDead(broken, bare: bare), "the probe itself no longer works")

        let ramp = RampShaders(style: .clay)
        let face = FaceShaders(light: SKUniform(name: "u_light", vectorFloat3: SIMD3(-0.4, 0.7, 0.6)),
                               key: SKUniform(name: "u_key", vectorFloat3: SIMD3(1, 1, 1)),
                               bounce: SKUniform(name: "u_bounce", vectorFloat3: .zero),
                               style: SKUniform(name: "u_style", vectorFloat4: RampStyle.clay.packed))
        let all = ramp.all + face.all          // in a game: scene.allShaders, the warm-up's list
        #expect(all.count >= 5)
        for (i, s) in all.enumerated() {
            let px = Probe.draw(s) { n in
                // Attributes left unset read as zero: a ramp of black on black would look dead. Give every probe real values.
                n.setRamp(.moss, pixelsWide: 64)
                n.setEye(FacePose(), skin: Ramp.moss.base, ink: SIMD3(0.1, 0.1, 0.2))
                n.setMouth(FacePose(open: 0.5), ink: SIMD3(0.1, 0.1, 0.2), inner: SIMD3(0.6, 0.2, 0.3))
                n.setLimb(bend: 0.3)
            }
            #expect(!Probe.isDead(px, bare: bare), "shader \(i): \(s.source?.prefix(200) ?? "")")
        }
    }

    /// A pixel that faces the camera shows the ramp's base colour, whatever the light direction.
    /// The test types the expected colour itself: a check must not read the numbers it checks.
    @Test(arguments: [SIMD3<Float>(-0.4, 0.7, 0.6), SIMD3<Float>(0.6, 0.3, 0.75)])
    func aFacingPixelShowsBase(_ light: SIMD3<Float>) {
        let shaders = RampShaders(style: RampStyle(wrap: 0.5, gloss: 0, grain: 0, rim: 0))
        shaders.set(LiveLight(direction: light, key: SIMD3(1, 1, 1), bounce: .zero))
        // A flat normal map: 128, 128 in rg, full coverage.
        let flat: [UInt8] = (0..<(16 * 16 * 4)).map { [128, 128, 255, 255][$0 % 4] }
        let px = Probe.draw(shaders.mapped, texture: SKTexture(data: Data(flat), size: CGSize(width: 16, height: 16))) { n in
            n.setRamp(.berry, pixelsWide: 64)
        }
        let got = Probe.meanCentre(px), want = SIMD3<Double>(0xC8, 0x34, 0x6E) / 255   // berry base, typed again
        for k in 0..<3 { #expect(abs(got[k] - want[k]) < 0.03, "\(got) vs \(want)") }
    }
}

// MARK: play-driven checks (sketch: needs your simulated-time harness)

/// The least a test needs from the game for the two checks below.
@MainActor protocol WarmableGame {
    var scene: SKScene { get }
    var allShaders: [SKShader] { get }
    /// Advance the real scene on a made-up clock.
    func run(seconds: Double) async
}

@MainActor enum WarmChecks {
    /// The crash the warm-up prevents comes back when a frame needs more vertex places than the warm mesh made.
    /// Play the fullest moments the game has (biggest crowd, every overlay, a transition, a device turn in the middle)
    /// on every screen shape, count places every frame, and keep a factor of two.
    static func warmRoomCoversTheFullestFrame(_ g: WarmableGame, fullestMoments: [(String, (WarmableGame) async -> Void)]) async {
        var most = (cells: 0, fine: 0), at = ""
        for (name, act) in fullestMoments {
            await act(g)
            for _ in 0..<60 {
                await g.run(seconds: 1.0 / 60)
                let q = WarmUp.places(in: g.scene)
                if q.fine > most.fine { at = name }
                most = (max(most.cells, q.cells), max(most.fine, q.fine))
            }
        }
        let room = WarmUp.grid * WarmUp.grid
        #expect(most.cells * 2 <= room, "\(most.cells) of \(room) places, at \(at)")
        #expect(most.fine * 2 <= room << (2 * WarmUp.subdivision), "\(most.fine) of \(room << (2 * WarmUp.subdivision)), at \(at)")
    }

    /// Any sprite that draws with a shader the warm-up never saw is a hitch and a crash waiting to happen.
    /// Walk the node tree every 0.1 s through the opening, every transition (with a device turn) and every overlay.
    /// `script` plays those moments and calls `sample` often (every 0.1 s of game time is enough).
    static func everyShaderInPlayWasWarmedUp(_ g: WarmableGame, script: (WarmableGame, _ sample: () -> Void) async -> Void) async {
        let warm = Set(g.allShaders.map(ObjectIdentifier.init))
        var cold: Set<String> = []
        func look(_ n: SKNode) {
            if let s = (n as? SKSpriteNode)?.shader, !warm.contains(ObjectIdentifier(s)) {
                cold.insert(s.attributes.map(\.name).joined(separator: " "))
            }
            n.children.forEach(look)
        }
        for _ in 0..<50 { await g.run(seconds: 0.1); look(g.scene) }
        await script(g) { look(g.scene) }
        #expect(cold.isEmpty, "shaders drawn without warm-up: \(cold)")
    }
}
