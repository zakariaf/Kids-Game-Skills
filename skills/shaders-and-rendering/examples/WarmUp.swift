// WarmUp.swift - compile every shader and make vertex room on a still first frame (SpriteKit).
//
// Two jobs, both done before anything moves:
//
// 1. Compile. SpriteKit compiles a shader the first time a sprite draws with it. In the worked example the first-ever
//    compile blocked the main thread for 200-415 ms on a Mac (later launches about 1 ms). Drawn in the middle of play that
//    is a visible hitch. So every shader instance draws once on a still first page, on a tiny, nearly invisible sprite.
//    Alpha 0.01, not 0: a node at alpha 0 is not drawn, so it would warm nothing.
//
// 2. Vertex room. SpriteKit keeps every shader attribute in a buffer with a place for each vertex of the frame, and the
//    buffer doubles when a frame has more vertices than it has room for. If the GPU is still reading the buffer at that
//    moment, SpriteKit writes past its end: a crash in the middle of play, on the busiest frame. On the first frame nothing
//    is being read, so drawing one mesh with more vertices than any later frame will have makes all the room up front.
//    The room belongs to each shader instance, which is why the instances must be these very objects, not copies, and why
//    instances made later (outside a pool) have none.
//
// Measured on macOS in the worked example by watching the buffers: a sprite takes one place, a warp one per grid cell
// (whatever its subdivision, though a single warp needs all its subdivided cells at once). A 40 x 40 grid at subdivision 1
// gave 1,600 places by cells, 6,400 counted fine; the fullest frame seen took about 770 by cells and 2,820 fine (counting
// subdivided cells and parts that do not show). The room cost about 16 MB. Rule: room at least twice the fullest frame,
// both ways (`room`), proven by a test (ShaderProbeTests.swift).
//
// Device-only caveat: these counts were watched on a Mac. Check the fullest-frame test on a device build too.

import SpriteKit

@MainActor final class WarmUp {
    /// Grid size of the warm mesh. Room = grid * grid places. Raise it when the fullest-frame test fails.
    static let grid = 40
    static let subdivision = 1
    /// Places the warm mesh makes, counted by cells and fine (each cell split 4^subdivision ways), as `places(in:)` counts.
    static var room: (cells: Int, fine: Int) { (grid * grid, (grid * grid) << (2 * subdivision)) }
    /// Frames the page stays still. Three gave every shader its first draw in the worked example.
    static let stillFrames = 3

    private var probes: [SKNode] = []
    private var framesLeft = 0
    var isWarm: Bool { probes.isEmpty }

    /// Adds the mesh and one probe per shader to `scene`. `texture`: any small texture the game already has.
    func start(in scene: SKScene, shaders: [SKShader], texture: SKTexture) {
        guard probes.isEmpty else { return }
        let n = Self.grid
        let grid = (0...n).flatMap { y in (0...n).map { x in SIMD2(Float(x), Float(y)) / Float(n) } }
        let mesh = SKSpriteNode(texture: texture, size: CGSize(width: 2, height: 2))
        // SpriteKit skips a grid that moves nothing, so the destination is shrunk a little.
        mesh.warpGeometry = SKWarpGeometryGrid(columns: n, rows: n, sourcePositions: grid, destinationPositions: grid.map { $0 * 0.9 })
        mesh.subdivisionLevels = Self.subdivision
        mesh.alpha = 0.01
        mesh.zPosition = -10_000          // drawn before the probes and everything else
        mesh.position = CGPoint(x: 1, y: 4)
        scene.addChild(mesh)
        probes.append(mesh)
        for (i, s) in shaders.enumerated() {
            let p = SKSpriteNode(texture: texture, size: CGSize(width: 2, height: 2))
            p.shader = s
            p.alpha = 0.01
            p.zPosition = -9_999
            p.position = CGPoint(x: 4 + CGFloat(i) * 3, y: 4)
            scene.addChild(p)
            probes.append(p)
        }
        framesLeft = Self.stillFrames
    }

    /// Call first thing in `update(_:)`. Returns true while the page must stay still: the caller returns early.
    func holdFrame() -> Bool {
        guard !probes.isEmpty else { return false }
        framesLeft -= 1
        if framesLeft <= 0 { probes.forEach { $0.removeFromParent() }; probes = [] }
        return true
    }

    /// Vertex places a frame would need, counted the way SpriteKit counts today (`cells`) and the way it might if
    /// subdivision counted (`fine`). Used by the fullest-frame test.
    static func places(in node: SKNode) -> (cells: Int, fine: Int) {
        guard !node.isHidden, node.alpha > 0 else { return (0, 0) }
        var q = (cells: 0, fine: 0)
        if let s = node as? SKSpriteNode {
            if let g = s.warpGeometry as? SKWarpGeometryGrid {
                let k = g.numberOfColumns * g.numberOfRows
                q = (k, k << (2 * s.subdivisionLevels))
            } else {
                q = (1, 1)
            }
        }
        for c in node.children { let r = places(in: c); q = (q.cells + r.cells, q.fine + r.fine) }
        return q
    }
}

// In the scene:
//
//   let warm = WarmUp()
//   var allShaders: [SKShader] { ramp.all + face.all + stagePool.all + seamPool.all + [fadeShader] }  // every instance the game draws with
//
//   override func didMove(to view: SKView) {
//       warm.start(in: self, shaders: allShaders, texture: dotTexture)
//   }
//   override func update(_ t: TimeInterval) {
//       if warm.holdFrame() { return }          // the still page: nothing moves until every shader is ready
//       ...
//   }
//
// The opening of the game waits for `warm.isWarm` (show something calm and static meanwhile; a still page is fine).
