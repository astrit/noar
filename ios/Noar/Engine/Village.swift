import SceneKit

/// Kian, mum Dina and dad John
final class Family {
    let root = SCNNode(), people: [Noar]
    /// Facing +z. `gap` leaves room in the middle for Noar.
    init(gap: Float = 0) {
        people = [Noar(who: .dad), Noar(who: .mum), Noar(who: .kian)]
        for (i, p) in people.enumerated() { p.root.simdPosition = [V3(-0.98 - gap * 0.6, 0, -0.35), V3(-0.25 - gap * 0.4, 0, -0.45), V3(0.55 + gap, 0, 0)][i]; p.root.simdEulerAngles.y = [0.18, 0.05, -0.15][i]; root.add(p.root) }
    }
    func mood(_ m: Noar.Mood, speaker: Voice? = nil) { for (p, v) in zip(people, [Voice.dad, .mum, .kian]) { p.mood = speaker == v ? .talk : (m == .wave && v != .kian ? .idle : m) } }
    func update(_ dt: Float, _ t: Float) { for (i, p) in people.enumerated() { p.update(dt, t + Float(i) * 0.7) } }
}

/// The green country around Gurrakoc, near Istog in Kosovo. A storybook village, not a map of the real one.
enum Village {
    static var grass: SCNMaterial { Mats.tex("grass", rough: 0.95) }
    static func hill(_ x: Float, _ z: Float) -> Float { let a = abs(x), k = ease((a - 4.4) / 24); return (noise2(x * 0.045 + 11, z * 0.045 + 5) * 8 - 1.2) * k - 0.05 }
    /// White walls, red tiles, wooden door. Front faces +z, about 7 m wide.
    static func house(_ seed: Int = 0) -> SCNNode {
        let b = Build(), n = SCNNode(), roof = Mats.tex("roof", rough: 0.8), wood = Mats.solid(hex(0x7a4a26), rough: 0.8), glass = Mats.solid(hex(0x3f7fae), rough: 0.15, metal: 0.2)
        let wall = Mats.solid([hex(0xe9dcc2), hex(0xecd2a2), hex(0xf3cdb4)][seed % 3], rough: 0.9), stone = Mats.tex("wall_lime")
        let w: Float = 3.4, d: Float = 5, h: Float = 3.6, top: Float = 6
        b.box(stone, V3(-w - 0.1, -1.5, -d - 0.1), V3(w + 0.1, 0.55, 0.1), uv: 2, ao: 0.8); b.box(wall, V3(-w, 0.55, -d), V3(w, h, 0), ao: 0.88)
        for (z, f) in [(Float(0), Float(1)), (-d, -1)] { b.quad(wall, V3(-w * f, h, z), V3(w * f, h, z), V3(0.01 * f, top, z), V3(-0.01 * f, top, z)) }
        let o: Float = 0.55, y0 = h - (top - h) * o / w
        b.quad(roof, V3(-w - o, y0, 0.6), V3(0, top + 0.12, 0.6), V3(0, top + 0.12, -d - 0.6), V3(-w - o, y0, -d - 0.6), uvs: [SIMD2(0, 2), SIMD2(0, 0), SIMD2(2.6, 0), SIMD2(2.6, 2)])
        b.quad(roof, V3(0, top + 0.12, 0.6), V3(w + o, y0, 0.6), V3(w + o, y0, -d - 0.6), V3(0, top + 0.12, -d - 0.6), uvs: [SIMD2(0, 0), SIMD2(0, 2), SIMD2(2.6, 2), SIMD2(2.6, 0)])
        for s in [Float(-1), 1] { b.quad(wood, V3(s < 0 ? -w - o : 0, s < 0 ? y0 - 0.2 : top - 0.08, 0.61), V3(s < 0 ? 0 : w + o, s < 0 ? top - 0.08 : y0 - 0.2, 0.61), V3(s < 0 ? 0 : w + o, s < 0 ? top + 0.14 : y0 + 0.02, 0.61), V3(s < 0 ? -w - o : 0, s < 0 ? y0 + 0.02 : top + 0.14, 0.61)) }
        b.box(wood, V3(-0.62, 0.3, 0), V3(0.62, 2.5, 0.09), skip: ""); b.box(stone, V3(-1.1, -0.4, 0), V3(1.1, 0.3, 0.9), uv: 2)
        for x in [Float(-2.1), 2.1] { b.box(wood, V3(x - 0.62, 1.25, 0), V3(x + 0.62, 2.65, 0.06), skip: "", ao: 1); b.box(glass, V3(x - 0.5, 1.37, 0.02), V3(x + 0.5, 2.53, 0.09), skip: "", ao: 1); b.box(wood, V3(x - 0.04, 1.37, 0.03), V3(x + 0.04, 2.53, 0.12), skip: "", ao: 1); b.box(wood, V3(x - 0.7, 1.0, 0), V3(x + 0.7, 1.2, 0.35), skip: "", ao: 1); n.add(Kit.node("flowers", V3(x - 0.25, 1.1, 0.2), scale: 0.55, mat: World.leaf), Kit.node("flowers", V3(x + 0.3, 1.1, 0.2), yaw: 2, scale: 0.5, mat: World.leaf)) }
        b.box(glass, V3(-0.42, 3.75, 0), V3(0.42, 4.6, 0.05), skip: "", ao: 1)
        b.box(stone, V3(1.5, 4, -3.4), V3(2.2, 6.5, -2.7), uv: 2, skip: "")
        let g = b.node(shadow: true); n.add(g); return n
    }
    static func flag(_ f: String, _ p: V3) -> SCNNode {
        let n = SCNNode(); n.simdPosition = p; let b = Build(); b.box(Mats.solid(hex(0xe8e4dc), rough: 0.4), V3(-0.05, 0, -0.05), V3(0.05, 4.4, 0.05), skip: "", ao: 1); n.add(b.node(shadow: true))
        let g = SCNPlane(width: f == "flag_ch" ? 1.15 : f == "flag_se" ? 1.84 : 1.6, height: 1.15); g.widthSegmentCount = 12
        g.materials = [Mats.named("wave " + f) { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = Mats.image(f, "png"); m.isDoubleSided = true; m.roughness.contents = 0.8; return m }]
        let k = SCNNode(geometry: g); k.simdPosition = V3(Float(g.width) / 2 + 0.05, 3.75, 0); n.add(k); return n
    }
    /// A ridge with snow on top, running along x, facing +z
    static func mountains(_ seed: Float, height: Float = 46, width: Float = 420, snow: Float = 0.52, foot: V3 = hex(0x5f9150), rock: V3 = hex(0x8191a2)) -> SCNNode {
        let b = Build(), m = Mats.named("ridge") { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = UIColor.white; m.roughness.contents = NSNumber(value: 0.95); return m }
        func h(_ x: Float, _ z: Float) -> Float { // z: 0 at the foot, 1 at the crest
            let r = 1 - abs(noise2(x * 0.021 + seed, z * 1.3 + seed) * 2 - 1), q = 1 - abs(noise2(x * 0.055 + seed * 2, z * 2.6 + 3) * 2 - 1), s = noise2(x * 0.17 + seed, z * 6)
            return height * ease((1 - abs(x) / (width / 2)) * 5) * pow(z, 1.25) * (0.42 + 0.44 * r + 0.24 * q + 0.09 * s) }
        let nx = 210, nz = 24
        func p(_ i: Int, _ j: Int) -> V3 { let x = lerp(-width / 2, width / 2, Float(i) / Float(nx)), v = Float(j) / Float(nz); return V3(x, h(x, v) - 1, -v * 60) }
        func c(_ v: V3) -> V3 { let k = v.y / height + (noise2(v.x * 0.13, v.y * 0.22) - 0.5) * 0.18; return (k > snow ? V3(0.77, 0.82, 0.91) : lerp(foot, rock, clamp01((k - 0.14) / 0.24))).linear }
        for j in 0..<nz { for i in 0..<nx { let q = [p(i, j), p(i + 1, j), p(i + 1, j + 1), p(i, j + 1)]; b.quad(m, q[0], q[1], q[2], q[3], col: q.map(c)) } }
        let n = b.node(); n.childNodes.forEach { $0.castsShadow = false }; return n
    }
    /// Garden, house, flags and trees around the origin; the house stands behind it
    static func home(_ parent: SCNNode, _ at: V3, _ ground: (Float, Float) -> Float) {
        func put(_ n: SCNNode, _ x: Float, _ z: Float, _ dy: Float = 0) { n.simdPosition = V3(x + at.x, ground(x + at.x, z + at.z) + dy, z + at.z); parent.add(n) }
        put(Malsija.house(garage: false), 0.4, -10.5, 0.1)
        for (i, (x, z)) in [(-14, -20), (13, -24), (-22, -34), (24, -38), (5, -44)].enumerated() { let q = house(i + 1); q.simdEulerAngles.y = Float(i % 3 - 1) * 0.35; put(q, Float(x), Float(z)) }
        for (x, z, s) in [(-7.6, -10, 1.2), (7.6, -11, 1.45), (-9, -17, 1.7), (9.4, -16, 1.5), (-17, -12, 1.5), (18, -15, 1.7), (-28, -26, 2.2), (30, -28, 2.3), (1, -30, 2.1), (-8, -40, 2.3), (15, -48, 2.4)] as [(Float, Float, Float)] { put(Kit.node("pine", yaw: x, scale: s), x, z) }
        put(flag("flag_xk", .zero), -4.7, -5); put(flag("flag_al", .zero), -6.9, -5.6); put(flag("flag_ch", .zero), 4.9, -5)
        put(Kit.node("sheep", yaw: 0.9), 5.6, -2.0); put(Kit.node("sheep", yaw: -2.2, scale: 0.85), 7.2, -4); put(Kit.node("hay", yaw: 0.5, scale: 1.15), -6.8, -2.4)
        for k in 0..<9 { let x = Float(k) * 1.5 - 6; if abs(x) > 1.6 { put(Kit.node("flowers", yaw: x, scale: 1.1, mat: World.leaf), x, -6.4) } }
    }
}

extension World {
    /// One 12 m slice of the lane through the village
    func village(_ i: Int, ground: ((Float, Float) -> Float)? = nil, free: @escaping (Float, Float, Float) -> Bool = { _, _, _ in true }) -> SCNNode {
        let n = SCNNode(), b = Build(), z0 = -Float(i) * Self.seg, z1 = z0 - Self.seg, wood = Mats.solid(hex(0x9a6a3c), rough: 0.9), h = ground ?? Village.hill // `free` keeps a place clear, for the road beside the lane
        b.quad(Mats.tex("floor_stone", rough: 0.9, tint: hex(0xe8dcc4)), V3(-3.3, 0, z0), V3(3.3, 0, z0), V3(3.3, 0, z1), V3(-3.3, 0, z1), uv: 3.3)
        for s in [Float(-1), 1] {
            b.terrain(Village.grass, x0: s < 0 ? -75 : 3.3, x1: s < 0 ? -3.3 : 75, z0: z0, z1: z1, nx: 26, nz: 6, uv: 5, h)
            for k in 0..<4 { let z = z0 - Float(k) * 3 - 1.5; b.box(wood, V3(s * 3.75 - 0.09, -0.2, z - 0.09), V3(s * 3.75 + 0.09, 1.0, z + 0.09)) }
            for y in [Float(0.42), 0.76] { b.box(wood, V3(s * 3.75 - 0.045, y, z1), V3(s * 3.75 + 0.045, y + 0.13, z0), skip: "") }
            func put(_ m: String, _ x: Float, _ z: Float, _ sc: Float, _ yaw: Float = 0, leafy: Bool = false, shadow: Bool = true) { if free(x * s, z, 1.5) { n.add(Kit.node(m, V3(x * s, h(x * s, z) - 0.05, z), yaw: yaw, scale: sc, mat: leafy ? Self.leaf : nil, shadow: shadow)) } }
            let z = z0 - r.range(4, 8), k = (i + (s > 0 ? 2 : 0)) % 4
            if k == 0 { let q = Village.house(i / 2 + (s > 0 ? 1 : 0)), x = r.range(11, 14); q.simdPosition = V3(x * s, h(x * s, z) - 0.1, z); q.simdEulerAngles.y = -s * 1.15; if free(x * s, z, 5) { n.add(q) } }
            else if k == 1 { put("sheep", r.range(5.4, 6.4), z, 1, r.range(0, 6)); put("sheep", r.range(7.5, 9), z - 2, 0.9, r.range(0, 6)); put("pine", r.range(9, 12), z + 3, r.range(1.1, 1.5), 1) }
            else if k == 2 { put("pine", r.range(6, 7.5), z, r.range(1.0, 1.4), r.range(0, 6)); put("pine", r.range(9, 11), z - 3, r.range(1.3, 1.8), r.range(0, 6)) }
            else { put("hay", r.range(6, 7.5), z, 1.15, r.range(0, 3)); put("hay", r.range(9, 10.5), z - 2.6, 1.15, r.range(0, 3)); put("pine", 13, z + 2, 1.6) }
            for _ in 0..<4 { put(r.chance(0.5) ? "flowers" : "bush", r.range(4.4, 11), r.range(z1, z0), r.range(0.8, 1.3), r.range(0, 6), leafy: true, shadow: false) }
            put("pine", r.range(18, 34), r.range(z1, z0), r.range(1.6, 2.6), 0, shadow: false)
        }
        n.add(b.node()); return n
    }
}
