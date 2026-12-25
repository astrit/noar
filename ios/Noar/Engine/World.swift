import SceneKit

func hash2(_ x: Int, _ y: Int) -> Float { var h = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263); h = (h ^ (h >> 13)) &* 1274126177; return Float((h ^ (h >> 16)) & 0xffff) / 65535 }
func noise2(_ x: Float, _ y: Float) -> Float {
    let i = Int(x.rounded(.down)), j = Int(y.rounded(.down)), a = x - Float(i), b = y - Float(j), u = a * a * (3 - 2 * a), v = b * b * (3 - 2 * b)
    return lerp(lerp(hash2(i, j), hash2(i + 1, j), u), lerp(hash2(i, j + 1), hash2(i + 1, j + 1), u), v)
}

/// A pyramid designed by the player
struct PyramidDesign: Codable, Identifiable, Equatable {
    enum Shape: String, Codable, CaseIterable, Identifiable {
        case classic, step, tall, bent
        var id: String { rawValue }
        var title: String { switch self { case .classic: "Classic"; case .step: "Steps"; case .tall: "Tall"; case .bent: "Bent" } }
        /// (blocks per side, height index)
        var layers: [Int] { switch self { case .classic: [11, 9, 7, 5, 3, 1]; case .step: [10, 10, 7, 7, 4, 4, 2]; case .tall: [8, 7, 6, 5, 4, 3, 2, 1]; case .bent: [10, 9, 8, 7, 5, 3, 1] } }
    }
    enum Block: Int, Codable, CaseIterable, Identifiable {
        case sand, lime, granite, blue, gold, red, green, purple
        var id: Int { rawValue }
        var color: V3 { [hex(0xf0c27a), hex(0xfff6e4), hex(0xb5654f), hex(0x2f8fe0), hex(0xffc22e), hex(0xf0483e), hex(0x4fbf6a), hex(0x9a62e0)][rawValue] }
        var title: String { ["Sandstone", "Limestone", "Granite", "Faience", "Gold", "Ruby", "Emerald", "Amethyst"][rawValue] }
        var material: SCNMaterial { self == .gold ? Mats.solid(hex(0xffc22e), rough: 0.22, metal: 0.95) : Mats.sculpt(color) }
        var wallMaterial: SCNMaterial { self == .gold ? Mats.tex("gold", rough: 0.3, metal: 0.8) : (self == .lime ? Mats.tex("wall_lime") : Mats.tex("wall_lime", tint: color)) }
    }
    enum Decor: String, Codable, CaseIterable, Identifiable {
        case palms, sphinx, statues, torches, obelisks, flags, camels, flowers
        var id: String { rawValue }
        var icon: String { ["palms": "🌴", "sphinx": "🦁", "statues": "🗿", "torches": "🔥", "obelisks": "🗼", "flags": "🚩", "camels": "🐪", "flowers": "🪷"][rawValue]! }
        var title: String { rawValue.capitalized }
    }
    var id = UUID()
    var name = "Noar's Pyramid"
    var shape: Shape = .classic
    var blocks: [Block] = []          // in building order
    var decor: Set<Decor> = []
    var finished: Bool { blocks.count >= Self.slots(shape).count }

    /// Visible block positions, bottom to top. Unit blocks, centred on the origin.
    static func slots(_ s: Shape) -> [V3] {
        var out: [V3] = []
        for (y, n) in s.layers.enumerated() {
            let o = Float(n - 1) / 2, below = y + 1 < s.layers.count ? s.layers[y + 1] : 0
            var ring: [V3] = []
            for j in 0..<n { for i in 0..<n {
                let edge = i == 0 || j == 0 || i == n - 1 || j == n - 1
                // also fill the parts of the top that the next layer leaves open
                let open = max(abs(Float(i) - o), abs(Float(j) - o)) > Float(below) / 2 - 0.5
                if edge || open { ring.append(V3(Float(i) - o, Float(y), Float(j) - o)) }
            } }
            out += ring.sorted { atan2($0.x, -$0.z) < atan2($1.x, -$1.z) }
        }
        return out
    }
}

enum Pyramid {
    static let width: Float = 90
    /// Full-size pyramid. Front edge at z = 0, going back along -z. `door` leaves an opening for the corridor.
    static func make(_ t: Theme, door: Bool = true, design: PyramidDesign? = nil) -> SCNNode {
        let root = SCNNode(), b = Build(), W = width
        func course(_ hw: Float, _ y0: Float, _ y1: Float, _ m: SCNMaterial, uv: Float = 7) {
            let c = -W / 2, z0 = c + hw, z1 = c - hw
            if door && y0 < 8 && hw > 8 {
                b.box(m, V3(-hw, y0, z1), V3(-4.4, y1, z0), uv: uv, skip: "-y+x", ao: 0.72); b.box(m, V3(4.4, y0, z1), V3(hw, y1, z0), uv: uv, skip: "-y-x", ao: 0.72)
                b.box(m, V3(-4.5, y0, -4), V3(-4.4, y1, z0), uv: uv, skip: "-y-x", ao: 0.72); b.box(m, V3(4.4, y0, -4), V3(4.5, y1, z0), uv: uv, skip: "-y+x", ao: 0.72)
                if y1 > 8 { b.box(m, V3(-4.4, 8, z1), V3(4.4, y1, z0), uv: uv, skip: "") }
            } else { b.box(m, V3(-hw, y0, z1), V3(hw, y1, z0), uv: uv, ao: 0.72) }
        }
        if let d = design, d.finished {
            let L = d.shape.layers, s = W / Float(L[0]), slots = PyramidDesign.slots(d.shape), hs = d.shape == .tall ? s * 1.15 : s * 0.8
            for (i, p) in slots.enumerated() {
                let m = d.blocks[i].wallMaterial, x = p.x * s, z = p.z * s - W / 2, y = p.y * hs
                if door && p.y < 1 && abs(x) < s * 0.55 && p.z > 0 { b.box(m, V3(x - s / 2, 8.4, z - s / 2), V3(x + s / 2, max(y + hs, 8.5), z + s / 2), uv: s, skip: ""); continue }
                b.box(m, V3(x - s / 2 + 0.05, y, z - s / 2 + 0.05), V3(x + s / 2 - 0.05, y + hs, z + s / 2 - 0.05), uv: s, ao: 0.7)
            }
            root.add(b.node(), Kit.node("capstone", V3(0, Float(L.count) * hs, -W / 2), scale: s, shadow: false)); return root
        }
        let m = Mats.tex(t.pyramidTex), lime = Mats.tex("wall_lime")
        var top: Float = 57, capScale: Float = 5
        switch t.kind {
        case .step:
            for (i, f) in [Float(1), 0.86, 0.71, 0.56, 0.41, 0.26].enumerated() { let y = Float(i) * 8.4; for k in 0..<4 { let q = Float(k); course(W / 2 * f - q * 0.42, y + q * 2.1, y + (q + 1) * 2.1, m) } }
            capScale = 0
        case .bent:
            for i in 0..<14 { course(W / 2 - Float(i) * 1.55, Float(i) * 2, Float(i + 1) * 2, m) }
            for i in 0..<12 { course(23.3 - Float(i) * 1.95, 28 + Float(i) * 1.85, 28 + Float(i + 1) * 1.85, m) }; top = 50.2; capScale = 2
        case .nubian:
            for i in 0..<30 { course(W * 0.32 - Float(i) * 0.93, Float(i) * 2.1, Float(i + 1) * 2.1, m) }; capScale = 0
            for (x, z, s) in [(-52, -30, 0.55), (50, -42, 0.62), (-84, -60, 0.45), (86, -70, 0.5)] as [(Float, Float, Float)] { for i in 0..<16 { let h = W * 0.32 * s - Float(i) * 1.72 * s; b.box(m, V3(x - h, Float(i) * 3.9 * s, z - h), V3(x + h, Float(i + 1) * 3.9 * s, z + h), uv: 7) } }
        case .khafre:
            for i in 0..<28 { course(W / 2 - Float(i) * 1.58, Float(i) * 2.05, Float(i + 1) * 2.05, i > 20 ? lime : m) }; top = 57.4; capScale = 1.6
        case .unas:
            for i in 0..<20 { let j = hash2(i, 3) * 2.2; course(W * 0.46 - Float(i) * 1.95 + j, Float(i) * 1.75, Float(i + 1) * 1.75, m) }; capScale = 0
        default:
            for i in 0..<28 { course(W / 2 - Float(i) * 1.58, Float(i) * 2.05, Float(i + 1) * 2.05, m) }; top = 57.4; capScale = 1.8
        }
        root.add(b.node())
        if capScale > 0 { root.add(Kit.node("capstone", V3(0, top, -W / 2), scale: capScale, shadow: false)) }
        if t.kind == .great { // little queens' pyramids
            let q = Build(); for (x, s) in [(62, 0.24), (-64, 0.2), (88, 0.2)] as [(Float, Float)] { for i in 0..<14 { let h = 45 * s - Float(i) * 3.2 * s; q.box(m, V3(x - h, Float(i) * 4 * s, -20 - h), V3(x + h, Float(i + 1) * 4 * s, -20 + h), uv: 7) } }; root.add(q.node())
        }
        return root
    }
    /// Temple gate in front of the door
    static func gate(_ t: Theme) -> SCNNode {
        let b = Build(), w = Mats.tex(t.wall), g = Mats.tex("glyph_sand" == t.glyph || t.glyph == "wall_blue" ? "glyph_sand" : t.glyph), f = Mats.tex("frieze", rough: 0.8), gold = Mats.tex("gold", rough: 0.3, metal: 0.85)
        for s in [Float(-1), 1] {
            for k in 0..<4 { let q = Float(k) * 0.28, y = Float(k) * 3; let x0 = 4.2, x1 = 11.5 - q; b.box(k == 1 || k == 2 ? g : w, V3(s > 0 ? Float(x0) : -Float(x1), y, 0), V3(s > 0 ? Float(x1) : -Float(x0), y + 3, 4.6 - q), uv: 4, skip: "-y-z") }
            b.box(gold, V3(s > 0 ? 3.9 : -11, 12, -0.2), V3(s > 0 ? 11 : -3.9, 12.8, 4.3), uv: 2, skip: "", ao: 0.9)
            b.quad(f, V3(s > 0 ? 4.2 : -11.2, 9, 4.55), V3(s > 0 ? 11.2 : -4.2, 9, 4.55), V3(s > 0 ? 11.2 : -4.2, 10.4, 4.4), V3(s > 0 ? 4.2 : -11.2, 10.4, 4.4), uvs: [SIMD2(0, 1), SIMD2(1, 1), SIMD2(1, 0), SIMD2(0, 0)])
        }
        b.box(w, V3(-4.3, 7.4, 0), V3(4.3, 9.6, 3.6), uv: 4, skip: ""); b.box(gold, V3(-4.6, 9.6, -0.2), V3(4.6, 10.2, 3.9), uv: 2, skip: "")
        b.quad(f, V3(-4.2, 7.6, 3.65), V3(4.2, 7.6, 3.65), V3(4.2, 9.2, 3.65), V3(-4.2, 9.2, 3.65), uvs: [SIMD2(0, 1), SIMD2(1, 1), SIMD2(1, 0), SIMD2(0, 0)])
        let n = b.node(shadow: true)
        let disc = Kit.node("scarab", V3(0, 8.6, 3.75), scale: 4.4); n.add(disc)
        for s in [Float(-1), 1] { let wg = Kit.node("wing", V3(1.1 * s, 7.9, 3.8), mat: Mats.named("wings") { let k = Mats.sculpt().copy() as! SCNMaterial; k.isDoubleSided = true; return k }); wg.simdScale = V3(2.3 * s, 1.5, 1.5); n.add(wg)
            n.add(Kit.node(t.guardian, V3(7.4 * s, 0, 7.2), scale: t.guardian.hasPrefix("statue") ? 1.7 : 1.9), Kit.node("brazier_lo", V3(4.6 * s, 0, 6.6), scale: 1.25), Kit.fire(V3(4.6 * s, 1.7, 6.6), 1.5, hot: t.fire.0, cool: t.fire.1)) }
        return n
    }
}

/// Builds one 12 m slice of the world at a time
final class World {
    static let seg: Float = 12
    enum Room: CaseIterable { case corridor, hall, gallery, bridge, vault }
    let t: Theme; var r: Rand, road = Road()
    init(_ t: Theme, seed: Int) { self.t = t; r = Rand(seed) }
    private var wall: SCNMaterial { Mats.tex(t.wall) }
    private var glyph: SCNMaterial { Mats.tex(t.glyph, rough: t.glyph == "wall_blue" ? 0.25 : 0.85) }
    private var floor: SCNMaterial { Mats.tex(t.floor, rough: 0.7) }
    private var frieze: SCNMaterial { Mats.tex("frieze", rough: 0.75) }
    private var gold: SCNMaterial { Mats.tex("gold", rough: 0.28, metal: 0.85) }
    private var sand: SCNMaterial { Mats.tex("sand", rough: 0.95, tint: t.sandTint) }
    /// positions of fires in the latest slices (for moving lights)
    var fires: [V3] = []

    func dune(_ x: Float, _ z: Float) -> Float {
        let a = abs(x), k = ease((a - 4.4) / 26)
        var h = (noise2(x * 0.045 + 40, z * 0.045) * 7.5 + noise2(x * 0.13, z * 0.13 + 9) * 1.5 - 1.6) * k + 0.25 * ease((a - 3.9) / 1.6) * noise2(x * 0.6, z * 0.6)
        if !road.corners.isEmpty { // flat where it meets the land round the corner
            let w = road.room(x < 0 ? -1 : 1, -z); if w < 75 { h *= ease((w - a) / 9) }
            if t.river && x > 6 { h = lerp(h, -2.2, ease((x - 11) / 7) * (1 - ease((x - 46) / 10)) * ease((w - 56) / 14)) }
        } else if t.river && x > 6 { let bank = ease((x - 11) / 7) * (1 - ease((x - 46) / 10)); h = lerp(h, -2.2, bank) }
        return h - 0.06
    }
    func outdoor(_ i: Int, last: Bool = false) -> SCNNode {
        let n = SCNNode(), b = Build(), z0 = -Float(i) * Self.seg, z1 = z0 - Self.seg, bend = road.corner(i), wet = t.river && (road.corners.isEmpty || max(road.room(1, -z0), road.room(1, -z1)) > 56)
        func fits(_ x: Float, _ z: Float) -> Bool { road.corners.isEmpty || abs(x) < road.room(x < 0 ? -1 : 1, -z) - 1.5 }
        if let c = bend { round(b, n, c, z0) } else { b.quad(floor, V3(-3.3, 0, z0), V3(3.3, 0, z0), V3(3.3, 0, z1), V3(-3.3, 0, z1), uv: 3.3) }
        for s in [Float(-1), 1] { let m = bend == nil ? 4 : 12, l = Self.seg / Float(m); for k in 0..<m { let z = z0 - Float(k) * l; if r.chance(0.86) { let h = 0.2 + r.next() * 0.16; b.box(wall, V3(s > 0 ? 3.3 : -3.85, -0.1, z - l + 0.08), V3(s > 0 ? 3.85 : -3.3, h, z), uv: 3) } } }
        for s in [Float(-1), 1] { let w: ((Float) -> Float)? = road.corners.isEmpty ? nil : { [road] z in road.room(s, -z) }; b.terrain(sand, x0: s < 0 ? -75 : 3.3, x1: s < 0 ? -3.3 : 75, z0: z0, z1: z1, nx: 26, nz: bend == nil ? 6 : 12, reach: w, dune) }
        n.add(b.node())
        if wet {
            let w = SCNPlane(width: 44, height: CGFloat(Self.seg)); w.widthSegmentCount = 4; w.heightSegmentCount = bend == nil ? 6 : 12; w.materials = [Mats.water]
            let q = SCNNode(geometry: w); q.simdPosition = V3(33, -0.85, (z0 + z1) / 2); q.simdEulerAngles.x = -.pi / 2; q.castsShadow = false; n.add(q)
            for _ in 0..<3 { let x = r.range(9.5, 13.5), z = r.range(z1, z0); n.add(Kit.node(r.chance(0.6) ? "reeds" : "flowers", V3(x, max(dune(x, z), -0.9), z), yaw: r.range(0, 6), scale: r.range(1, 1.7), mat: Self.leaf, shadow: false)) }
            if i % 5 == 2 { let bt = Kit.node("boat", V3(22, -0.75, (z0 + z1) / 2), yaw: 0.3, scale: 2.2, mat: Self.leaf); n.add(bt); bt.runAction(.repeatForever(.sequence([.rotateBy(x: 0, y: 0, z: 0.06, duration: 1.6), .rotateBy(x: 0, y: 0, z: -0.06, duration: 1.6)]))) }
        }
        // roadside
        let kind = i % 4
        for s in [Float(-1), 1] {
            let z = z0 - r.range(3, 9)
            func put(_ m: String, _ x: Float, _ sc: Float, yaw: Float = 0, leafy: Bool = false, sink: Float = 0) { let px = x * s; guard bend == nil, fits(px + s * 1.5, z) else { return }; n.add(Kit.node(m, V3(px, dune(px, z) - sink, z), yaw: yaw, scale: sc, mat: leafy ? Self.leaf : nil)) }
            switch kind {
            case 0: put("palm", r.range(6.5, 8.5), r.range(0.95, 1.35), yaw: r.range(0, 6), leafy: true)
            case 1: s < 0 || !t.river ? put(t.guardian, 6.4, t.guardian.hasPrefix("statue") ? 1.15 : 1.3, yaw: -s * 0.7) : put("obelisk_lo", 5.6, 0.95)
            case 2: put(r.chance(0.5) ? "column_lo" : "obelisk_lo", 5.4, r.range(0.8, 1), yaw: r.range(0, 6))
            default: put("sphinx_lo", 6.6, 0.95, yaw: -s * 1.2)
            }
            for _ in 0..<3 { let x = s * r.range(5, 13), zz = r.range(z1, z0), m = r.pick(["bush", "rock", "bush", "reeds", "rock"]); if t.river && x > 9 || !fits(x, zz) { continue }; n.add(Kit.node(m, V3(x, dune(x, zz), zz), yaw: r.range(0, 6), scale: m == "rock" ? r.range(0.3, 0.85) : r.range(0.8, 1.5), mat: m == "rock" ? nil : Self.leaf, shadow: abs(x) < 9)) }
            if r.chance(0.55) { let x = s * (t.river && s > 0 ? r.range(52, 62) : r.range(15, 30)), zz = r.range(z1, z0); if fits(x, zz) { n.add(Kit.node("palm", V3(x, dune(x, zz) - 0.2, zz), yaw: r.range(0, 6), scale: r.range(1, 1.8), mat: Self.leaf, shadow: false)) } }
        }
        if i % 6 == 3, fits(-14, z0 - 5), bend == nil { let x: Float = -11; n.add(Kit.node("camel_lo", V3(x, dune(x, z0 - 5), z0 - 5), yaw: 1.3, scale: 1.05)) }
        return n
    }
    static var leaf: SCNMaterial { Mats.named("leaf") { let m = Mats.sculpt().copy() as! SCNMaterial; m.isDoubleSided = true; return m } }

    private func fire(_ n: SCNNode, _ p: V3, _ s: CGFloat = 1, stand: Bool = true) {
        if stand { n.add(Kit.node("brazier_lo", p, scale: 0.95)) }
        let q = p + V3(0, stand ? 1.26 : 0, 0); n.add(Kit.fire(q, s, hot: t.fire.0, cool: t.fire.1)); fires.append(q + V3(0, 0.7, 0)); if fires.count > 24 { fires.removeFirst() }
    }
    private func shaft(_ n: SCNNode, _ x: Float, _ z: Float, _ h: Float) {
        for k in 0..<2 { let c = Kit.card(2.6, CGFloat(h + 1), Mats.glow("shaft", lerp(t.sun, t.trim, 0.12), 0.075), V3(x, h / 2, z), billboard: false); c.simdEulerAngles = V3(0, Float(k) * .pi / 2 + 0.6, 0.22); c.renderingOrder = 6; n.add(c) }
    }
    /// wall facing inwards; s = -1 left, 1 right
    private func side(_ b: Build, _ m: SCNMaterial, _ s: Float, _ x: Float, _ y0: Float, _ y1: Float, _ z0: Float, _ z1: Float, uv: Float = 3, c0: Float = 1, c1: Float = 1, along: Float = 0) {
        let lo = V3(repeating: c0), hi = V3(repeating: c1), o = SIMD2<Float>(along, y0 / uv)
        if s < 0 { b.quad(m, V3(-x, y0, z0), V3(-x, y0, z1), V3(-x, y1, z1), V3(-x, y1, z0), uv: uv, uv0: o, col: [lo, lo, hi, hi]) } else { b.quad(m, V3(x, y0, z1), V3(x, y0, z0), V3(x, y1, z0), V3(x, y1, z1), uv: uv, uv0: o, col: [lo, lo, hi, hi]) }
    }
    private func band(_ b: Build, _ s: Float, _ x: Float, _ y0: Float, _ y1: Float, _ z0: Float, _ z1: Float) {
        let u: [SIMD2<Float>] = [SIMD2(0, 1), SIMD2(2, 1), SIMD2(2, 0), SIMD2(0, 0)]
        if s < 0 { b.quad(frieze, V3(-x, y0, z0), V3(-x, y0, z1), V3(-x, y1, z1), V3(-x, y1, z0), uvs: u) } else { b.quad(frieze, V3(x, y0, z1), V3(x, y0, z0), V3(x, y1, z0), V3(x, y1, z1), uvs: u) }
    }
    private func ceil(_ b: Build, _ x: Float, _ y: Float, _ z0: Float, _ z1: Float) { let c = V3(repeating: t.ceiling == "ceiling_stars" ? 1 : 0.6); b.quad(Mats.tex(t.ceiling), V3(-x, y, z1), V3(x, y, z1), V3(x, y, z0), V3(-x, y, z0), uv: 4, col: [c, c, c, c]) }
    private func ground(_ b: Build, _ x: Float, _ z0: Float, _ z1: Float) {
        b.quad(floor, V3(-3.3, 0, z0), V3(3.3, 0, z0), V3(3.3, 0, z1), V3(-3.3, 0, z1), uv: 3.3)
        let d = V3(repeating: 0.45), l = V3(repeating: 0.85)
        if x > 3.3 { b.quad(floor, V3(-x, -0.02, z0), V3(-3.3, -0.02, z0), V3(-3.3, -0.02, z1), V3(-x, -0.02, z1), uv: 3.3, col: [d, l, l, d]); b.quad(floor, V3(3.3, -0.02, z0), V3(x, -0.02, z0), V3(x, -0.02, z1), V3(3.3, -0.02, z1), uv: 3.3, col: [l, d, d, l]) }
        for s in [Float(-1), 1] { b.box(gold, V3(s * 3.3 - 0.06, 0, z1), V3(s * 3.3 + 0.06, 0.05, z0), uv: 2, ao: 1) }
    }
    /// The floor of a corner, in strips so that it can bend, and golden arrows on the outside
    private func round(_ b: Build, _ n: SCNNode, _ c: Road.Corner, _ z0: Float) {
        let m = 12, l = Self.seg / Float(m)
        for k in 0..<m { let z = z0 - Float(k) * l; b.quad(floor, V3(-3.3, 0, z), V3(3.3, 0, z), V3(3.3, 0, z - l), V3(-3.3, 0, z - l), uv: 3.3, uv0: SIMD2(0, -Float(k + 1) * l / 3.3)) }
        let wood = Mats.solid(hex(0x3a2212), rough: 0.7), shine = Mats.solid(hex(0xffc93c), rough: 0.35, metal: 0.4), o = -c.d
        for k in 0..<4 {
            let z = z0 - 2.4 - Float(k) * 2.4, x = o * 3.62, d = c.d // boards that face the runner
            b.box(wood, V3(x - 0.78, 0.55, z - 0.1), V3(x + 0.78, 2.05, z), skip: "", ao: 0.9); for q in [Float(-0.6), 0.6] { b.box(wood, V3(x + q - 0.07, 0, z - 0.1), V3(x + q + 0.07, 0.6, z - 0.02), skip: "") }
            for (a, w) in [(Float(-0.42), Float(0.36)), (0.1, 0.36)] { let y: Float = 1.3, x0 = x + a * d, h: Float = 0.52, f = z + 0.02 // two chevrons
                for v in [Float(1), -1] { let p = [V3(x0, y + v * h, f), V3(x0 + w * 0.75 * d, y + v * h, f), V3(x0 + (w * 0.75 + 0.36) * d, y, f), V3(x0 + 0.36 * d, y, f)]; (v * d > 0) ? b.quad(shine, p[3], p[2], p[1], p[0]) : b.quad(shine, p[0], p[1], p[2], p[3]) } }
        }
    }
    /// A corridor that goes round a corner
    func bendRoom(_ i: Int, _ c: Road.Corner) -> SCNNode {
        let n = SCNNode(), b = Build(), z0 = -Float(i) * Self.seg, m = 10, l = Self.seg / Float(m); round(b, n, c, z0)
        for k in 0..<m {
            let a = z0 - Float(k) * l, e = a - l, u = Float(k) * l
            ceil(b, 3.8, 6.4, a, e); for s in [Float(-1), 1] {
                func strip(_ q: SCNMaterial, _ y0: Float, _ y1: Float, _ uv: Float, _ c0: Float, _ c1: Float) { side(b, q, s, 3.8, y0, y1, a, e, uv: uv, c0: c0, c1: c1, along: s < 0 ? u / uv : -(u + l) / uv) }
                strip(wall, 0, 0.9, 3, 0.4, 0.85); strip(glyph, 0.9, 4.3, 3.4, 0.85, 1); strip(wall, 5.1, 6.4, 3, 1, 0.5)
                let f = Float(k) / Float(m) * 2, g = Float(k + 1) / Float(m) * 2
                if s < 0 { b.quad(frieze, V3(-3.79, 4.3, a), V3(-3.79, 4.3, e), V3(-3.79, 5.1, e), V3(-3.79, 5.1, a), uvs: [SIMD2(f, 1), SIMD2(g, 1), SIMD2(g, 0), SIMD2(f, 0)]) } else { b.quad(frieze, V3(3.79, 4.3, e), V3(3.79, 4.3, a), V3(3.79, 5.1, a), V3(3.79, 5.1, e), uvs: [SIMD2(-g, 1), SIMD2(-f, 1), SIMD2(-f, 0), SIMD2(-g, 0)]) }
                b.box(gold, V3(s * 3.3 - 0.05, 0, e), V3(s * 3.3 + 0.05, 0.05, a), uv: 2, ao: 1)
            }
        }
        for z in [z0 - 0.5, z0 - 11.5] { for s in [Float(-1), 1] { b.box(wall, V3(s > 0 ? 3.35 : -3.8, 0, z - 0.45), V3(s > 0 ? 3.8 : -3.35, 6.4, z + 0.45), ao: 0.5); b.box(gold, V3(s > 0 ? 3.3 : -3.8, 5.1, z - 0.5), V3(s > 0 ? 3.8 : -3.3, 5.35, z + 0.5), uv: 2, skip: "", ao: 1) }; b.box(wall, V3(-3.8, 5.9, z - 0.4), V3(3.8, 6.4, z + 0.4), skip: "+y") }
        fire(n, V3(3.05 * c.d, 0, z0 - 3)); fire(n, V3(3.05 * c.d, 0, z0 - 9)); n.add(b.node()); return n
    }
    func room(_ kind: Room, _ i: Int, frame: Bool) -> SCNNode {
        let n = SCNNode(), b = Build(), z0 = -Float(i) * Self.seg, z1 = z0 - Self.seg
        if frame { // doorway between rooms
            for s in [Float(-1), 1] { b.box(wall, V3(s > 0 ? 3.75 : -16, -9, z0 - 0.9), V3(s > 0 ? 16 : -3.75, 13, z0), skip: "-y"); b.box(gold, V3(s > 0 ? 3.45 : -3.95, 0, z0 - 1), V3(s > 0 ? 3.95 : -3.45, 5.6, z0 + 0.12), uv: 2, ao: 0.75) }
            b.box(wall, V3(-3.8, 5.6, z0 - 0.9), V3(3.8, 13, z0), skip: ""); b.box(gold, V3(-4.1, 5.5, z0 - 1), V3(4.1, 6.1, z0 + 0.15), uv: 2, skip: "", ao: 0.9)
            let d = Kit.node("scarab_lo", V3(0, 6.45, z0 + 0.2), scale: 2.2, shadow: false); n.add(d)
        }
        let pick = r.int(2)
        switch kind {
        case .corridor:
            ground(b, 3.8, z0, z1); ceil(b, 3.8, 6.4, z0, z1)
            for s in [Float(-1), 1] {
                side(b, wall, s, 3.8, 0, 0.9, z0, z1, c0: 0.4, c1: 0.85); side(b, glyph, s, 3.8, 0.9, 4.3, z0, z1, uv: 3.4, c0: 0.85); band(b, s, 3.79, 4.3, 5.1, z0, z1); side(b, wall, s, 3.8, 5.1, 6.4, z0, z1, c1: 0.5)
                b.box(wall, V3(s > 0 ? 3.55 : -3.8, 0, z1), V3(s > 0 ? 3.8 : -3.55, 0.9, z0), ao: 0.5)
                for z in [z0 - 3, z0 - 9] { b.box(wall, V3(s > 0 ? 3.35 : -3.8, 0, z - 0.45), V3(s > 0 ? 3.8 : -3.35, 6.4, z + 0.45), ao: 0.5); b.box(gold, V3(s > 0 ? 3.3 : -3.8, 5.1, z - 0.5), V3(s > 0 ? 3.8 : -3.3, 5.35, z + 0.5), uv: 2, skip: "", ao: 1) }
            }
            for z in [z0 - 3, z0 - 9] { b.box(wall, V3(-3.8, 5.9, z - 0.4), V3(3.8, 6.4, z + 0.4), skip: "+y") }
            fire(n, V3(pick == 0 ? -3.02 : 3.02, 0, z0 - 6)); if i % 2 == 0 { n.add(Kit.node("pot_lo", V3(pick == 0 ? 3.1 : -3.1, 0, z0 - 6.3), yaw: r.range(0, 6), scale: 0.85)) }
        case .hall:
            ground(b, 11, z0, z1); ceil(b, 11, 9.5, z0, z1)
            for s in [Float(-1), 1] {
                side(b, wall, s, 11, 0, 1.2, z0, z1, c0: 0.4, c1: 0.8); side(b, glyph, s, 11, 1.2, 6.2, z0, z1, uv: 4, c0: 0.8); band(b, s, 10.98, 6.2, 7.3, z0, z1); side(b, wall, s, 11, 7.3, 9.5, z0, z1, c1: 0.4)
                for z in [z0 - 3, z0 - 9] { n.add(Kit.node("column_lo", V3(4.75 * s, 0, z), scale: 1.12)); b.box(wall, V3(s * 4.75 - 0.7, 6.8, z - 3), V3(s * 4.75 + 0.7, 7.8, z + 3), skip: "") }
                if (pick == 0) == (s < 0) { n.add(Kit.node(t.guardian, V3(7.7 * s, 0, z0 - 6), yaw: -s * 1.1, scale: t.guardian.hasPrefix("statue") ? 1.25 : 1.6)); } else { n.add(Kit.node("coffin_base_lo", V3(8.4 * s, 0, z0 - 6), yaw: -s * 1.2, scale: 1.5), Kit.node("coffin_lid_lo", V3(8.4 * s, 0, z0 - 6), yaw: -s * 1.2, scale: 1.5)) }
                fire(n, V3(4.3 * s, 0, z0 - 6), 1.1)
            }
            shaft(n, 0, z0 - 6, 9.5)
        case .gallery:
            ground(b, 4.6, z0, z1)
            for s in [Float(-1), 1] {
                side(b, glyph, s, 4.6, 0, 3.2, z0, z1, uv: 3.2, c0: 0.45); band(b, s, 4.58, 3.2, 3.9, z0, z1)
                for k in 0..<6 { let q = Float(k), x = 4.6 - (q + 1) * 0.52, y = 3.9 + q * 1.15; b.box(wall, V3(s > 0 ? x : -4.7, y, z1), V3(s > 0 ? 4.7 : -x, y + 1.15, z0), uv: 3, skip: "+z-z+y", ao: 0.95); b.box(gold, V3(s > 0 ? x - 0.05 : -x - 0.05, y - 0.05, z1), V3(s > 0 ? x + 0.05 : -x + 0.05, y + 0.06, z0), uv: 2, skip: "+z-z", ao: 1) }
                fire(n, V3(3.75 * s, 0, z0 - (s < 0 ? 3 : 9)))
            }
            ceil(b, 1.6, 10.8, z0, z1); shaft(n, 0, z0 - 5, 10)
        case .bridge:
            let dk = V3(repeating: 0.25)
            b.quad(floor, V3(-3.3, 0, z0), V3(3.3, 0, z0), V3(3.3, 0, z1), V3(-3.3, 0, z1), uv: 3.3)
            for s in [Float(-1), 1] {
                b.box(wall, V3(s > 0 ? 3.0 : -3.45, -8, z1), V3(s > 0 ? 3.45 : -3.0, 0.3, z0), skip: "+z-z", ao: 0.15)
                side(b, wall, s, 14, -8, 1, z0, z1, uv: 4, c0: 0.3, c1: 0.7); side(b, glyph, s, 14, 1, 7, z0, z1, uv: 4.5); band(b, s, 13.98, 7, 8.2, z0, z1); side(b, wall, s, 14, 8.2, 11, z0, z1, uv: 4, c1: 0.35)
                for z in [z0 - 3, z0 - 9] { b.box(wall, V3(s * 3.2 - 0.3, 0, z - 0.3), V3(s * 3.2 + 0.3, 1.05, z + 0.3)); n.add(Kit.node("column_lo", V3(8.8 * s, -4, z), scale: 1.9)) }
                fire(n, V3(3.2 * s, 1.05, z0 - (s < 0 ? 3 : 9)), 0.9, stand: false)
                n.add(Kit.node(r.chance(0.5) ? "chest_lo" : "statue_king_lo", V3(6.2 * s, -7.8, z0 - 6), yaw: -s, scale: 1.8))
            }
            b.quad(gold, V3(-14, -7.8, z0), V3(14, -7.8, z0), V3(14, -7.8, z1), V3(-14, -7.8, z1), uv: 5); _ = dk
            for s in [Float(-1), 1] { let g = Kit.card(16, 9, Mats.glow("p_soft", hex(0xffa52a), 0.4), V3(8.5 * s, -6, z0 - 6)); g.renderingOrder = 3; n.add(g) }
            ceil(b, 14, 11, z0, z1); shaft(n, -8, z0 - 4, 11); shaft(n, 8, z0 - 9, 11)
        case .vault:
            ground(b, 7.5, z0, z1); ceil(b, 7.5, 7.4, z0, z1)
            for s in [Float(-1), 1] {
                side(b, gold, s, 7.5, 0, 1, z0, z1, uv: 2, c0: 0.5); side(b, glyph, s, 7.5, 1, 5, z0, z1, uv: 4); band(b, s, 7.48, 5, 6, z0, z1); side(b, wall, s, 7.5, 6, 7.4, z0, z1, c1: 0.5)
                n.add(Kit.node("chest_lo", V3(5.4 * s, 0, z0 - 3), yaw: -s * 1.1, scale: 1.25), Kit.node("pot_lo", V3(4.6 * s, 0, z0 - 8.4), scale: 1.05), Kit.node("pot_lo", V3(5.8 * s, 0, z0 - 7.8), scale: 1.35), Kit.node("statue_king_lo", V3(6.4 * s, 0, z0 - 10.6), yaw: -s * 1.2, scale: 0.95))
                for k in 0..<3 { let g = Kit.node("rock", V3((5.0 + Float(k) * 0.9) * s, -0.15, z0 - 4.8 - Float(k) * 0.7), yaw: Float(k), scale: 0.75, mat: Mats.solid(hex(0xffb928), rough: 0.25, metal: 0.95), shadow: false); g.simdScale.y = 0.5; n.add(g) }
                fire(n, V3(4.2 * s, 0, z0 - 6))
            }
            let g = Kit.card(9, 5, Mats.glow("p_soft", hex(0xffc040), 0.3), V3(0, 1, z0 - 10)); g.renderingOrder = 3; n.add(g)
        }
        n.add(b.node())
        return n
    }
}
