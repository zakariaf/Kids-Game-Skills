// RampShader.swift - a ramp material for live characters in SpriteKit.
//
// Pattern, not a look: the same shader serves a matte clay critter, a glossy vinyl toy and a fuzzy felt creature,
// because the style lives in three uniforms and the colours live in per-sprite attributes.
//
// What it shows:
// - shared GLSL text (`ShaderLib`) interpolated into several sources; helpers take arguments because
//   helper functions cannot see uniforms or attributes
// - a three-stop ramp (deep, base, lite) indexed by lighting, never a multiply of one colour
// - front-facing normalisation: a pixel that faces the camera shows exactly `base`, whatever the light
// - the normal turns with the sprite (`a_rot`), so the light stays where the sun is
// - analytic noise with octaves faded by on-screen size (no texture, so nothing has to repeat)
// - premultiplied output that respects `sprite.alpha`
// - one shader for a crowd: everything that differs between critters is an attribute
//
// Two shaders: `blob` draws a round body with an analytic dome normal (zero texture reads);
// `mapped` reads a baked normal map (one read) for bodies whose shape comes from code-made art.

import SpriteKit
import simd

/// GLSL ES subset that SpriteKit translates to Metal. It knows `fwidth` but not `dFdx`.
enum ShaderLib {
    /// Ramp, ramp place, hash noise. Pure functions: no uniforms, no attributes inside.
    static let ramp = """
    vec3 ramp3(vec3 deep, vec3 base, vec3 lite, float s) {
        return s < 0.5 ? mix(deep, base, smoothstep(0.0, 1.0, s * 2.0)) : mix(base, lite, (s - 0.5) * 2.0);
    }
    // Where on the ramp a pixel sits. Divided by the value a camera-facing pixel would get, so that pixel lands on 0.5 (base)
    // whatever the light direction; light only decides how far the turned-away and turned-towards parts move from base.
    float rampPlace(vec3 n, vec3 L, float w) {
        float wrap = clamp((dot(n, L) + w) / (1.0 + w), 0.0, 1.0);
        float face = max((L.z + w) / (1.0 + w), 0.05);
        return 0.5 * wrap * wrap / (face * face);
    }
    float hash21(vec2 p) {
        p = fract(p * vec2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return fract(p.x * p.y);
    }
    float vnoise(vec2 p) {
        vec2 i = floor(p), f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        float a = hash21(i), b = hash21(i + vec2(1.0, 0.0)), c = hash21(i + vec2(0.0, 1.0)), d = hash21(i + vec2(1.0, 1.0));
        return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
    }
    // Surface grain in -0.5..0.5. `px`: the sprite's width in screen pixels. An octave finer than about a pixel only flickers,
    // so each one fades in by on-screen size.
    float grain(vec2 p, float px) {
        float g = (vnoise(p * 6.0) - 0.5) * smoothstep(12.0, 40.0, px);
        g += (vnoise(p * 14.0 + 7.1) - 0.5) * 0.5 * smoothstep(40.0, 110.0, px);
        g += (vnoise(p * 31.0 + 3.7) - 0.5) * 0.25 * smoothstep(110.0, 260.0, px);
        return g;
    }
    // Shading shared by every ramp material. n: normal in screen space (z towards the viewer).
    // style: wrap, gloss, grain, rim. Returns display colour (sRGB, like the ramps).
    vec3 rampMaterial(vec3 deep, vec3 base, vec3 lite, vec3 n, vec2 p, float px, vec3 L, vec3 key, vec3 bounce, vec4 style) {
        float s = rampPlace(n, L, style.x) + style.z * grain(p, px);
        vec3 col = ramp3(deep, base, lite, clamp(s, 0.0, 1.0));
        // Light tints gently; it never decides the hue.
        float k = max(key.r, max(key.g, key.b));
        col *= mix(vec3(1.0), key / max(k, 0.001), 0.25);
        // Bounce from below on parts that turn down.
        col += bounce * max(-n.y, 0.0) * (1.0 - n.z) * 0.5;
        // A highlight that spreads and pales where the normal turns faster than the pixels follow.
        float fw = min(fwidth(n.x) + fwidth(n.y), 1.0);
        vec3 h = normalize(L + vec3(0.0, 0.0, 1.0));
        float spec = pow(max(dot(n, h), 0.0), mix(48.0, 10.0, fw)) / (1.0 + 12.0 * fw);
        col = mix(col, mix(vec3(1.0), lite, 0.2), clamp(spec * style.y, 0.0, 0.9));
        // Thin edges catch a little of the light colour.
        col = mix(col, lite, pow(1.0 - n.z, 3.0) * style.w);
        return col;
    }

    """
}

/// One style preset per look. Names are examples; a game defines its own from its art bible.
struct RampStyle {
    var wrap: Float, gloss: Float, grain: Float, rim: Float
    var packed: SIMD4<Float> { SIMD4(wrap, gloss, grain, rim) }

    static let clay = RampStyle(wrap: 0.55, gloss: 0.12, grain: 0.10, rim: 0.10)
    static let vinyl = RampStyle(wrap: 0.25, gloss: 0.85, grain: 0.00, rim: 0.25)
    static let felt = RampStyle(wrap: 0.80, gloss: 0.00, grain: 0.30, rim: 0.40)
}

/// A pigment: three hand-picked stops in display values (sRGB 0...1). The deep stop shifts hue, it is not a darker base.
struct Ramp {
    var deep: SIMD3<Float>, base: SIMD3<Float>, lite: SIMD3<Float>

    init(deep: UInt32, base: UInt32, lite: UInt32) {
        func c(_ x: UInt32) -> SIMD3<Float> { SIMD3(Float((x >> 16) & 255), Float((x >> 8) & 255), Float(x & 255)) / 255 }
        self.deep = c(deep); self.base = c(base); self.lite = c(lite)
    }
    // Example ramps, not a palette to reuse.
    static let berry = Ramp(deep: 0x6A1446, base: 0xC8346E, lite: 0xFF8FA8)
    static let moss = Ramp(deep: 0x1E5A3C, base: 0x5BA34A, lite: 0xC4E27A)
    static let dusk = Ramp(deep: 0x2B2A6E, base: 0x4F6FD0, lite: 0x9CD3F2)
}

/// The light of the current place: the same numbers the bake used (light is data, see code-made-art).
struct LiveLight {
    var direction: SIMD3<Float>     // towards the light; z towards the viewer
    var key: SIMD3<Float>           // colour times strength
    var bounce: SIMD3<Float>        // colour thrown up from the ground
}

/// Makes both ramp shaders once. Uniforms are shared by every sprite that uses the shader; attributes are per sprite.
@MainActor final class RampShaders {
    let blob: SKShader
    let mapped: SKShader
    var all: [SKShader] { [blob, mapped] }

    private let light = SKUniform(name: "u_light", vectorFloat3: SIMD3(-0.4, 0.7, 0.6))
    private let key = SKUniform(name: "u_key", vectorFloat3: SIMD3(1, 1, 1))
    private let bounce = SKUniform(name: "u_bounce", vectorFloat3: .zero)
    private let style = SKUniform(name: "u_style", vectorFloat4: RampStyle.clay.packed)

    init(style s: RampStyle) {
        let uniforms = [light, key, bounce, style]
        func make(_ source: String) -> SKShader {
            let sh = SKShader(source: ShaderLib.ramp + source, uniforms: uniforms)
            // Every attribute a vec4: four meaningful floats, simple to set, unused lanes cost nothing.
            sh.attributes = ["a_deep", "a_base", "a_lite", "a_rot"].map { SKAttribute(name: $0, type: .vectorFloat4) }
            return sh
        }
        blob = make(Self.blobSource)
        mapped = make(Self.mappedSource)
        style.vectorFloat4Value = s.packed
    }

    func set(_ l: LiveLight) {
        light.vectorFloat3Value = simd_normalize(l.direction)
        key.vectorFloat3Value = l.key
        bounce.vectorFloat3Value = l.bounce
    }

    /// a_rot: cos and sin of the sprite's turn, mirror (+1 or -1), width in screen pixels.
    /// a_deep.a: wobble of the outline (blob only).
    static let blobSource = """
    void main() {
        vec2 q = v_tex_coord * 2.0 - 1.0;
        float a = atan(q.y, q.x);
        float r = 0.86 + a_deep.a * (0.05 * sin(a * 3.0 + 1.3) + 0.03 * sin(a * 5.0 - 0.4));
        float d = length(q) / r;
        float fw = max(fwidth(d), 0.0005);
        float cov = 1.0 - smoothstep(1.0 - fw, 1.0 + fw, d);
        if (cov < 0.004) {
            gl_FragColor = vec4(0.0);
        } else {
            // A dome: the normal leans out towards the rim.
            vec2 nxy = q / r * 0.92;
            nxy *= min(1.0, 0.98 / max(length(nxy), 0.001));
            nxy.x *= a_rot.z;
            nxy = vec2(nxy.x * a_rot.x - nxy.y * a_rot.y, nxy.x * a_rot.y + nxy.y * a_rot.x);
            vec3 n = vec3(nxy, sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
            vec3 col = rampMaterial(a_deep.rgb, a_base.rgb, a_lite.rgb, n, q, a_rot.w, u_light, u_key, u_bounce, u_style);
            gl_FragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * cov * v_color_mix.a;
        }
    }
    """

    /// Texture: rg = normal x, y (128 = flat), a = coverage, baked at build time and shipped as an image.
    /// Image-backed textures (`SKTexture(cgImage:)`, PNG, HEIC) reach the shader premultiplied, so the normal is divided by alpha first.
    /// A texture made with `SKTexture(data:size:)` arrives as the raw bytes: drop the division for those.
    static let mappedSource = """
    void main() {
        vec4 m = texture2D(u_texture, v_tex_coord);
        if (m.a < 0.004) {
            gl_FragColor = vec4(0.0);
        } else {
            vec2 nxy = (m.rg / m.a) * 2.0 - 1.004;
            nxy.x *= a_rot.z;
            nxy = vec2(nxy.x * a_rot.x - nxy.y * a_rot.y, nxy.x * a_rot.y + nxy.y * a_rot.x);
            vec3 n = vec3(nxy, sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
            vec3 col = rampMaterial(a_deep.rgb, a_base.rgb, a_lite.rgb, n, v_tex_coord * 2.0, a_rot.w, u_light, u_key, u_bounce, u_style);
            gl_FragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * m.a * v_color_mix.a;
        }
    }
    """
}

extension SKSpriteNode {
    /// Gives this sprite its pigment and pose. Call when the colour changes and each frame the sprite turns or scales.
    func setRamp(_ r: Ramp, wobble: Float = 0.5, mirrored: Bool = false, pixelsWide: Float) {
        setValue(SKAttributeValue(vectorFloat4: SIMD4(r.deep, wobble)), forAttribute: "a_deep")
        setValue(SKAttributeValue(vectorFloat4: SIMD4(r.base, 0)), forAttribute: "a_base")
        setValue(SKAttributeValue(vectorFloat4: SIMD4(r.lite, 0)), forAttribute: "a_lite")
        let a = Float(zRotation)
        setValue(SKAttributeValue(vectorFloat4: SIMD4(cos(a), sin(a), mirrored ? -1 : 1, pixelsWide)), forAttribute: "a_rot")
    }
}

// Usage sketch:
//   let shaders = RampShaders(style: .felt)          // made once per scene, warmed up with everything else
//   shaders.set(LiveLight(direction: [-0.4, 0.7, 0.6], key: [1, 0.95, 0.85], bounce: [0.15, 0.2, 0.1]))
//   let critter = SKSpriteNode(color: .white, size: CGSize(width: 180, height: 180))
//   critter.shader = shaders.blob
//   critter.setRamp(.moss, pixelsWide: 180 * Float(view.contentScaleFactor))
