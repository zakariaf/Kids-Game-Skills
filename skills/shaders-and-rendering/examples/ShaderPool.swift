// ShaderPool.swift - a fixed pool of SKShader instances, made once and lent out.
//
// Why a pool at all: uniforms live on the SKShader object and are shared by every sprite that uses it. Two stages
// that need different uniform values (say, the stage you leave and the stage you enter, each with its own light)
// need two shader instances. Making a fresh instance during play is the trap: it compiles mid-play (a hitch) and
// it has no vertex-buffer room made for it by the warm-up (the crash explained in WarmUp.swift).
//
// So: make N instances at scene start, warm all of them, lend them out, and fail loudly in debug builds when
// the pool runs dry. Size N from the worst moment (a transition) and double it, because a node that has just
// left may still be drawn until the end of the frame.
//
// A borrower finds the uniforms as the last borrower left them: every borrower sets all the uniforms it reads.

import SpriteKit

@MainActor final class ShaderPool {
    /// Keeps the shader out of the pool for as long as somebody holds this object.
    final class Loan {
        let shader: SKShader
        fileprivate init(_ s: SKShader) { shader = s }
    }

    private let make: () -> SKShader
    private var slots: [(shader: SKShader, isTaken: () -> Bool)]

    /// Every instance, for the warm-up and for the probe test. These very objects, not copies.
    var all: [SKShader] { slots.map(\.shader) }

    init(count: Int, make: @escaping () -> SKShader) {
        self.make = make
        slots = (0..<count).map { _ in (make(), { false }) }
    }

    func lend() -> Loan {
        let i = slots.firstIndex { !$0.isTaken() }
        // A new instance would draw, but the warm-up made no room for it: the vertex-buffer crash can come back.
        if i == nil { assertionFailure("all \(slots.count) pooled shaders are out; raise the count and the warm-up covers it") }
        let loan = Loan(i.map { slots[$0].shader } ?? make())
        // Liveness by weak reference: when the borrower drops its Loan, the slot is free again. No explicit return call to forget.
        if let i { slots[i].isTaken = { [weak loan] in loan != nil } }
        return loan
    }
}

// Usage sketch: a Stage keeps its Loan as a stored property, so the slot frees itself when the Stage goes away.
//
//   final class Stage: SKNode {
//       private let lighting: ShaderPool.Loan
//       init(pool: ShaderPool, light: StageLight) {
//           lighting = pool.lend()
//           super.init()
//           // Set every uniform this stage reads: the last borrower left its own values behind.
//           lighting.shader.uniformNamed("u_warm")?.vectorFloat3Value = light.warm
//           lighting.shader.uniformNamed("u_cool")?.vectorFloat3Value = light.cool
//           for sheet in sheets { sheet.shader = lighting.shader }   // per-sheet differences go in attributes
//       }
//   }
//
//   // Scene start: sizes from the worst moment. Here a transition shows three stages at once, so 6, plus 2 for seams.
//   let stagePool = ShaderPool(count: 6, make: makeSheetShader)
//   let seamPool = ShaderPool(count: 2, make: makeSheetShader)
//   warmUp.shaders = rampShaders.all + faceShaders.all + stagePool.all + seamPool.all
