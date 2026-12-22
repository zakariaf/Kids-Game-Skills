// Seeded.swift - deterministic randomness, tiling noise and a CPU blur for a build-time art tool.
//
// Every layer, prop and texture gets its own generator seeded from its NAME, so adding a layer or
// reordering the bake changes nothing that was already approved. No SystemRandomNumberGenerator,
// no Date(), no generator shared between layers.
//
// Pure maths only (no CoreGraphics): everything here may run in parallel.
import CoreGraphics
import Foundation

/// SplitMix64. Small, fast, good enough for art, and identical on every machine.
struct RNG: RandomNumberGenerator {
    private var s: UInt64
    init(_ seed: UInt64) { s = seed &* 0x9E37_79B9_7F4A_7C15 &+ 0x1234_5678 }
    /// A generator for `name`, e.g. RNG(named: "hills/far").
    init(named name: String) { self.init(fnv1a(name)) }

    mutating func next() -> UInt64 {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    /// Uniform in a..<b, from the top 53 bits.
    mutating func f(_ a: CGFloat = 0, _ b: CGFloat = 1) -> CGFloat {
        a + (b - a) * CGFloat(next() >> 11) / CGFloat(1 << 53)
    }
    mutating func pick<T>(_ a: [T]) -> T { a[Int(next() % UInt64(a.count))] }
    mutating func chance(_ p: CGFloat) -> Bool { f() < p }
    /// A child generator for a sub-part ("tree/3/leaf"), so one part can change without moving the rest.
    func child(_ part: String) -> RNG { var copy = self; return RNG(copy.next() ^ fnv1a(part)) }
}

/// FNV-1a, 64 bit. Stable across runs and platforms (unlike `String.hashValue`, which is salted per process).
func fnv1a(_ s: String) -> UInt64 {
    s.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
}

/// Integer hash to 0...1. Same inputs, same value, on any thread.
@inline(__always) func hash2(_ x: Int32, _ y: Int32, _ seed: Int32) -> Float {
    var h = UInt32(bitPattern: x &* 374_761_393 &+ y &* 668_265_263 &+ seed &* 1_274_126_177)
    h = (h ^ (h >> 13)) &* 1_274_126_177
    h ^= h >> 16
    return Float(h & 0xFF_FFFF) / Float(0xFF_FFFF)
}

/// Value noise. With `period > 0` the lattice wraps, so a tile made from it repeats without a seam.
@inline(__always) func vnoise(_ x: Float, _ y: Float, _ seed: Int32, period: Int32 = 0) -> Float {
    let fx = floorf(x), fy = floorf(y)
    var x0 = Int32(fx), y0 = Int32(fy), x1 = x0 &+ 1, y1 = y0 &+ 1
    let tx = x - fx, ty = y - fy
    let ux = tx * tx * (3 - 2 * tx), uy = ty * ty * (3 - 2 * ty)
    if period > 0 {
        func w(_ v: Int32) -> Int32 { ((v % period) + period) % period }
        x0 = w(x0); x1 = w(x1); y0 = w(y0); y1 = w(y1)
    }
    let a = hash2(x0, y0, seed), b = hash2(x1, y0, seed), c = hash2(x0, y1, seed), d = hash2(x1, y1, seed)
    return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy
}

/// Fractal value noise on a tile of `n` px that repeats: every octave's period divides the tile.
func tilingFBM(_ x: Int, _ y: Int, n: Int, baseCells: Int32, octaves: Int, seed: Int32) -> Float {
    var sum: Float = 0, amp: Float = 0.5, cells = baseCells
    for o in 0..<octaves {
        let k = Float(cells) / Float(n)
        sum += amp * vnoise(Float(x) * k, Float(y) * k, seed &+ Int32(o), period: cells)
        amp *= 0.5; cells *= 2
    }
    return sum
}

func smoothstep(_ a: Float, _ b: Float, _ x: Float) -> Float {
    let t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)
}

/// Rows of pure maths in parallel. Never call CoreGraphics drawing from inside `body`.
/// Tools build in Swift 5 mode (game-engine-architecture/templates/ToolsPackage.swift). For Swift 6, make `body`
/// `@Sendable` and wrap the captured buffer pointers in an `@unchecked Sendable` struct.
func parallelRows(_ n: Int, _ body: (Int) -> Void) {
    DispatchQueue.concurrentPerform(iterations: n, execute: body)
}

/// Three box-blur passes (close to a Gaussian), linear time per pass, edges clamped so borders do not darken.
func boxBlur3(_ src: [Float], _ w: Int, _ h: Int, radius: Int) -> [Float] {
    let r = max(1, radius), d = Float(2 * r + 1)
    var a = src, b = [Float](repeating: 0, count: w * h)
    for _ in 0..<3 {
        a.withUnsafeBufferPointer { ap in b.withUnsafeMutableBufferPointer { bp in
            let A = ap.baseAddress!, B = bp.baseAddress!
            parallelRows(h) { y in
                let o = y * w; var s: Float = 0
                for x in -r...r { s += A[o + min(max(x, 0), w - 1)] }
                for x in 0..<w { B[o + x] = s / d; s += A[o + min(x + r + 1, w - 1)] - A[o + max(x - r, 0)] }
            }
        } }
        b.withUnsafeBufferPointer { bp in a.withUnsafeMutableBufferPointer { ap in
            let A = ap.baseAddress!, B = bp.baseAddress!
            parallelRows(w) { x in
                var s: Float = 0
                for y in -r...r { s += B[min(max(y, 0), h - 1) * w + x] }
                for y in 0..<h { A[y * w + x] = s / d; s += B[min(y + r + 1, h - 1) * w + x] - B[max(y - r, 0) * w + x] }
            }
        } }
    }
    return a
}

/// Two bakes of the same art are compared with a tolerance, never bit for bit:
/// CoreGraphics anti-aliasing can differ by a few levels between runs on large canvases.
func sameWithin(_ a: [UInt8], _ b: [UInt8], levels: Int = 3, maxDifferentFraction: Double = 0.0005) -> Bool {
    guard a.count == b.count else { return false }
    var off = 0
    for i in a.indices where abs(Int(a[i]) - Int(b[i])) > 0 {
        if abs(Int(a[i]) - Int(b[i])) > levels { return false }
        off += 1
    }
    return Double(off) / Double(max(a.count, 1)) <= maxDifferentFraction
}
