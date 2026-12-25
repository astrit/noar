import SceneKit

/// The family house in Gurrakoc, built after a photo: a tall white gable with flower balconies, a double garage, a cube-pattern drive and a black pergola.
/// Local space: front of the house at z = 0 facing +z, 9 m wide around x = 0; the garage runs from x = -13.5 to -4.5.
enum Malsija {
    private static var white: SCNMaterial { Mats.solid(hex(0xd8d6d2), rough: 0.92) }
    private static var trim: SCNMaterial { Mats.solid(hex(0xe6e8ea), rough: 0.7) }
    private static var slate: SCNMaterial { Mats.tex("roof", rough: 0.85, tint: hex(0x9aa0a8)) }
    private static var tile: SCNMaterial { Mats.tex("roof", rough: 0.85, tint: hex(0x80605a)) }
    private static var grey: SCNMaterial { Mats.solid(hex(0x8d949b), rough: 0.6) }
    private static var black: SCNMaterial { Mats.solid(hex(0x1b1a1d), rough: 0.55) }
    private static var glass: SCNMaterial { Mats.solid(hex(0x6f8796), rough: 0.2, metal: 0.2) }
    private static var lace: SCNMaterial { Mats.solid(hex(0xb9c2cb), rough: 0.9) }

    /// White, grey and charcoal diamonds that look like stacked cubes
    static var cubes: SCNMaterial {
        Mats.named("cube paving") {
            let z = CGSize(width: 1024, height: 1182), nx = 4, ny = 2, w = z.width / CGFloat(nx), h = z.height / CGFloat(ny), s = h / 3; var r = Rand(5)
            let img = UIGraphicsImageRenderer(size: z, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true; return f }()).image { c in
                UIColor(white: 0.2, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: z))
                var jit: [String: CGFloat] = [:]
                for j in -1...(ny * 2 + 1) { for i in -1...nx { let cx = (CGFloat(i) + (j % 2 == 0 ? 0 : 0.5)) * w, cy = CGFloat(j) * h / 2
                    let o = CGPoint(x: cx, y: cy), v = (0..<6).map { k in let a = CGFloat(k) * .pi / 3 - .pi / 2; return CGPoint(x: cx + cos(a) * s, y: cy + sin(a) * s) }
                    for (n, (q, g)) in [([v[5], v[0], v[1], o], 0.7), ([v[4], v[5], o, v[3]], 0.4), ([o, v[1], v[2], v[3]], 0.22)].enumerated() as EnumeratedSequence<[([CGPoint], CGFloat)]> {
                        let key = "\((i + nx) % nx) \((j + ny * 2) % (ny * 2)) \(n)", k = jit[key] ?? CGFloat(r.range(-0.055, 0.055)); jit[key] = k
                        let m = CGPoint(x: q.map(\.x).reduce(0, +) / 4, y: q.map(\.y).reduce(0, +) / 4), p = UIBezierPath(); for (e, a) in q.enumerated() { let b = CGPoint(x: m.x + (a.x - m.x) * 0.965, y: m.y + (a.y - m.y) * 0.965); e == 0 ? p.move(to: b) : p.addLine(to: b) }; p.close()
                        UIColor(red: g + k, green: g + k + 0.004, blue: g + k + 0.014, alpha: 1).setFill(); p.fill() } } }
            }
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = img; m.roughness.contents = NSNumber(value: 0.85); m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 16; return m }
    }
    /// The drive: cubes with a dark brick edge and little lamps
    static func drive(_ b: Build, x0: Float, x1: Float, z0: Float, z1: Float) -> SCNNode {
        let n = SCNNode(), k: Float = 2.5, edge = Mats.tex("wall_lime", rough: 0.9, tint: hex(0x5c6068))
        b.quad(cubes, V3(x0, 0.035, z0), V3(x1, 0.035, z0), V3(x1, 0.035, z1), V3(x0, 0.035, z1), uvs: [SIMD2(0, 0), SIMD2((x1 - x0) / k, 0), SIMD2((x1 - x0) / k, (z1 - z0) / (k * 1.155)), SIMD2(0, (z1 - z0) / (k * 1.155))])
        for x in [x0 - 0.45, x1] { b.box(edge, V3(x, -0.1, z1), V3(x + 0.45, 0.045, z0), uv: 1.1, ao: 1); let o: Float = x < x0 ? x - 0.1 : x + 0.45; b.box(grey, V3(o, -0.1, z1), V3(o + 0.1, 0.08, z0), ao: 1) }
        for z in stride(from: z1 + 1.6, to: z0, by: 6.6) { for x in [x0 - 0.75, x1 + 0.75] { b.box(black, V3(x - 0.09, 0, z - 0.09), V3(x + 0.09, 0.24, z + 0.09)); b.box(Mats.solid(hex(0xf2ead2), rough: 0.3), V3(x - 0.075, 0.24, z - 0.075), V3(x + 0.075, 0.4, z + 0.075), ao: 1); b.box(black, V3(x - 0.1, 0.4, z - 0.1), V3(x + 0.1, 0.46, z + 0.1), skip: "") } }
        return n
    }
    static func pergola() -> SCNNode { // 3.8 m square, centred
        let b = Build(), h: Float = 2.7, s: Float = 1.9
        for x in [-s, s] { for z in [-s, 0, s] as [Float] { b.box(black, V3(x - 0.08, 0, z - 0.08), V3(x + 0.08, h + 0.25, z + 0.08), skip: "") } }
        for x in [-s, s] { b.box(black, V3(x - 0.07, h, -s - 0.2), V3(x + 0.07, h + 0.22, s + 0.2), skip: "") }
        for z in [-s, s] { b.box(black, V3(-s - 0.2, h, z - 0.07), V3(s + 0.2, h + 0.22, z + 0.07), skip: "") }
        for k in 0..<17 { let x = -s + 0.12 + Float(k) * 0.22; b.box(black, V3(x, h + 0.06, -s), V3(x + 0.185, h + 0.12, s), skip: "") }
        let wicker = Mats.solid(hex(0x3a2f2a), rough: 0.85) // table and chairs
        b.box(wicker, V3(-1.35, 0.68, -1.45), V3(0.55, 0.76, -0.55), skip: ""); for (x, z) in [(-1.25, -1.35), (0.45, -1.35), (-1.25, -0.65), (0.45, -0.65)] as [(Float, Float)] { b.box(wicker, V3(x - 0.05, 0, z - 0.05), V3(x + 0.05, 0.7, z + 0.05)) }
        chair(b, wicker, -1.55, -0.1); chair(b, wicker, 1.25, -1.0); return b.node(shadow: true)
    }
    static func chair(_ b: Build, _ m: SCNMaterial, _ x: Float, _ z: Float) {
        b.box(m, V3(x - 0.33, 0.36, z - 0.3), V3(x + 0.33, 0.46, z + 0.3), skip: ""); b.box(m, V3(x - 0.33, 0.44, z - 0.36), V3(x + 0.33, 1.12, z - 0.28), skip: "")
        for s in [Float(-1), 1] { b.box(m, V3(x + s * 0.36 - 0.04, 0, z - 0.32), V3(x + s * 0.36 + 0.04, 0.68, z + 0.3)) }
    }

    /// Geraniums in a white pot; copies share one mesh
    private static func pots() -> [SCNNode] {
        [hex(0xd4263c), hex(0xe45a86), hex(0xb8223a)].enumerated().map { i, c in
            let n = SCNNode(), pot = SCNCone(topRadius: 0.13, bottomRadius: 0.085, height: 0.16); pot.radialSegmentCount = 12; pot.materials = [trim]; let p = SCNNode(geometry: pot); p.simdPosition.y = 0.08; n.add(p)
            var r = Rand(UInt64Seed(i)); let leaf = SCNSphere(radius: 0.085), petal = SCNSphere(radius: 0.055); leaf.segmentCount = 7; petal.segmentCount = 7; leaf.materials = [Mats.solid(hex(0x3f7a35), rough: 0.9)]; petal.materials = [Mats.solid(c, rough: 0.8)]
            for k in 0..<9 { let a = Float(k) * 0.7, d = r.range(0.05, 0.16), q = SCNNode(geometry: leaf); q.simdPosition = V3(cos(a) * d, 0.17 + r.range(0, 0.09), sin(a) * d); n.add(q) }
            for k in 0..<13 { let a = Float(k) * 2.4, d = r.range(0.02, 0.2), q = SCNNode(geometry: petal); q.simdPosition = V3(cos(a) * d, 0.25 + r.range(-0.03, 0.12) - d * 0.3, sin(a) * d); n.add(q) }
            return n.flattenedClone() }
    }
    private static func UInt64Seed(_ i: Int) -> Int { 31 + i * 7 }

    static func house(garage: Bool = true) -> SCNNode {
        let b = Build(), n = SCNNode(), L: Float = -4.5, Rr: Float = 4.5, S: Float = 1.2, F: Float = 2.4, D: Float = -8, eave: Float = 4.7, top: Float = 8
        func poly(_ m: SCNMaterial, _ q: [V3]) { b.quad(m, q[0], q[1], q[2], q[3], uv: 3) }
        func window(_ x: Float, _ y: Float, _ w: Float, _ h: Float, _ z: Float) { // white frame, lace curtain behind the glass
            b.box(trim, V3(x - w / 2 - 0.08, y - 0.08, z), V3(x + w / 2 + 0.08, y + h + 0.08, z + 0.05), skip: "", ao: 1); b.box(glass, V3(x - w / 2, y, z + 0.02), V3(x + w / 2, y + h, z + 0.07), skip: "", ao: 1)
            b.box(lace, V3(x - w / 2 + 0.05, y + h * 0.3, z + 0.03), V3(x + w / 2 - 0.05, y + h - 0.04, z + 0.078), skip: "", ao: 1); b.box(trim, V3(x - w / 2 - 0.14, y - 0.16, z), V3(x + w / 2 + 0.14, y - 0.08, z + 0.14), skip: "", ao: 1) }
        // ground floor: entrance with an arch, then the veranda
        b.box(white, V3(L, 0, -1.7), V3(-3.6, F, 0), ao: 0.85); b.box(white, V3(L, 0, D), V3(Rr, F, -1.7), ao: 0.85)
        for (x0, x1) in [(-2.35, -2.05), (S - 0.1, S + 0.1), (4.28, 4.5)] as [(Float, Float)] { b.box(white, V3(x0, 0, -0.24), V3(x1, F, 0), ao: 0.85) }
        for s in [Float(-1), 1] { for k in 0..<5 { let u = Float(k) / 5, w: Float = 0.42 * (1 - u) * (1 - u) + 0.05, x: Float = s < 0 ? -3.6 : -2.35, y = F - 0.1 * Float(k + 1); b.box(white, V3(s < 0 ? x : x - w, y, -0.24), V3(s < 0 ? x + w : x, y + 0.1, 0), skip: "", ao: 1) } } // the little arch
        b.box(Mats.tex("wall_lime"), V3(-3.6, -0.2, -1.7), V3(Rr, 0.1, 0.02), uv: 2)
        b.box(Mats.solid(hex(0x8a5a38), rough: 0.7), V3(-3.35, 0.1, -1.7), V3(-2.55, 2.1, -1.62), skip: "", ao: 1) // front door
        window(-0.5, 0.95, 1.0, 1.1, -1.7); window(2.3, 0.95, 0.75, 1.1, -1.7); window(3.5, 0.95, 0.75, 1.1, -1.7)
        // upper floor: tall gable on the left, balcony on the right
        poly(white, [V3(L, F, 0), V3(S, F, 0), V3(S, top, 0), V3(L, eave, 0)]); poly(white, [V3(S, F, -1.5), V3(Rr, F, -1.5), V3(Rr, eave, -1.5), V3(S, top, -1.5)])
        poly(white, [V3(S, F, 0), V3(S, F, -1.5), V3(S, top, -1.5), V3(S, top, 0)]); poly(white, [V3(Rr, F, -1.5), V3(Rr, F, D), V3(Rr, eave, D), V3(Rr, eave, -1.5)]); poly(white, [V3(L, F, D), V3(L, F, 0), V3(L, eave, 0), V3(L, eave, D)])
        poly(white, [V3(Rr, F, D), V3(S, F, D), V3(S, top, D), V3(Rr, eave, D)]); poly(white, [V3(S, F, D), V3(L, F, D), V3(L, eave, D), V3(S, top, D)])
        b.box(white, V3(L, F - 0.12, -1.75), V3(Rr + 0.05, F + 0.08, 0.05), skip: "", ao: 1)
        window(-1.55, 3.45, 0.62, 1.35, 0); window(-0.5, 3.45, 0.62, 1.35, 0); window(2.1, 2.55, 0.8, 1.75, -1.5); window(3.5, 2.95, 0.7, 1.2, -1.5)
        b.box(white, V3(4.3, F, -0.2), V3(4.5, 4.4, 0), ao: 1); b.box(grey, V3(S + 0.03, 0, 0.02), V3(S + 0.13, 4.6, 0.12), skip: "", ao: 1) // corner post and rain pipe
        // balustrades
        func rail(_ x0: Float, _ x1: Float, _ y: Float) { b.box(trim, V3(x0, y + 0.72, -0.16), V3(x1, y + 0.82, 0.04), skip: "", ao: 1); b.box(trim, V3(x0, y, -0.14), V3(x1, y + 0.09, 0.02), skip: "", ao: 1)
            let c = max(2, Int((x1 - x0) / 0.21)); for k in 0..<c { let x = x0 + (Float(k) + 0.5) * (x1 - x0) / Float(c); b.box(trim, V3(x - 0.028, y + 0.09, -0.088), V3(x + 0.028, y + 0.72, -0.032), ao: 1); b.box(trim, V3(x - 0.066, y + 0.2, -0.126), V3(x + 0.066, y + 0.44, 0.006), skip: "", ao: 1); b.box(trim, V3(x - 0.05, y + 0.54, -0.11), V3(x + 0.05, y + 0.6, -0.01), skip: "", ao: 1) } }
        rail(-2.05, S - 0.1, 0.1); rail(S + 0.1, 4.28, 0.1); rail(S + 0.13, 4.3, F + 0.08)
        // roofs: a slab is given by its low edge and its high edge
        func slab(_ m: SCNMaterial, _ a: V3, _ c: V3, _ d: V3, _ e: V3, _ th: Float = 0.17) { // a, c along the low edge; d, e along the high edge, anticlockwise from above
            let q = [a, c, d, e], u = q.map { $0 - V3(0, th, 0) }, l = simd_length(c - a) / 2.4, h = simd_length(d - c) / 2.4
            b.quad(m, a, c, d, e, uvs: [SIMD2(0, h), SIMD2(l, h), SIMD2(l, 0), SIMD2(0, 0)]); b.quad(grey, u[3], u[2], u[1], u[0]); for i in 0..<4 { let j = (i + 1) % 4; b.quad(grey, u[i], u[j], q[j], q[i]) } }
        let ov: Float = 0.5, g1: Float = (top - eave) / (S - L), g2 = (top - eave) / (Rr - S)
        slab(slate, V3(L - ov, eave - ov * g1 + 0.17, D - 0.4), V3(L - ov, eave - ov * g1 + 0.17, 0.5), V3(S + 0.12, top + 0.12 * g1 + 0.17, 0.5), V3(S + 0.12, top + 0.12 * g1 + 0.17, D - 0.4))
        slab(slate, V3(Rr + ov, eave - ov * g2 + 0.17, -1.0), V3(Rr + ov, eave - ov * g2 + 0.17, D - 0.4), V3(S, top + 0.1, D - 0.4), V3(S, top + 0.1, -1.0))
        slab(tile, V3(S + 0.02, 4.45, 0.62), V3(Rr + 0.75, 4.45, 0.62), V3(Rr + 0.75, 5.75, -1.5), V3(S + 0.02, 5.75, -1.5), 0.14)
        b.box(Mats.solid(hex(0xb06a50), rough: 0.9), V3(-0.4, 7.2, -5.2), V3(0.2, 8.9, -4.6), skip: "")
        if garage {
            let x0: Float = -13.5, z: Float = -1, h: Float = 2.75, dim = Mats.solid(hex(0x6b5650), rough: 0.95)
            b.box(dim, V3(x0 + 0.2, 0, -6.6), V3(-7.2, h, -6.4), ao: 0.7); b.box(dim, V3(x0 + 0.18, 0, -6.4), V3(x0 + 0.3, h, z), ao: 0.7); b.box(dim, V3(-7.42, 0, -6.4), V3(-7.3, h, z - 0.02), ao: 0.7); b.box(dim, V3(x0, h - 0.06, -6.4), V3(-7.2, h, z - 0.1), skip: "", ao: 0.8)
            b.box(white, V3(x0, 0, -6.8), V3(x0 + 0.4, h, z), ao: 0.85); b.box(white, V3(-10.35, 0, z - 0.3), V3(-10.05, h, z), ao: 0.85); b.box(white, V3(-7.3, 0, -6.8), V3(L, h, z), ao: 0.85); b.box(Mats.solid(hex(0x6d6a68), rough: 0.9), V3(x0 + 0.3, -0.1, -6.5), V3(-7.2, 0.04, z), ao: 1)
            b.box(trim, V3(x0 - 0.5, h, -7), V3(L, h + 0.52, z + 0.55), skip: "", ao: 0.95); b.box(black, V3(x0 - 0.54, h + 0.52, -7), V3(L, h + 0.6, z + 0.6), skip: "", ao: 1)
            window(-6.75, 0.95, 0.5, 1.0, z); window(-5.85, 0.95, 0.5, 1.0, z)
            b.box(trim, V3(-5.32, 0, z), V3(-4.62, 2.05, z + 0.07), skip: "", ao: 0.95); b.box(glass, V3(-5.17, 1.3, z + 0.03), V3(-4.77, 1.9, z + 0.09), skip: "", ao: 1)
            n.add(Kit.node("car", V3(-11.75, 0.04, -3.3)))
        }
        n.add(b.node(shadow: true))
        // flowers everywhere
        let kinds = pots(), cord = Build(); var c = 0
        func pot(_ x: Float, _ y: Float, _ z: Float, hang: Float? = nil, _ s: Float = 1) { let p = kinds[c % 3].clone(); c += 1; p.simdPosition = V3(x, y, z); p.simdScale = V3(repeating: s); p.simdEulerAngles.y = Float(c); n.add(p); if let hang { for d in [Float(-0.09), 0.09] { let l = x + d, w: Float = 0.006, y1 = y + 0.15; cord.quad(trim, V3(l - w, y1, z), V3(l + w, y1, z), V3(x + w, hang, z), V3(x - w, hang, z)) } } }
        for x in stride(from: Float(-1.85), through: 0.95, by: 0.56) { pot(x, 0.92, -0.06) }; for x in stride(from: Float(1.5), through: 4.1, by: 0.62) { pot(x, 0.92, -0.06) }
        for x in [Float(-1.35), -0.4, 0.6] { pot(x, 1.62, -0.25, hang: F - 0.12, 1.15) }; for x in [Float(1.75), 2.7, 3.7] { pot(x, 1.66, -0.25, hang: F - 0.12, 1.1) }
        for x in stride(from: Float(1.6), through: 4.1, by: 0.62) { pot(x, 3.72 + Float(c % 2) * 0.12, -0.2, hang: 4.6, 0.95) }; pot(-2.75, 0.1, 0.35, 1.7); pot(-1.95, 0, 0.45, 1.5)
        n.add(cord.node()); for k in 0..<9 { n.add(Kit.node("bush", V3(-1.5 + Float(k) * 0.72, 0, 0.42), yaw: Float(k) * 1.3, scale: 0.85, mat: World.leaf)) }
        return n
    }
}
