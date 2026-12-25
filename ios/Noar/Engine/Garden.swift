import SceneKit

/// The play garden behind the Malsija house: Grandfather Sokol's vegetables, a row to plant, a swing, a slide and a trampoline.
/// World coordinates; the house's back wall is at z = -17.4.
final class Garden {
    static let sokol = V3(14.4, 0, -22.4), row = (0..<6).map { V3(6.75 + Float($0) * 0.87, 0.38, -28.85) }
    static let mat = V3(22.6, 0, -23.4), seats = [V3(27.0, 0, -24.4), V3(28.5, 0, -24.4)], ladder = V3(33, 0, -27.1), bottom = V3(33, 0, -21.4)
    let root = SCNNode(), hoe = SCNNode()
    private var swings: [SCNNode] = [], young: [SCNNode] = [], grown = [Float](repeating: -1, count: 6)
    private(set) var planted = 0
    private var cloth0 = SCNNode(), wet = [Bool](repeating: false, count: 6), drops: [SCNNode] = []
    let coop = Coop()
    let jug = SCNNode() // the watering can in his hand
    enum Fruit: String, CaseIterable { case tomato, carrot, strawberry, cabbage, pumpkin, egg
        var icon: String { switch self { case .tomato: "🍅"; case .carrot: "🥕"; case .strawberry: "🍓"; case .cabbage: "🥬"; case .pumpkin: "🎃"; case .egg: "🥚" } }
        var title: String { switch self { case .tomato: "tomatoes"; case .strawberry: "strawberries"; default: rawValue } }
        var albanian: String { switch self { case .tomato: "domate"; case .carrot: "karotë"; case .strawberry: "luleshtrydhe"; case .cabbage: "lakër"; case .pumpkin: "kungull"; case .egg: "vezë" } }
        /// What Grandfather Sokol tells about it
        var fact: String { switch self {
            case .tomato: "A tomato starts green. When it is red all over, it is ripe, and then we pick it."
            case .carrot: "The orange part grows under the ground. Only the green leaves look out!"
            case .strawberry: "Look closely! A strawberry wears its seeds on the outside."
            case .cabbage: "A cabbage is a big ball of leaves, all hugging each other."
            case .pumpkin: "A pumpkin grows on a long plant that crawls along the ground."
            case .egg: "Hens lay their eggs in soft straw. An egg can break, so take it very gently!" } }
        var many: String { switch self { case .tomato: "tomatoes"; case .strawberry: "strawberries"; default: rawValue + "s" } }
        /// Grandfather Sokol's list
        var wanted: Int { switch self { case .tomato, .carrot, .egg: 3; case .strawberry: 2; case .cabbage, .pumpkin: 1 } } }
    struct Crop { let kind: Fruit, at: V3, home: V3, fruit: SCNNode; var grown: Float = 1, wait: Float = 0, held = false, row = -1; var ripe: Bool { grown >= 1 && wait <= 0 && !held } }
    static let home = V3(4.75, 0, -20.2) // where the path ends, so he sees the basket at once
    static let meet = V3(3.6, 0, -19.9) // where Babi John waits
    let label = Kit.card(1.0, 0.31, Mats.tag("Basket")), basket = SCNNode(), mark = Kit.card(1.5, 1.5, Mats.glow("rays", hex(0xffd36a), 0.6))
    private(set) var crops: [Crop] = [], got: [Fruit: Int] = [:]; private var heaped = 0
    /// The raised beds: who grows there (nil: Noar's own bed), and x and z from-to
    struct Bed { let kind: Fruit?, x0: Float, x1: Float, z0: Float, z1: Float }
    static let beds: [Bed] = [(Fruit.carrot, 0, 0), (.strawberry, 1, 0), (.cabbage, 0, 1), (.tomato, 1, 1), (.pumpkin, 0, 2), (nil, 1, 2)].map { k, c, r in let x: Float = c == 0 ? -4.9 : 4.8, z = -23.05 - Float(r) * 3.3; return Bed(kind: k, x0: x, x1: x + 6.9, z0: z, z1: z + 1.3) }
    private static let glass = Bed(kind: nil, x0: -10.3, x1: -7.1, z0: -28.6, z1: -21.6), blocks = beds + [glass]
    func needs(_ f: Fruit) -> Bool { got[f, default: 0] < f.wanted }
    var done: Bool { !Fruit.allCases.contains(where: needs) }

    private static func ball(_ c: V3, _ r: CGFloat) -> SCNNode { let s = SCNSphere(radius: r); s.segmentCount = 10; s.materials = [Mats.solid(c, rough: 0.6)]; let n = SCNNode(geometry: s); return n }
    /// A tomato plant on a stick, and its tomatoes
    private static func bush() -> SCNNode {
        let n = SCNNode(), b = Build(); b.box(Mats.solid(hex(0x9a6a3c), rough: 0.9), V3(-0.025, 0, -0.025), V3(0.025, 1.05, 0.025), skip: ""); n.add(b.node(shadow: true))
        for (k, (x, y, z, r)) in [(-0.1, 0.3, 0.05, 0.2), (0.12, 0.5, -0.04, 0.19), (-0.04, 0.74, 0.03, 0.17), (0.03, 0.95, 0, 0.12)].enumerated() { let q = ball(k % 2 == 0 ? hex(0x3f8a35) : hex(0x52a043), CGFloat(r)); q.simdPosition = V3(Float(x), Float(y), Float(z)); q.simdScale = V3(1, 0.8, 1); n.add(q) }
        return n.flattenedClone()
    }
    private static func tomatoes() -> SCNNode {
        let n = SCNNode(); for (x, y, z) in [(-0.2, 0.32, 0.18), (0.02, 0.42, 0.2), (0.24, 0.55, 0.12), (-0.12, 0.7, 0.18), (0.1, 0.82, 0.15)] as [(Float, Float, Float)] { let q = ball(hex(0xe03a24), 0.075); q.simdPosition = V3(x, y, z); n.add(q) }
        return n.flattenedClone()
    }
    private static func cabbage() -> SCNNode {
        let n = SCNNode(); let c = ball(hex(0xa8d572), 0.17); c.simdPosition.y = 0.17; n.add(c)
        for k in 0..<6 { let a = Float(k) * 1.047, q = ball(hex(0x5fa548), 0.16); q.simdScale = V3(1, 0.35, 0.8); q.simdPosition = V3(cos(a) * 0.19, 0.12, sin(a) * 0.19); q.simdEulerAngles = V3(0, -a, 0.5); n.add(q) }
        return n.flattenedClone()
    }
    private static func carrot() -> SCNNode {
        let n = SCNNode(), c = SCNCone(topRadius: 0.1, bottomRadius: 0.015, height: 0.42); c.radialSegmentCount = 12; c.materials = [Mats.solid(hex(0xff7a1a), rough: 0.55)]; let q = SCNNode(geometry: c); q.simdPosition.y = -0.09; n.add(q)
        for k in 0..<5 { let a = Float(k) * 1.257, l = ball(hex(0x4fa83c), 0.07); l.simdScale = V3(0.5, 2.6, 0.5); l.simdPosition = V3(cos(a) * 0.09, 0.25, sin(a) * 0.09); l.simdEulerAngles = V3(sin(a) * 0.4, 0, -cos(a) * 0.4); n.add(l) }
        return n.flattenedClone()
    }
    private static func leaves() -> SCNNode { // strawberry plant
        let n = SCNNode(); for k in 0..<7 { let a = Float(k) * 0.898, l = ball(hex(0x3f8a35), 0.17); l.simdScale = V3(1.1, 0.3, 0.8); l.simdPosition = V3(cos(a) * 0.17, 0.16 + Float(k % 2) * 0.06, sin(a) * 0.17); l.simdEulerAngles = V3(0, -a, -0.3); n.add(l) }; return n.flattenedClone()
    }
    private static func strawberries() -> SCNNode {
        let n = SCNNode(); for (x, z) in [(-0.2, 0.24), (0.04, 0.32), (0.26, 0.22), (0.02, 0.02)] as [(Float, Float)] { let q = ball(hex(0xe8203a), 0.085), y: Float = z < 0.1 ? 0.33 : 0.13, g = ball(hex(0x6cc04a), 0.05); q.simdScale = V3(1, 1.25, 1); q.simdPosition = V3(x, y, z); g.simdScale = V3(1.2, 0.4, 1.2); g.simdPosition = V3(x, y + 0.1, z); n.add(q, g) }; return n.flattenedClone()
    }
    private static func pumpkin() -> SCNNode {
        let n = SCNNode(); for k in 0..<8 { let a = Float(k) * 0.785, q = ball(hex(0xf08a1c), 0.24); q.simdScale = V3(1, 1.05, 0.75); q.simdPosition = V3(cos(a) * 0.17, 0.25, sin(a) * 0.17); q.simdEulerAngles.y = -a; n.add(q) }
        let s = SCNCylinder(radius: 0.045, height: 0.16); s.radialSegmentCount = 8; s.materials = [Mats.solid(hex(0x4a7a2c), rough: 0.9)]; let q = SCNNode(geometry: s); q.simdPosition.y = 0.54; q.simdEulerAngles.z = 0.25; n.add(q); return n.flattenedClone()
    }
    private static func sunflower() -> SCNNode {
        let n = SCNNode(), b = Build(); b.box(Mats.solid(hex(0x4a8f3a), rough: 0.9), V3(-0.03, 0, -0.03), V3(0.03, 1.7, 0.03), skip: ""); n.add(b.node(shadow: true))
        for (y, s) in [(Float(0.7), Float(1)), (1.1, -1)] { let l = ball(hex(0x4a8f3a), 0.17); l.simdScale = V3(1.2, 0.25, 0.7); l.simdPosition = V3(s * 0.18, y, 0); n.add(l) }
        let c = ball(hex(0x5a3318), 0.16); c.simdScale = V3(1, 1, 0.4); c.simdPosition = V3(0, 1.75, 0.07); n.add(c)
        for k in 0..<12 { let a = Float(k) * 0.5236, p = ball(hex(0xffc21f), 0.1); p.simdScale = V3(1.3, 0.62, 0.3); p.simdPosition = V3(cos(a) * 0.24, 1.75 + sin(a) * 0.24, 0.04); p.simdEulerAngles.z = a; n.add(p) }
        return n.flattenedClone()
    }

    init() {
        let b = Build(), wood = Mats.solid(hex(0x9a6a3c), rough: 0.9), soil = Mats.solid(hex(0x5a3a24), rough: 1), dark = Mats.solid(hex(0x7a4a26), rough: 0.8), red = Mats.solid(hex(0xd8402c), rough: 0.5), blue = Mats.solid(hex(0x2f6fd0), rough: 0.5), yellow = Mats.solid(hex(0xffc21f), rough: 0.45), steel = Mats.solid(hex(0xc8ced6), rough: 0.3, metal: 0.6)
        func pit(_ x0: Float, _ x1: Float, _ z0: Float, _ z1: Float) { // a low wooden frame
            b.box(soil, V3(x0, -0.1, z1), V3(x1, 0.14, z0)); for z in [z0, z1] { b.box(wood, V3(x0 - 0.07, -0.1, z - 0.05), V3(x1 + 0.07, 0.24, z + 0.05), skip: "") }; for x in [x0, x1] { b.box(wood, V3(x - 0.06, -0.1, z1), V3(x + 0.06, 0.24, z0), skip: "") } }
        func put(_ n: SCNNode, _ x: Float, _ z: Float, _ y: Float = 0, _ s: Float = 1) { n.simdPosition = V3(x, y, z); n.simdScale = V3(repeating: s); n.simdEulerAngles.y = 0; root.add(n) }
        // gravel paths with a stone edge, and six raised beds of thick planks
        let gravel = Mats.tex("sand", rough: 0.97, tint: V3(0.93, 0.9, 0.86)), stone = Mats.solid(hex(0xb9b2a6), rough: 0.9), plank = Mats.solid(hex(0xa8743f), rough: 0.88), plank2 = Mats.solid(hex(0x94632f), rough: 0.88)
        let gx0: Float = -5.95, gx1: Float = 12.75, gz0: Float = -31.2, gz1: Float = -20.6; b.quad(gravel, V3(gx0, 0.03, gz1), V3(gx1, 0.03, gz1), V3(gx1, 0.03, gz0), V3(gx0, 0.03, gz0), uv: 2.2)
        for (x0, x1, z0, z1) in [(gx0, 2.1, gz1, gz1 + 0.16), (4.7, gx1, gz1, gz1 + 0.16), (gx0, gx1, gz0 - 0.16, gz0), (gx0 - 0.16, gx0, gz0, gz1), (gx1, gx1 + 0.16, gz0, gz1)] as [(Float, Float, Float, Float)] { b.box(stone, V3(x0, -0.1, z0), V3(x1, 0.1, z1), skip: "") }
        for a in Self.beds {
            b.box(soil, V3(a.x0 + 0.05, -0.1, a.z0 + 0.05), V3(a.x1 - 0.05, 0.36, a.z1 - 0.05))
            for (i, y) in [Float(0), 0.225].enumerated() { let m = i == 0 ? plank2 : plank, h = y + 0.21
                for z in [a.z0, a.z1] { b.box(m, V3(a.x0, y, z - 0.05), V3(a.x1, h, z + 0.05), skip: "") }; for x in [a.x0, a.x1] { b.box(m, V3(x - 0.05, y, a.z0), V3(x + 0.05, h, a.z1), skip: "") } }
            for x in [a.x0, (a.x0 + a.x1) / 2, a.x1] { for z in [a.z0, a.z1] { b.box(dark, V3(x - 0.075, 0, z - 0.075), V3(x + 0.075, 0.5, z + 0.075), skip: "") } }
            // its sign, at the front corner
            let x = a.x0 + 0.85, z = a.z1 - 0.12; b.box(dark, V3(x - 0.04, 0.2, z - 0.04), V3(x + 0.04, 0.7, z), skip: "")
            let g = SCNPlane(width: 1.5, height: 0.44); g.cornerRadius = 0.04; g.materials = [Mats.board(a.kind.map { "\($0.icon) " + $0.many.capitalized } ?? "🌱 Noar's bed")]; let n = SCNNode(geometry: g); n.simdPosition = V3(x, 0.78, z + 0.02); n.simdEulerAngles.x = -0.18; root.add(n)
        }
        for p in Self.row { b.box(dark, p + V3(-0.2, -0.06, -0.2), p + V3(0.2, 0.05, 0.2)) }
        // the greenhouse: a white frame, glass, and seedlings on shelves
        do {
            let g = Self.glass, white = Mats.solid(hex(0xf4f4f0), rough: 0.5), mid = (g.x0 + g.x1) / 2, w: Float = 0.05
            let pane = Mats.named("greenhouse") { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = hex(0xcfeaf0).ui; m.roughness.contents = NSNumber(value: 0.08); m.transparency = 0.24; m.isDoubleSided = true; m.writesToDepthBuffer = false; return m }, q = Build()
            b.box(stone, V3(g.x0, -0.1, g.z0), V3(g.x1, 0.12, g.z1))
            for z in stride(from: g.z0, through: g.z1 + 0.01, by: 1.4) { for x in [g.x0, g.x1] { b.box(white, V3(x - w, 0, z - w), V3(x + w, 2.0, z + w), skip: "") }
                for s in [Float(-1), 1] { let x = s < 0 ? g.x0 : g.x1; for (a, c) in [(V3(x, 1.95, z - w), V3(mid, 2.95, z - w)), (V3(x, 1.95, z + w), V3(mid, 2.95, z + w))] { let u = V3(0, 0.09, 0); (a.z < z) == (s < 0) ? b.quad(white, c, a, a + u, c + u) : b.quad(white, a, c, c + u, a + u) } } }
            for x in [g.x0, g.x1] { for y in [Float(1.0), 1.95] { b.box(white, V3(x - w, y, g.z0), V3(x + w, y + 0.08, g.z1), skip: "") }; q.quad(pane, V3(x, 0.1, g.z0), V3(x, 0.1, g.z1), V3(x, 2, g.z1), V3(x, 2, g.z0)); q.quad(pane, V3(x, 2, g.z0), V3(x, 2, g.z1), V3(mid, 3, g.z1), V3(mid, 3, g.z0)) }
            b.box(white, V3(mid - w, 2.95, g.z0), V3(mid + w, 3.08, g.z1), skip: ""); b.box(white, V3(mid - 0.55, 0.1, g.z1 - w), V3(mid - 0.47, 2.0, g.z1 + w), skip: ""); b.box(white, V3(mid + 0.47, 0.1, g.z1 - w), V3(mid + 0.55, 2.0, g.z1 + w), skip: ""); b.box(white, V3(g.x0, 1.95, g.z1 - w), V3(g.x1, 2.04, g.z1 + w), skip: "")
            for z in [g.z0, g.z1] { q.quad(pane, V3(g.x0, 0.1, z), V3(g.x1, 0.1, z), V3(g.x1, 2, z), V3(g.x0, 2, z)) }
            for s in [g.x0 + 0.15, g.x1 - 0.85] { b.box(plank, V3(s, 0.7, g.z0 + 0.3), V3(s + 0.7, 0.78, g.z1 - 0.3), skip: "") }
            let n = q.node(); n.childNodes.forEach { $0.castsShadow = false }; n.renderingOrder = 3; root.add(n)
        }
        b.box(dark, V3(13.4, -0.1, -21.8), V3(15.4, 0.05, -20.9)) // where Sokol digs
        let bush = Self.bush(), tomatoes = Self.tomatoes(), cabbage = Self.cabbage(), carrot = Self.carrot(), leaves = Self.leaves(), berries = Self.strawberries(), pumpkin = Self.pumpkin(), sun = Self.sunflower(), green = SCNNode()
        func still(_ n: SCNNode, _ p: V3, _ s: Float = 1) { let c = n.clone(); c.simdPosition = p; c.simdScale = V3(repeating: s); green.add(c) }
        func crop(_ k: Fruit, _ n: SCNNode, _ p: V3, row: Int = -1) { let c = n.clone(); c.simdPosition = p; root.add(c); crops.append(Crop(kind: k, at: V3(p.x, 0, p.z), home: p, fruit: c, grown: row < 0 ? 1 : 0, row: row)); c.isHidden = row >= 0 }
        for (i, p) in Self.row.enumerated() { crop(.tomato, tomatoes, p, row: i); let n = bush.clone(); n.simdPosition = p; n.isHidden = true; young.append(n); root.add(n) }
        for a in Self.beds { guard let k = a.kind else { continue }
            let n = k == .pumpkin ? 4 : 6, step = 5.0 / Float(n - 1) * (k == .pumpkin ? 0.94 : 0.87)
            for i in 0..<n { let p = V3(a.x0 + 1.95 + Float(i) * step, 0.36, a.z1 - 0.5)
                switch k {
                case .tomato: still(bush, p); crop(k, tomatoes, p)
                case .carrot: crop(k, carrot, p + V3(0, 0.04, 0)); let q = carrot.clone(); q.simdPosition = p + V3(0.2, 0.0, -0.45); q.simdScale = V3(repeating: 0.8); green.add(q)
                case .strawberry: still(leaves, p, 1.15); crop(k, berries, p); still(leaves, p + V3(0.2, 0, -0.45), 0.9)
                case .cabbage: crop(k, cabbage, p); still(cabbage, p + V3(0.3, 0, -0.48), 0.8)
                case .pumpkin: still(leaves, p + V3(0.45, -0.06, -0.35), 1.3); crop(k, pumpkin, p)
                case .egg: break } }
        }
        for p in Coop.nests { crop(.egg, Coop.egg(), p) }
        root.add(green.flattenedClone(), coop.root)
        // the basket, and what lands in it
        let wicker = Mats.solid(hex(0xc08a48), rough: 0.95), tube = SCNTube(innerRadius: 0.42, outerRadius: 0.47, height: 0.4), rim = SCNTorus(ringRadius: 0.46, pipeRadius: 0.045), arch = SCNTorus(ringRadius: 0.44, pipeRadius: 0.03), floor = SCNCylinder(radius: 0.43, height: 0.2), kit = SCNNode()
        for g in [tube, rim, arch] as [SCNGeometry] { g.materials = [wicker] }; floor.materials = [dark]
        for (g, y, x) in [(tube, 0.2, 0), (rim, 0.4, 0), (rim, 0.13, 0), (arch, 0.42, Float.pi / 2), (floor, 0.11, 0)] as [(SCNGeometry, Float, Float)] { let n = SCNNode(geometry: g); n.simdPosition.y = y; n.simdEulerAngles.x = x; kit.add(n) }
basket.add(kit.flattenedClone()); basket.simdPosition = Self.home; mark.isHidden = true; root.add(basket, label, mark)
        for k in 0..<9 { put(sun.clone(), k < 5 ? -5.2 + Float(k) * 1.5 : 5.6 + Float(k - 5) * 1.7, -32.0 - Float(k % 2) * 0.4, 0, 0.95 + Float(k * 5 % 4) * 0.09) }
        // watering can
        let can = SCNNode(), body = SCNCylinder(radius: 0.17, height: 0.3), spout = SCNCylinder(radius: 0.028, height: 0.42), ring = SCNTorus(ringRadius: 0.15, pipeRadius: 0.018); for g in [body, spout, ring] as [SCNGeometry] { g.materials = [blue] }
        let bn = SCNNode(geometry: body), sn = SCNNode(geometry: spout), rn = SCNNode(geometry: ring); bn.simdPosition.y = 0.15; sn.simdPosition = V3(0.28, 0.24, 0); sn.simdEulerAngles.z = -0.85; rn.simdPosition = V3(-0.05, 0.32, 0); rn.simdEulerAngles.x = .pi / 2; can.add(bn, sn, rn); can.simdEulerAngles.y = 0.5; can.simdPosition = Self.sokol + V3(0.95, 0, 0.5); root.add(can)
        let hold = can.clone(); hold.simdPosition = V3(0, -0.36, 0); hold.simdEulerAngles.y = -.pi / 2; jug.add(hold); jug.isHidden = true; root.add(jug)
        for _ in 0..<9 { let d = SCNSphere(radius: 0.022); d.segmentCount = 6; d.materials = [Mats.solid(hex(0x6fc4ff), rough: 0.1)]; let n = SCNNode(geometry: d); n.castsShadow = false; n.isHidden = true; drops.append(n); root.add(n) }
        // sandpit
        pit(20.4, 24.4, -28.4, -31.2); b.quad(Mats.tex("sand", rough: 0.95), V3(20.46, 0.17, -28.45), V3(24.34, 0.17, -28.45), V3(24.34, 0.17, -31.15), V3(20.46, 0.17, -31.15), uv: 2)
        for (i, (x, z)) in [(21.4, -30.2), (22.6, -29.7), (23.5, -30.4)].enumerated() { let p = SCNPyramid(width: 0.8, height: 0.6, length: 0.8); p.materials = [Mats.tex("sand", rough: 0.95)]; let n = SCNNode(geometry: p); put(n, Float(x), Float(z), 0.16, 1 + Float(i % 2) * 0.35) }
        // trampoline
        let edge = SCNTorus(ringRadius: 1.55, pipeRadius: 0.13); edge.materials = [blue]; let cloth = SCNCylinder(radius: 1.5, height: 0.04); cloth.materials = [Mats.solid(hex(0x20242c), rough: 0.8)]
        let en = SCNNode(geometry: edge), cn = SCNNode(geometry: cloth); en.simdPosition = Self.mat + V3(0, 0.42, 0); cn.simdPosition = Self.mat + V3(0, 0.4, 0); root.add(en, cn); cloth0 = cn
        for k in 0..<6 { let a = Float(k) * 1.047, p = Self.mat + V3(cos(a) * 1.5, 0, sin(a) * 1.5); b.box(steel, p + V3(-0.04, 0, -0.04), p + V3(0.04, 0.42, 0.04), skip: "") }
        // two swings under one beam
        let s0 = Self.seats[0], s1 = Self.seats[1], top: Float = 2.75
        b.box(red, V3(s0.x - 1.0, top, s0.z - 0.07), V3(s1.x + 1.0, top + 0.14, s0.z + 0.07), skip: "")
        for x in [s0.x - 0.95, s1.x + 0.95] { for s in [Float(-1), 1] { let w: Float = 0.06, z0 = s0.z + s * 1.05, z1 = s0.z; for (dx, f) in [(-w, Float(-1)), (w, 1)] { let q = [V3(x + dx, 0, z0 - w), V3(x + dx, 0, z0 + w), V3(x + dx, top, z1 + w), V3(x + dx, top, z1 - w)]; f < 0 ? b.quad(red, q[0], q[1], q[2], q[3]) : b.quad(red, q[1], q[0], q[3], q[2]) }
            for (dz, f) in [(-w, Float(-1)), (w, 1)] { let q = [V3(x - w, 0, z0 + dz), V3(x + w, 0, z0 + dz), V3(x + w, top, z1 + dz), V3(x - w, top, z1 + dz)]; f > 0 ? b.quad(red, q[0], q[1], q[2], q[3]) : b.quad(red, q[1], q[0], q[3], q[2]) } } }
        for p in Self.seats { let n = SCNNode(), c = Build(); for x in [Float(-0.26), 0.26] { c.box(steel, V3(x - 0.014, -2.2, -0.014), V3(x + 0.014, 0, 0.014), skip: "") }; c.box(yellow, V3(-0.32, -2.25, -0.17), V3(0.32, -2.19, 0.17), skip: ""); n.add(c.node(shadow: true)); n.simdPosition = V3(p.x, top, p.z); swings.append(n); root.add(n) }
        // slide: steps at the back, chute to the front
        let x = Self.ladder.x, zt = Self.ladder.z + 0.75, h: Float = 1.9, ze = Self.bottom.z - 0.35
        for s in [Float(-1), 1] { b.box(blue, V3(x + s * 0.42 - 0.04, 0, zt - 0.4), V3(x + s * 0.42 + 0.04, h + 0.75, zt - 0.32), skip: ""); b.box(blue, V3(x + s * 0.42 - 0.04, 0, zt + 0.42), V3(x + s * 0.42 + 0.04, h + 0.75, zt + 0.5), skip: ""); b.box(blue, V3(x + s * 0.42 - 0.04, h + 0.68, zt - 0.4), V3(x + s * 0.42 + 0.04, h + 0.76, zt + 0.5), skip: "") }
        for k in 0..<6 { let y = 0.28 + Float(k) * 0.3; b.box(yellow, V3(x - 0.4, y, zt - 0.6 + Float(k) * 0.035), V3(x + 0.4, y + 0.06, zt - 0.4 + Float(k) * 0.035), skip: "") }; b.box(yellow, V3(x - 0.42, h - 0.06, zt - 0.4), V3(x + 0.42, h, zt + 0.5), skip: "")
        let a = V3(x, h, zt + 0.5), e = V3(x, 0.28, ze); let chute = Mats.solid(hex(0xffc21f), rough: 0.25)
        b.quad(chute, e + V3(-0.4, 0, 0), e + V3(0.4, 0, 0), a + V3(0.4, 0, 0), a + V3(-0.4, 0, 0)); b.quad(chute, V3(x - 0.4, 0.26, ze + 0.5), V3(x + 0.4, 0.26, ze + 0.5), e + V3(0.4, 0, 0), e + V3(-0.4, 0, 0)); b.box(blue, V3(x - 0.4, 0, ze + 0.38), V3(x + 0.4, 0.24, ze + 0.48), skip: "")
        for s in [Float(-1), 1] { for d in [Float(0), 0.07] { let k = x + s * (0.4 + d), q = [V3(k, e.y - 0.05, e.z), V3(k, a.y - 0.05, a.z), V3(k, a.y + 0.26, a.z), V3(k, e.y + 0.26, e.z)]; (s * (d - 0.03) > 0) ? b.quad(red, q[0], q[1], q[2], q[3]) : b.quad(red, q[1], q[0], q[3], q[2]) }
            let k0 = x + s * 0.4, k1 = k0 + s * 0.07, l = min(k0, k1), r = max(k0, k1); b.quad(red, V3(l, e.y + 0.26, e.z), V3(r, e.y + 0.26, e.z), V3(r, a.y + 0.26, a.z), V3(l, a.y + 0.26, a.z)); b.quad(red, V3(l, e.y - 0.05, e.z), V3(r, e.y - 0.05, e.z), V3(r, e.y + 0.26, e.z), V3(l, e.y + 0.26, e.z)) }
        root.add(b.node(shadow: true))
        // an arch at the end of the middle path
        let sign = VisitStage.sign("Sokol's garden", 2.6, 0.62), portal = Build(); for x in [Float(1.95), 4.85] { portal.box(dark, V3(x - 0.09, 0, -31.75), V3(x + 0.09, 2.5, -31.57), skip: "") }; portal.box(dark, V3(1.7, 2.42, -31.78), V3(5.1, 2.58, -31.54), skip: "")
        sign.simdPosition = V3(3.4, 2.05, -31.5); root.add(portal.node(shadow: true), sign)
        // Sokol's hoe, held along -y with the blade at the end
        let hb = Build(); hb.box(wood, V3(-0.022, -1.5, -0.022), V3(0.022, 0, 0.022), skip: ""); hb.box(steel, V3(-0.12, -1.54, -0.02), V3(0.12, -1.49, 0.2), skip: ""); hoe.add(hb.node(shadow: true))
    }
    /// Sokol at work: where his hands go, in his own space. The hoe is a child of his root.
    func dig(_ t: Float) -> (V3, V3) {
        let u = max(0, sin(t * 2.3)), a = V3(0.04, 1.28 + u * 0.12, 0.2), d = simd_normalize(V3(0, 0.02 + u * 0.55, 0.92) - a)
        hoe.simdPosition = a; hoe.simdOrientation = simd_quatf(from: V3(0, -1, 0), to: d); return (a + d * 0.52, a + d * 0.2)
    }
    func swing(_ i: Int, _ angle: Float) { swings[i].simdEulerAngles.x = angle }
    /// Where somebody on the swing is, for an angle
    static func seat(_ i: Int, _ angle: Float) -> V3 { V3(seats[i].x, 2.75 - cos(angle) * 2.2, seats[i].z - sin(angle) * 2.2) }
    /// An empty place in the row, close enough to plant
    func hole(_ p: V3) -> Int? { young.indices.filter { grown[$0] < 0 && Self.flat(p, Self.row[$0]) < 1.25 }.min { Self.flat(p, Self.row[$0]) < Self.flat(p, Self.row[$1]) } }
    /// A young plant that is still thirsty
    func dry(_ p: V3) -> Int? { young.indices.filter { grown[$0] >= 1 && !wet[$0] && Self.flat(p, Self.row[$0]) < 1.25 }.min { Self.flat(p, Self.row[$0]) < Self.flat(p, Self.row[$1]) } }
    func water(_ i: Int) { wet[i] = true }
    /// The can over a plant, and the water that falls out of it; nil puts it away
    func pour(_ at: V3?, _ yaw: Float, _ tilt: Float, _ t: Float) {
        jug.isHidden = at == nil; guard let at else { drops.forEach { $0.isHidden = true }; return }
        jug.simdPosition = at; jug.simdEulerAngles = V3(tilt * 0.75, yaw, 0); let f = V3(sin(yaw), 0, cos(yaw))
        for (k, n) in drops.enumerated() { let u = (t * 2.2 + Float(k) / 9).truncatingRemainder(dividingBy: 1); n.isHidden = tilt < 0.8; n.simdPosition = at + f * (0.42 + u * 0.14) + V3(sin(Float(k) * 2.4) * 0.05, -0.2 - u * u * 0.55, cos(Float(k) * 2.4) * 0.05) }
    }
    /// The cloth of the trampoline goes down under his feet
    func sag(_ d: Float) { cloth0.simdPosition.y = 0.4 - d }
    func plant(_ i: Int) { grown[i] = 0; young[i].isHidden = false; planted += 1 }
    private static func flat(_ a: V3, _ b: V3) -> Float { simd_length(SIMD2(a.x - b.x, a.z - b.z)) }
    /// The bed he stands at
    static func bed(_ p: V3) -> Bed? { func gap(_ b: Bed) -> Float { simd_length(SIMD2(max(b.x0 - p.x, 0, p.x - b.x1), max(b.z0 - p.z, 0, p.z - b.z1))) }; return (beds + [Coop.house]).filter { gap($0) < 0.85 }.min { gap($0) < gap($1) } }
    /// Nobody walks on the beds
    static func push(_ p: V3, _ r: Float) -> V3 {
        for b in blocks + [Coop.house] where p.x > b.x0 - r && p.x < b.x1 + r && p.z > b.z0 - r && p.z < b.z1 + r {
            let d = [p.x - b.x0 + r, b.x1 + r - p.x, p.z - b.z0 + r, b.z1 + r - p.z], m = d.min()!
            return m == d[0] ? V3(b.x0 - r, p.y, p.z) : m == d[1] ? V3(b.x1 + r, p.y, p.z) : m == d[2] ? V3(p.x, p.y, b.z0 - r) : V3(p.x, p.y, b.z1 + r) }
        return p
    }
    private static func blocked(_ a: V3, _ c: V3) -> Bool { // does the straight way cross a bed?
        let r: Float = 0.12; return blocks.contains { b in
            var t0: Float = 0, t1: Float = 1
            for (o, d, lo, hi) in [(a.x, c.x - a.x, b.x0 - r, b.x1 + r), (a.z, c.z - a.z, b.z0 - r, b.z1 + r)] { if abs(d) < 1e-4 { if o < lo || o > hi { return false } } else { let u = (lo - o) / d, v = (hi - o) / d; t0 = max(t0, min(u, v)); t1 = min(t1, max(u, v)) } }
            return t0 < t1 }
    }
    /// The next corner on the way along the paths
    static func route(_ from: V3, _ goal: V3) -> V3 {
        let to = push(goal, 0.33); guard blocked(from, to) else { return to }
        let lane = [Float(-5.7), 3.4, 12.4].min { abs(from.x - $0) + abs(to.x - $0) < abs(from.x - $1) + abs(to.x - $1) }!
        let a = V3(lane, 0, from.z), b = V3(lane, 0, to.z); return !blocked(from, b) ? b : a
    }
    /// The nearest thing on the list that is ready to pick
    func ripe(_ p: V3, within d: Float = 1.25) -> Int? { crops.indices.filter { crops[$0].ripe && needs(crops[$0].kind) && simd_distance(crops[$0].at, p) < d }.min { simd_distance(crops[$0].at, p) < simd_distance(crops[$1].at, p) } }
    /// What a finger points at: the crop closest to the line from the camera
    func touched(_ o: V3, _ d: V3) -> Int? { crops.indices.filter { crops[$0].ripe && Self.off(crops[$0].home + V3(0, 0.3, 0), o, d) < 0.6 }.min { Self.off(crops[$0].home + V3(0, 0.3, 0), o, d) < Self.off(crops[$1].home + V3(0, 0.3, 0), o, d) } }
    static func off(_ p: V3, _ o: V3, _ d: V3) -> Float { let v = p - o; return simd_length(v - d * simd_dot(v, d)) }
    /// An egg to take, whether it is on the list or not
    func egg(_ p: V3) -> Int? { crops.indices.filter { crops[$0].kind == .egg && crops[$0].ripe && simd_distance(crops[$0].at, p) < 1.3 }.min { simd_distance(crops[$0].at, p) < simd_distance(crops[$1].at, p) } }
    func hold(_ i: Int) { crops[i].held = true }
    /// It is in the basket now
    func drop(_ i: Int) {
        let c = crops[i], k = heaped, a = Float(k) * 2.4, r: Float = k < 7 ? 0.27 * sqrt(Float(k) / 6) : 0.14, n = c.fruit.clone(); got[c.kind, default: 0] += 1; heaped += 1
        let vine = c.kind == .tomato // its tomatoes hang high and far apart: closer together, and down into the basket
        n.simdScale = vine ? V3(0.5, 0.26, 0.5) : V3(repeating: 0.62); n.simdEulerAngles = V3(0, a, 0); n.simdPosition = V3(cos(a) * r * (vine ? 0.7 : 1), (k < 7 ? 0.22 : 0.4) + (vine ? 0.04 : 0), sin(a) * r * (vine ? 0.7 : 1)); basket.add(n); free(i, gone: true)
    }
    /// Back on its plant, or growing again
    func free(_ i: Int, gone: Bool) { crops[i].held = false; crops[i].fruit.simdPosition = crops[i].home; crops[i].fruit.simdEulerAngles = .zero; if gone { crops[i].grown = 0; crops[i].wait = 14; crops[i].fruit.isHidden = true } else { crops[i].fruit.simdScale = .one } }
    func grow(_ dt: Float, _ t: Float, target: Int?) {
        for i in young.indices where grown[i] >= 0 && grown[i] < 1 { grown[i] = min(1, grown[i] + dt * 1.1); let g = grown[i]; young[i].simdScale = V3(repeating: max(0.05, g + sin(g * .pi) * 0.25) * 0.62) }
        for i in young.indices where wet[i] { young[i].simdScale = damp(young[i].simdScale, V3(repeating: 0.95), 3, dt) }
        for i in crops.indices { let c = crops[i]; if c.held || c.row >= 0 && !wet[c.row] { continue }
            if c.wait > 0 { crops[i].wait -= dt } else if c.grown < 1 { let g = min(1, c.grown + dt * 0.7); crops[i].grown = g; c.fruit.isHidden = false; c.fruit.simdScale = V3(repeating: max(0.05, g)) } else { c.fruit.simdScale = V3(repeating: i == target ? 1.12 + sin(t * 7) * 0.1 : 1) } }
        if let i = target { mark.isHidden = false; mark.simdPosition = crops[i].home + V3(0, crops[i].kind == .tomato ? 0.6 : 0.25, -0.12) } else { mark.isHidden = true }
    }
}
