// FaceShader.swift - eyes, mouths and limbs drawn analytically on a quad: zero texture reads.
//
// Everything animates by changing a few floats in per-sprite attributes: no sprite swaps, no texture per expression,
// one shader for every critter in the crowd. Edges are anti-aliased with `fwidth`, which SpriteKit supports
// (`dFdx` does not compile there). Shapes here are deliberately plain; a game draws its own face vocabulary
// (see art-direction for the face list and motion-and-character-life for the pose that drives these numbers).

import SpriteKit
import simd

@MainActor final class FaceShaders {
    let eye: SKShader
    let mouth: SKShader
    let limb: SKShader
    var all: [SKShader] { [eye, mouth, limb] }

    init(light: SKUniform, key: SKUniform, bounce: SKUniform, style: SKUniform) {
        eye = SKShader(source: Self.eyeSource)
        eye.attributes = ["a_eye", "a_skin", "a_ink"].map { SKAttribute(name: $0, type: .vectorFloat4) }
        mouth = SKShader(source: Self.mouthSource)
        mouth.attributes = ["a_mouth", "a_ink", "a_inner"].map { SKAttribute(name: $0, type: .vectorFloat4) }
        // The limb shares the ramp material, and the very same light uniforms as the body, so they always agree.
        limb = SKShader(source: ShaderLib.ramp + Self.limbSource, uniforms: [light, key, bounce, style])
        limb.attributes = ["a_deep", "a_base", "a_lite", "a_rot", "a_limb"].map { SKAttribute(name: $0, type: .vectorFloat4) }
    }

    /// a_eye: look x, look y (-1...1), lid (0 open ... 1 shut), pupil size (about 1).
    /// a_skin: lid colour. a_ink: pupil and lid line colour.
    static let eyeSource = """
    void main() {
        vec2 q = v_tex_coord * 2.0 - 1.0;
        float px = max(fwidth(q.x), 0.0001);
        float ball = 1.0 - smoothstep(0.92 - px, 0.92 + px, length(q));
        if (ball < 0.004) {
            gl_FragColor = vec4(0.0);
        } else {
            vec2 look = a_eye.xy * 0.30;
            float pr = 0.42 * a_eye.w;
            float pupil = 1.0 - smoothstep(pr - px, pr + px, length(q - look));
            vec3 c = mix(vec3(0.97, 0.96, 0.93), a_ink.rgb, pupil);
            // The white is a ball: a little shade towards its lower edge.
            c *= mix(1.0, 0.86, smoothstep(0.3, 0.95, length(q - vec2(-0.1, 0.15))));
            float glint = 1.0 - smoothstep(0.11 - px, 0.11 + px, length(q - look * 0.7 - vec2(-0.14, 0.16)));
            c = mix(c, vec3(1.0), glint);
            float lidY = mix(1.0, -1.0, a_eye.z);
            float lid = smoothstep(lidY - px, lidY + px, q.y);
            c = mix(c, a_skin.rgb, lid);
            float line = (1.0 - smoothstep(0.04, 0.04 + 1.5 * px, abs(q.y - lidY))) * step(0.02, a_eye.z);
            c = mix(c, a_ink.rgb, line);
            gl_FragColor = vec4(c, 1.0) * ball * v_color_mix.a;
        }
    }
    """

    /// a_mouth: open (0...1), smile (-1 frown ... 1 smile), half width of the line, unused.
    /// a_ink: line colour. a_inner: colour inside an open mouth.
    /// The line's width is measured vertically, which is close enough for shallow curves; a steep mouth needs a true distance.
    static let mouthSource = """
    void main() {
        vec2 q = (v_tex_coord * 2.0 - 1.0) * 1.2;
        float px = max(fwidth(q.x), 0.0001);
        float x2 = min(q.x * q.x, 1.0);
        float lip = a_mouth.y * 0.45 * (x2 - 1.0) + 0.2;
        float jaw = lip - a_mouth.x * 0.9 * sqrt(1.0 - x2);
        float ends = 1.0 - smoothstep(1.0 - px, 1.0 + px, abs(q.x));
        float w = a_mouth.z;
        float onLip = 1.0 - smoothstep(w - px, w + px, abs(q.y - lip));
        float inside = smoothstep(-px, px, lip - q.y) * smoothstep(-px, px, q.y - jaw) * step(0.02, a_mouth.x);
        vec3 c = mix(a_ink.rgb, a_inner.rgb, inside * (1.0 - onLip));
        float a = max(onLip, inside) * ends;
        gl_FragColor = vec4(c, 1.0) * a * v_color_mix.a;
    }
    """

    /// A tapered, bendable limb: a capsule from the top centre of the quad to a foot that swings sideways.
    /// a_limb: root radius, tip radius, bend (-1...1), unused. Radii in half-widths of the quad.
    /// a_deep/a_base/a_lite/a_rot as in RampShader: the limb is lit like the body.
    static let limbSource = """
    void main() {
        vec2 p = v_tex_coord * 2.0 - 1.0;
        vec2 a = vec2(0.0, 0.80), b = vec2(a_limb.z * 0.5, -0.80);
        vec2 pa = p - a, ba = b - a;
        float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
        vec2 d = pa - ba * h;
        float r = mix(a_limb.x, a_limb.y, h);
        float dist = length(d) - r;
        float fw = max(fwidth(dist), 0.0005);
        float cov = 1.0 - smoothstep(-fw, fw, dist);
        if (cov < 0.004) {
            gl_FragColor = vec4(0.0);
        } else {
            // A tube: the normal leans across the limb.
            vec2 nxy = d / max(r, 0.001);
            nxy *= min(1.0, 0.98 / max(length(nxy), 0.001));
            nxy.x *= a_rot.z;
            nxy = vec2(nxy.x * a_rot.x - nxy.y * a_rot.y, nxy.x * a_rot.y + nxy.y * a_rot.x);
            vec3 n = vec3(nxy, sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
            vec3 col = rampMaterial(a_deep.rgb, a_base.rgb, a_lite.rgb, n, p, a_rot.w, u_light, u_key, u_bounce, u_style);
            gl_FragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * cov * v_color_mix.a;
        }
    }
    """
}

/// What a face shows, in the numbers the shaders read. A motion layer (one owner per body) writes it each frame.
struct FacePose {
    var look = SIMD2<Float>(0, 0)
    var lid: Float = 0          // a blink runs 0 -> 1 -> 0 in about a tenth of a second
    var pupil: Float = 1
    var open: Float = 0
    var smile: Float = 0.6
}

extension SKSpriteNode {
    func setEye(_ p: FacePose, skin: SIMD3<Float>, ink: SIMD3<Float>) {
        setValue(SKAttributeValue(vectorFloat4: SIMD4(p.look.x, p.look.y, p.lid, p.pupil)), forAttribute: "a_eye")
        setValue(SKAttributeValue(vectorFloat4: SIMD4(skin, 1)), forAttribute: "a_skin")
        setValue(SKAttributeValue(vectorFloat4: SIMD4(ink, 1)), forAttribute: "a_ink")
    }
    func setMouth(_ p: FacePose, line: Float = 0.08, ink: SIMD3<Float>, inner: SIMD3<Float>) {
        setValue(SKAttributeValue(vectorFloat4: SIMD4(p.open, p.smile, line, 0)), forAttribute: "a_mouth")
        setValue(SKAttributeValue(vectorFloat4: SIMD4(ink, 1)), forAttribute: "a_ink")
        setValue(SKAttributeValue(vectorFloat4: SIMD4(inner, 1)), forAttribute: "a_inner")
    }
    /// Call after `setRamp` (RampShader.swift), which sets the pigment and a_rot.
    func setLimb(root: Float = 0.30, tip: Float = 0.18, bend: Float) {
        setValue(SKAttributeValue(vectorFloat4: SIMD4(root, tip, bend, 0)), forAttribute: "a_limb")
    }
}
