// LayerBake.swift - lights an ordered stack of layers once, at build time.
//
// Every layer gets a height z. Each layer in FRONT of another throws a shadow on it whose offset and
// softness grow with the gap in z, and far casters fade. Lighting runs in linear light, then haze,
// a hue-keeping tone map and dither. This is what makes flat layers read as a deep scene, in any style.
//
// This file is a readable CPU version: pure maths runs in parallel, CoreGraphics drawing stays serial.
// The worked example ran the same maths as Metal compute kernels compiled at bake time with
// `device.makeLibrary(source:)`; their core is at the bottom as `layerKernelsSource` for a GPU port.
import CoreGraphics
import Foundation

struct LayerSpec {
    var name: String                 // also the seed: RNG(named: name)
    var z: CGFloat                   // height above the backdrop, design units
    var haze: CGFloat = 0            // 0...1 mixed toward the haze colour (far layers more)
    var grain: CGFloat = 1           // surface relief from a tiling noise
    var castsShadow = true
    /// The colour this surface takes in shadow, instead of a darker copy of itself (sky toward a blue, never beige).
    var shade: RGB? = nil
    var shadeAmount: CGFloat = 0.8
    var draw: (Canvas) -> Void
}

struct StageLight {
    var key = RGB(hex: 0xFFF1D6), keyPower: Float = 0.92
    var ambient = RGB(hex: 0xBFC9F2), ambientPower: Float = 0.34
    var haze = RGB(hex: 0xFFF0D8)
    /// Shadow shift per unit of height, y up. (0.5, -0.72): light from the upper left.
    var dir = CGPoint(x: 0.50, y: -0.72)
    var softness: CGFloat = 0.34     // crisp blur grows by this per px of gap
    var keyShadow: Float = 0.62      // how much key light a caster can take away
    var aoShadow: Float = 0.42       // how much ambient light a caster can take away
}

/// Returns one lit, premultiplied BGRA image per layer, same size as the canvas, in the input order.
func bakeStack(_ layers: [LayerSpec], width w: Int, height h: Int, u: CGFloat,
               light: StageLight, look: LookRecipe) -> [CGImage] {
    // 1. Draw, ONE LAYER AFTER THE OTHER. Drawn in parallel, CoreGraphics now and then took a wrong colour
    //    or dropped a strip of a soft shadow in the worked example.
    let canvases = layers.map { spec -> Canvas in
        let c = Canvas(width: w, height: h, u: u, look: look, name: spec.name); spec.draw(c); return c
    }
    let pixels: [[UInt8]] = canvases.map { c in
        let p = c.ctx.data!.assumingMemoryBound(to: UInt8.self)
        return (0..<h).flatMap { y in (0..<w * 4).map { p[y * c.ctx.bytesPerRow + $0] } }
    }
    // 2. Pure maths from here on: half-resolution coverage masks (shadows are soft anyway).
    let hw = w / 2, hh = h / 2
    let masks: [[Float]] = pixels.map { px in
        var m = [Float](repeating: 0, count: hw * hh)
        m.withUnsafeMutableBufferPointer { mp in
            let M = mp.baseAddress!
            parallelRows(hh) { y in for x in 0..<hw { M[y * hw + x] = Float(px[((y * 2) * w + x * 2) * 4 + 3]) / 255 } }
        }
        return m
    }
    func sample(_ m: [Float], _ x: Int, _ y: Int) -> Float { m[min(max(y, 0), hh - 1) * hw + min(max(x, 0), hw - 1)] }

    var out: [CGImage] = []
    for i in layers.indices {
        // 3. accumulate light left after every caster in front: key from a crisp mask, ambient from a soft one
        var keyLeft = [Float](repeating: 1, count: hw * hh), ambLeft = keyLeft
        for j in layers.indices where layers[j].castsShadow && layers[j].z > layers[i].z {
            let dz = (layers[j].z - layers[i].z) * u / 2                    // half-res px
            let near = Float(exp(-dz / (160 * u)))                          // far casters fade: the light is a big softbox
            let crisp = boxBlur3(masks[j], hw, hh, radius: Int((0.8 + dz * light.softness).rounded()))
            let soft = boxBlur3(masks[j], hw, hh, radius: Int((3 + dz * 0.75).rounded()))
            let ox = Int((light.dir.x * dz).rounded()), oy = Int((-light.dir.y * dz).rounded())   // rows run downwards
            let k = light.keyShadow * (0.22 + 0.78 * near), a = light.aoShadow * (0.15 + 0.85 * near)
            keyLeft.withUnsafeMutableBufferPointer { kp in ambLeft.withUnsafeMutableBufferPointer { ap in
                let K = kp.baseAddress!, A = ap.baseAddress!
                parallelRows(hh) { y in for x in 0..<hw {
                    K[y * hw + x] *= 1 - k * sample(crisp, x - ox, y - oy)
                    A[y * hw + x] *= 1 - a * sample(soft, x - ox / 4, y - oy / 4)
                } }
            } }
        }
        // 4. light the layer in LINEAR light; shade colour, haze, hue-keeping tone map, dither
        let s = layers[i], src = pixels[i], seed = Int32(truncatingIfNeeded: fnv1a(s.name) % 9973)
        let key = light.key.linear * light.keyPower, amb = light.ambient.linear * light.ambientPower
        let haze = light.haze.linear, shade = s.shade?.linear
        var dst = [UInt8](repeating: 0, count: w * h * 4)
        dst.withUnsafeMutableBufferPointer { dp in
            let D = dp.baseAddress!
            parallelRows(h) { y in for x in 0..<w {
                let o = (y * w + x) * 4, alpha = Float(src[o + 3]) / 255
                if alpha <= 0.002 { continue }
                let col = RGB(CGFloat(src[o + 2]) / 255 / CGFloat(alpha), CGFloat(src[o + 1]) / 255 / CGFloat(alpha),
                              CGFloat(src[o]) / 255 / CGFloat(alpha)).linear
                let relief = 1 + (tilingFBM(x, y, n: 1024, baseCells: 64, octaves: 3, seed: seed) - 0.5) * 0.12 * Float(s.grain)
                let kl = keyLeft[min(y / 2, hh - 1) * hw + min(x / 2, hw - 1)], al = ambLeft[min(y / 2, hh - 1) * hw + min(x / 2, hw - 1)]
                var c = col * (key * kl * relief + amb * al)
                if let sh = shade {                                           // shadow with its own colour
                    let open = col * (key * relief + amb)
                    let lost = min(max((1 - kl * (0.45 + 0.55 * al)) * 1.25, 0), 1)
                    c = c + ((open + (sh * relief - open) * lost) - c) * Float(s.shadeAmount)
                }
                c = c + (haze - c) * Float(s.haze)
                var srgb = RGB(linear: c)
                let peak = max(srgb.r, srgb.g, srgb.b)
                if peak > 1 { srgb = RGB(srgb.r / peak, srgb.g / peak, srgb.b / peak) }   // keep hue when over-exposed
                let dither = CGFloat(hash2(Int32(x), Int32(y), seed) - 0.5) * 1.6 / 255    // soft skies never band
                func byte(_ v: CGFloat) -> UInt8 { UInt8(min(max((v + dither) * CGFloat(alpha), 0), 1) * 255 + 0.5) }
                D[o] = byte(srgb.b); D[o + 1] = byte(srgb.g); D[o + 2] = byte(srgb.r); D[o + 3] = src[o + 3]
            } }
        }
        out.append(image(fromBGRA: dst, w, h))
    }
    return out
}

func image(fromBGRA px: [UInt8], _ w: Int, _ h: Int) -> CGImage {
    CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
            provider: CGDataProvider(data: Data(px) as CFData)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
}

/// GPU port (Metal Shading Language), compiled at bake time with `device.makeLibrary(source:options:)`.
/// Notes from the worked example: dispatch 16x16 threadgroups; pass small structs with `setBytes` and keep the
/// Swift struct layout IDENTICAL to the Metal one (SIMD4 alignment); MPSImageGaussianBlur needs `edgeMode = .clamp`;
/// intermediate textures `.private`, the final image `.shared` so it can be read back.
let layerKernelsSource = #"""
#include <metal_stdlib>
using namespace metal;
constexpr sampler S(filter::linear, address::clamp_to_edge);
struct Caster { float2 offset; float key; float ao; };
static float3 toLin(float3 c) { return select(pow((c + 0.055) / 1.055, 2.4), c / 12.92, c <= 0.04045); }
static float3 toS(float3 c) { c = max(c, 0.0); return select(1.055 * pow(c, 1 / 2.4) - 0.055, c * 12.92, c <= 0.0031308); }
static float h21(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

// r = key light left, g = ambient left; one dispatch per caster in front of the layer
kernel void shadowMul(texture2d<float> crisp [[texture(0)]], texture2d<float> soft [[texture(1)]],
                      texture2d<float> prev [[texture(2)]], texture2d<float, access::write> dst [[texture(3)]],
                      constant Caster &c [[buffer(0)]], uint2 g [[thread_position_in_grid]]) {
    float2 sz = float2(dst.get_width(), dst.get_height()), uv = (float2(g) + 0.5) / sz;
    float2 p = prev.read(g).rg;
    p.r *= 1 - c.key * crisp.sample(S, uv - c.offset / sz).r;
    p.g *= 1 - c.ao  * soft.sample(S, uv - c.offset * 0.25 / sz).r;
    dst.write(float4(p, 0, 0), g);
}
// the end of the lighting kernel: haze, hue-keeping tone map, dither, back to premultiplied
static float4 finish(float3 linearColour, float3 hazeLin, float haze, float2 p, float seed, float alpha) {
    float3 o = toS(mix(linearColour, hazeLin, haze));
    o = o / (1 + max(max(o.r, max(o.g, o.b)) - 1.0, 0.0));
    o += (h21(p * 0.731 + seed) - 0.5) / 255.0 * 1.6;
    return float4(saturate(o) * alpha, alpha);
}
"""#
