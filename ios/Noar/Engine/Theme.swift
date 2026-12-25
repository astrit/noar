import SceneKit

enum PyramidKind: String, Codable { case step, bent, great, khafre, unas, nubian, home, custom }

/// The look of one place on the journey
struct Theme {
    var sky: String
    var sun: V3, sunDir: V3, sunPower: CGFloat, env: CGFloat
    var fog: V3
    var sandTint: V3 = .one
    var wall: String, glyph: String, floor: String, ceiling: String
    var trim: V3
    var inside: V3            // colour of the air inside
    var fire: (V3, V3) = (hex(0xffd873), hex(0xff5a14))
    var kind: PyramidKind
    var guardian: String
    var river = true
    var night = false
    var pyramidTex: String

    static let all: [Theme] = [
        Theme(sky: "sky_saqqara", sun: hex(0xffedc4), sunDir: V3(-0.55, 0.75, 0.55), sunPower: 1500, env: 1.15, fog: hex(0xf7dcae), wall: "wall_sand", glyph: "wall_blue", floor: "floor_stone", ceiling: "wall_sand", trim: hex(0x27b7ab), inside: hex(0x1c3a44), kind: .step, guardian: "statue_king_lo", pyramidTex: "wall_sand"),
        Theme(sky: "sky_dahshur", sun: hex(0xffc890), sunDir: V3(0.6, 0.5, 0.6), sunPower: 1400, env: 1.1, fog: hex(0xf2b890), sandTint: hex(0xffe4d2), wall: "wall_sand", glyph: "glyph_sand", floor: "floor_stone", ceiling: "wall_sand", trim: hex(0xb8341f), inside: hex(0x43263a), kind: .bent, guardian: "anubis_lo", river: false, pyramidTex: "wall_lime"),
        Theme(sky: "sky_giza", sun: hex(0xfff6e0), sunDir: V3(-0.5, 0.9, 0.5), sunPower: 1550, env: 1.2, fog: hex(0xf0e4c8), wall: "wall_granite", glyph: "glyph_sand", floor: "floor_dark", ceiling: "wall_granite", trim: hex(0xf2b531), inside: hex(0x3a2020), kind: .great, guardian: "anubis_lo", pyramidTex: "wall_sand"),
        Theme(sky: "sky_sphinx", sun: hex(0xffd694), sunDir: V3(0.65, 0.55, 0.5), sunPower: 1500, env: 1.1, fog: hex(0xfbc67c), wall: "wall_lime", glyph: "glyph_sand", floor: "floor_stone", ceiling: "wall_lime", trim: hex(0x1f4fb5), inside: hex(0x3a2c4a), kind: .khafre, guardian: "statue_king_lo", pyramidTex: "wall_sand"),
        Theme(sky: "sky_night", sun: hex(0xb8c8ff), sunDir: V3(-0.5, 0.75, 0.55), sunPower: 800, env: 1.0, fog: hex(0x4a4a86), sandTint: hex(0xc8c4e8), wall: "wall_lime", glyph: "glyph_white", floor: "floor_stone", ceiling: "ceiling_stars", trim: hex(0x1c8fa0), inside: hex(0x18285c), fire: (hex(0xb8ffe8), hex(0x18a8c8)), kind: .unas, guardian: "anubis_lo", night: true, pyramidTex: "wall_lime"),
        Theme(sky: "sky_meroe", sun: hex(0xffdcb0), sunDir: V3(0.55, 0.65, 0.6), sunPower: 1500, env: 1.1, fog: hex(0xf6a870), sandTint: hex(0xffc49a), wall: "wall_red", glyph: "glyph_red", floor: "floor_stone", ceiling: "wall_red", trim: hex(0x27b7ab), inside: hex(0x4a1e1c), kind: .nubian, guardian: "lion_lo", pyramidTex: "wall_red"),
        Theme(sky: "sky_home", sun: hex(0xfff4dc), sunDir: V3(-0.5, 0.8, 0.55), sunPower: 1450, env: 1.15, fog: hex(0xd4e8ee), wall: "wall_lime", glyph: "glyph_sand", floor: "floor_stone", ceiling: "wall_lime", trim: hex(0xe4282a), inside: hex(0x3a2c4a), kind: .home, guardian: "hay", river: false, pyramidTex: "wall_lime"),
    ]
}

/// Sun, ambient, fog and sky for a scene; blends between outdoors and inside
final class Lighting {
    let sun = SCNNode(), ambient = SCNNode(), fill = SCNNode()
    var torches: [SCNNode] = []
    let theme: Theme
    unowned let scene: SCNScene
    private(set) var indoor: Float = -1
    private var sky: Float = 0
    init(_ scene: SCNScene, _ t: Theme) {
        self.scene = scene; theme = t
        scene.background.contents = Mats.image(t.sky); scene.lightingEnvironment.contents = Mats.image(t.sky)
        let s = SCNLight(); s.type = .directional; s.castsShadow = true; s.shadowMapSize = CGSize(width: 2048, height: 2048); s.shadowSampleCount = 8; s.shadowRadius = 2.5
        s.orthographicScale = 15; s.zNear = 1; s.zFar = 90; s.shadowMode = .forward; s.shadowBias = 6; s.shadowColor = UIColor(white: 0, alpha: 0.62)
        sun.light = s
        let a = SCNLight(); a.type = .ambient; ambient.light = a
        let f = SCNLight(); f.type = .omni; f.attenuationStartDistance = 1; f.attenuationEndDistance = 11; f.color = hex(0xffd2a0).ui; fill.light = f
        for _ in 0..<2 { let l = SCNLight(); l.type = .omni; l.color = lerp(t.fire.1, t.fire.0, 0.6).ui; l.attenuationStartDistance = 0.5; l.attenuationEndDistance = 13; let n = SCNNode(); n.light = l; torches.append(n); scene.rootNode.addChildNode(n) }
        scene.rootNode.add(sun, ambient, fill); set(indoor: 0)
    }
    func set(indoor k: Float) {
        guard abs(k - indoor) > 0.002 else { return }; indoor = k
        let t = theme, c = CGFloat(k)
        sun.light!.color = lerp(t.sun, lerp(hex(0xffe6c0), t.inside * 2, 0.25), k).ui
        sun.light!.intensity = t.sunPower * (1 - c) + 480 * c
        scene.lightingEnvironment.intensity = t.env * (1 - c) + 0.45 * c
        ambient.light!.color = lerp(t.fog, lerp(t.inside, V3(1, 0.85, 0.7), 0.45), k).ui; ambient.light!.intensity = 90 * (1 - c) + 400 * c
        fill.light!.intensity = 34 * c
        for l in torches { l.light!.intensity = 320 * c }
        scene.fogColor = lerp(t.fog, t.inside, k).ui
        scene.fogStartDistance = CGFloat(lerp(70, 16, k)); scene.fogEndDistance = CGFloat(lerp(400, 88, k)); scene.fogDensityExponent = 1.3
    }
    func follow(_ p: V3, _ time: Float, yaw: Float = 0) {
        if yaw != sky { sky = yaw; let m = SCNMatrix4MakeTranslation(yaw / (2 * .pi), 0, 0); scene.background.contentsTransform = m; scene.background.wrapS = .repeat; scene.lightingEnvironment.contentsTransform = m; scene.lightingEnvironment.wrapS = .repeat }
        let out = simd_quatf(angle: yaw, axis: V3(0, 1, 0)).act(theme.sunDir), d = simd_normalize(lerp(V3(out.x, out.y, max(out.z, 0.25)), V3(-0.25, 1, 0.45), indoor))
        sun.simdPosition = p + V3(0, 0, -7) + d * 40; sun.aim(p + V3(0, 0, -7))
        fill.simdPosition = p + V3(0, 2.6, 2.2)
        for (i, l) in torches.enumerated() where indoor > 0.1 { l.light!.intensity = CGFloat(indoor) * CGFloat(120 + 22 * sin(time * 11 + Float(i) * 2) + 24 * sin(time * 17.3 + Float(i))) }
    }
}

func makeCamera(fov: CGFloat = 62) -> SCNNode {
    let c = SCNCamera(); c.fieldOfView = fov; c.projectionDirection = .vertical; c.zNear = 0.1; c.zFar = 700
    c.wantsHDR = true; c.wantsExposureAdaptation = false; c.exposureOffset = 0.12
    c.bloomIntensity = 0.55; c.bloomThreshold = 0.92; c.bloomBlurRadius = 14
    c.saturation = 1.16; c.contrast = 0.06; c.vignettingIntensity = 0.45; c.vignettingPower = 0.7
    let n = SCNNode(); n.camera = c; return n
}
