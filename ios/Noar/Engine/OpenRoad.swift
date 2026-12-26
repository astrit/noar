import SceneKit

/// Everything he sees and meets while driving. The country is built in squares of 80 m, away from the drawing thread, and only around the car.
final class OpenRoad {
    struct Goal { var key: String, name: String, icon: String, line: String }
    static let goals = [
        Goal(key: "school", name: "School", icon: "🏫", line: "This is the school of Gurrakoc. In Albanian, school is shkolla!"),
        Goal(key: "church", name: "Church", icon: "⛪️", line: "And this is the church, kisha. In our village everybody is a good neighbour."),
        Goal(key: "fuel", name: "Petrol", icon: "⛽️", line: "Full tank, please! A car needs petrol like you need breakfast."),
        Goal(key: "pitch", name: "Football", icon: "⚽️", line: "The football pitch! Uncle Astrit played here when he was small."),
        Goal(key: "market", name: "Market", icon: "🛒", line: "The market, tregu! Peppers for Grandmother Marta, please."),
        Goal(key: "istog", name: "Istog", icon: "🏙️", line: "We made it to Istog! Here is the town park, and across the road is the town hall."),
        Goal(key: "trout", name: "Fish", icon: "🐟", line: "Fresh trout! The river here is so cold and clean that the fish love it."),
        Goal(key: "spring", name: "Spring", icon: "💧", line: "This is the spring of Istog. The whole river comes out of the mountain, right here!"),
        Goal(key: "home", name: "Home", icon: "🏡", line: "Home again! Very well driven, Noar. Grandmother is waiting for us.")]
    enum Hit { case coin, car(Float), honk, arrived(Goal), none }
    let root = SCNNode(), map = RoadMap.shared
    private(set) var goal: Goal?, route: [V3] = [], left: Float = 0
    private var along: [Float] = [], step = 0, think: Float = 0
    private static let size: Float = 75, view: Float = 330
    private typealias Cell = SIMD2<Int32>
    private var made: [Cell: SCNNode] = [:], busy: Set<Cell> = [], ready: [(Cell, SCNNode)] = [], roadsIn: [Cell: [(Int, Int)]] = [:], thingsIn: [Cell: [Int]] = [:], nodesIn: [Cell: [Int]] = [:], buildsIn: [Cell: [Int]] = [:], trisIn: [Cell: [(Int, Int)]] = [:], waterIn: [Cell: [(Int, Int)]] = [:]
    private let lock = NSLock(), work = DispatchQueue(label: "noar.road", qos: .userInitiated)
    private var marks: [SCNNode] = [], beam = SCNNode(), coins: [(slot: Int, node: SCNNode)] = [], slots: [V3] = [], taken: Set<Int> = [], puffs: [(node: SCNNode, age: Float, go: V3)] = [], puff = 0, smoke: Float = 0, r = Rand(41), signs: [(V3, Float, String, Bool)] = []
    private struct Other { var node: SCNNode, kind: Int, road = 0, s: Float = 0, dir: Float = 1, speed: Float = 0, at = V3.zero, yaw: Float = 0, stun: Float = 0, off = V3.zero, wait: Float = 0, fed = 0, live = false }
    private var others: [Other] = [], thin: [SCNNode] = []

    init() {
        for (i, r) in map.roads.enumerated() { for k in 0..<r.p.count - 1 { roadsIn[Self.cell((r.p[k] + r.p[k + 1]) / 2), default: []].append((i, k)) }
            do { for s in stride(from: Float(22), to: r.length - 12, by: 46) { slots.append(map.point(i, s, dir: slots.count % 2 == 0 ? 1 : -1, off: RoadMap.lane).p) } } }
        for (i, n) in map.nodes.enumerated() { nodesIn[Self.cell(n), default: []].append(i) }; for (i, t) in map.things.enumerated() { thingsIn[Self.cell(t.p), default: []].append(i) }
        for (i, h) in map.builds.enumerated() { buildsIn[Self.cell(h.mid), default: []].append(i) }
        for (i, a) in map.areas.enumerated() { for k in stride(from: 0, to: a.tris.count, by: 3) { let q = (a.tris[k] + a.tris[k + 1] + a.tris[k + 2]) / 3; trisIn[Self.cell(V3(q.x, 0, q.y)), default: []].append((i, k)) } }
        for (i, l) in map.water.enumerated() { for k in 0..<max(0, l.count - 1) { let q = (l[k] + l[k + 1]) / 2; waterIn[Self.cell(V3(q.x, 0, q.y)), default: []].append((i, k)) } }
        // signs along the way to Istog
        if let e = map.places["istog"] { let way = map.route(from: V3(8.8, 0, 20), to: e), all = zip(way, way.dropFirst()).reduce(Float(0)) { $0 + simd_distance($1.0, $1.1) }; var s: Float = 0, k = 0; let want: [(Float, String, Bool)] = [(262, "Dajt", false), (440, "Gurrakoc", true), (900, "Istog", false), (1700, "Istog", false), (2600, "Istog", false), (all - 420, "Istog", true)]
            for (a, b) in zip(way, way.dropFirst()) { let l = simd_distance(a, b); while k < want.count, s + l >= want[k].0 { let d = simd_normalize(b - a), q = a + d * (want[k].0 - s), km = max(1, Int(((all - want[k].0) / 500).rounded())); for o in stride(from: Float(5.6), to: 9, by: 0.5) { let p = q + V3(-d.z, 0, d.x) * o; if map.gap(p.x, p.z) > 1.6 { signs.append((p, atan2(-d.x, -d.z), want[k].2 || k == 0 ? want[k].1 : "Istog  \(km) km", want[k].2)); break } }; k += 1 }; s += l } }
        signs.append((V3(30, 0, 30.6), -.pi / 2, "Klina", false))
        let gold = Mats.named("way") { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = hex(0xffc21f).ui; m.transparency = 0.9; m.isDoubleSided = true; m.writesToDepthBuffer = false; return m }
        for _ in 0..<7 { let b = Build(); for q in [Float(-1), 1] { let a = V3(0, 0, 1.1), e = V3(q * 1.05, 0, 0), d = V3(0, 0, -0.75); if q > 0 { b.quad(gold, a + d, e + d, e, a) } else { b.quad(gold, e + d, a + d, a, e) } }; let n = b.node(); n.childNodes.forEach { $0.renderingOrder = 2 }; n.isHidden = true; marks.append(n); root.add(n) }
        let light = Mats.named("beam") { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = hex(0xffd24a).ui; m.transparency = 0.34; m.blendMode = .add; m.isDoubleSided = true; m.writesToDepthBuffer = false; return m }
        for (a, h) in [(CGFloat(4.6), CGFloat(1.1)), (4.0, 3), (1.1, 46)] { let c = SCNTube(innerRadius: a - 0.05, outerRadius: a, height: h); c.radialSegmentCount = 30; c.materials = [light]; let n = SCNNode(geometry: c); n.simdPosition.y = Float(h) / 2; n.castsShadow = false; beam.add(n) }; beam.isHidden = true; root.add(beam)
        for _ in 0..<14 { let n = Kit.node("scarab_lo", scale: 1.6, shadow: false); n.isHidden = true; coins.append((-1, n)); root.add(n) }
        let dust = Mats.named("glow puff") { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = Mats.image("p_smoke", "png"); m.multiply.contents = hex(0xe6e2da).ui; m.writesToDepthBuffer = false; return m }
        for _ in 0..<18 { let n = Kit.card(1, 1, dust); n.isHidden = true; puffs.append((n, 9, .zero)); root.add(n) }
        let paint = [0xc62828, 0xf2f2ee, 0x2c5aa0, 0xd9a21b, 0x8d959c, 0x2f7d4f, 0xe8e4da, 0x7c2f3c, 0x3aa0c0, 0xf2f2ee].map { hex(UInt32($0)) }
        for i in 0..<8 { let k = [0, 1, 0, 2, 1, 0, 3, 1][i], n = Street.car(k, paint[i]); n.isHidden = true; others.append(Other(node: n, kind: k)); root.add(n) }
    }
    private static func cell(_ p: V3) -> Cell { Cell(Int32(((p.x + 394) / size).rounded(.down)), Int32(((p.z + 74) / size).rounded(.down))) }
    /// Where VisitStage has its own grass
    private static func own(_ c: Cell) -> Bool { c.x >= 0 && c.x < 7 && (c.y == 0 || c.y == 1) || c.x >= 5 && c.x < 7 && c.y == -1 }

    // MARK: building the country
    private static let near: [String: SCNGeometry] = { // the sculpted plants close by, simple ones further away, none in the haze
        var d: [String: SCNGeometry] = [:]
        for k in ["pine", "tree", "bush", "hay", "sheep"] {
            let g = Kit.geo(k).copy() as! SCNGeometry, tall = k == "pine" || k == "tree"; g.materials = Kit.geo(k).materials
            g.levelsOfDetail = [SCNLevelOfDetail(geometry: Kit.rough(k, tall ? 15 : 9), worldSpaceDistance: tall ? 34 : 20), SCNLevelOfDetail(geometry: Kit.rough(k, tall ? 7 : 5), worldSpaceDistance: 95), SCNLevelOfDetail(geometry: nil, worldSpaceDistance: tall ? 260 : 120)]; d[k] = g }
        return d }()
    private func build(_ c: Cell) -> SCNNode {
        let n = SCNNode(), b = Brush(), x0 = Float(c.x) * Self.size - 394, z0 = Float(c.y) * Self.size - 74, m = map; var kids: [SCNNode] = []
        if !Self.own(c) { b.b.terrain(Village.grass, x0: x0, x1: x0 + Self.size, z0: z0 + Self.size, z1: z0, nx: 16, nz: 16, uv: 5) { m.grass($0, $1) } }
        let gray = [hex(0x4b4d53), hex(0x5a5a5c), hex(0x67645f)], white = hex(0xf4f4f0), dirt = hex(0xa99a7c), walk = hex(0x96928a)
        for (i, k) in roadsIn[c] ?? [] {
            let r = m.roads[i], a = r.p[k], e = r.p[k + 1], u = r.side[k], v = r.side[k + 1], busyA = m.links[r.a].count > 2 || r.a == r.b, busyB = m.links[r.b].count > 2, s = r.at[k]
            func h(_ p: V3, _ n: V3, _ o: Float, _ y: Float) -> V3 { let q = p + n * o; return V3(q.x, m.tar(q.x, q.z) + y, q.z) }
            func strip(_ col: V3, _ o0: Float, _ o1: Float, _ y0: Float, _ y1: Float) { b.quad(col, h(a, u, o0, y0), h(a, u, o1, y1), h(e, v, o1, y1), h(e, v, o0, y0)) } // o1 is further right
            strip(gray[r.kind], -r.half, r.half, Float(2 - r.kind) * 0.006, Float(2 - r.kind) * 0.006); if m.town((a.x + e.x) / 2, (a.z + e.z) / 2) > 0.9 { for q in [Float(-1), 1] { let o0 = q * r.half, o1 = q * (r.half + 2.2); strip(walk, min(o0, o1), max(o0, o1), -0.02, -0.02) } } else { strip(dirt, r.half, r.half + 2.2, 0, -0.5); strip(dirt, -r.half - 2.2, -r.half, -0.5, 0) }
            if k % 5 == 2, m.town(a.x, a.z) > 0.9 { let o: Float = (k / 5) % 2 == 0 ? 1 : -1, q = a + u * o * (r.half + 1.7); if m.gap(q.x, q.z) > 1.5, m.keep(q, 0.5, car: false) == q { b.at(V3(q.x, m.tar(q.x, q.z), q.z), atan2(-u.x * o, -u.z * o)); b.round(hex(0x3c4248), 0, 0, 0.09, 0.06, -0.3, 6.2, 6); b.box(hex(0x3c4248), V3(-0.05, 6.1, 0), V3(0.05, 6.2, 1.5), under: true); b.box(hex(0xf7efd2), V3(-0.12, 6.02, 1.1), V3(0.12, 6.12, 1.75), under: true); b.at(.zero) } }
            if r.kind < 2, !(busyA && s < 9), !(busyB && r.length - r.at[k + 1] < 9) { for o in [-r.half + 0.28, r.half - 0.42] { strip(white, o, o + 0.14, 0.03, 0.03) }; if k % 2 == 0 { strip(white, -0.08, 0.08, 0.03, 0.03) } }
            // a wooden pole now and then
            if r.kind == 0, k % 7 == 3, m.town(a.x, a.z) < 0.9 { let q = a + u * (r.half + 2.4); if m.gap(q.x, q.z) > 1.8, m.keep(q, 0.6, car: false) == q { let y = m.grass(q.x, q.z); b.at(V3(q.x, y, q.z), atan2(e.x - a.x, e.z - a.z)); b.round(hex(0x6f553c), 0, 0, 0.14, 0.1, -0.5, 7.6, 6); b.box(hex(0x6f553c), V3(-0.9, 6.9, -0.06), V3(0.9, 7.05, 0.06), under: true); b.at(.zero) } }
        }
        for i in nodesIn[c] ?? [] { let l = m.links[i]; guard let k = l.map({ m.roads[$0].kind }).min(), let w = l.map({ m.roads[$0].half }).max() else { continue }; let p = m.nodes[i], y: Float = 0.013; func v(_ a: Float) -> V3 { let q = p + V3(cos(a), 0, sin(a)) * w; return V3(q.x, m.tar(q.x, q.z) + y, q.z) }
            for j in 0..<14 { let a = Float(j) / 14 * 2 * .pi, e = Float(j + 1) / 14 * 2 * .pi, o = V3(p.x, m.tar(p.x, p.z) + y, p.z); b.quad(gray[k], v(e), v(a), o, o + V3(0, 0, 0.001)) } }
        for i in thingsIn[c] ?? [] { let t = m.things[i], p = V3(t.p.x, m.grass(t.p.x, t.p.z), t.p.z)
            if let g = Self.near[t.kind] { let q = SCNNode(geometry: g), k: Float = [1.5, 1.05, 1, 1.05, 0.95][["pine", "tree", "bush", "hay", "sheep"].firstIndex(of: t.kind)!] * (0.85 + 0.45 * abs(sin(t.p.x * 1.7 + t.p.z))); q.simdPosition = p - V3(0, 0.06, 0); q.simdEulerAngles.y = t.yaw * 3; if t.kind == "tree" || t.kind == "pine" { q.name = "tree" }; q.simdScale = V3(repeating: t.kind == "hay" || t.kind == "sheep" ? 1 : k); kids.append(q); continue }
            if t.kind == "car" { b.at(V3(p.x, m.tar(p.x, p.z) - 0.02, p.z), t.yaw); Street.car([0, 1, 0, 1, 2][i % 5], [hex(0xc62828), hex(0xf2f2ee), hex(0x2c5aa0), hex(0x8d959c), hex(0x26282c), hex(0x2f7d4f)][i % 6], b); b.at(.zero); continue }
            if t.kind == "island" { let y = m.tar(p.x, p.z); b.at(V3(p.x, y, p.z)); b.round(hex(0xd8d4ca), 0, 0, t.yaw, t.yaw - 0.15, -0.2, 0.2, 24); b.dome(hex(0x5f9e48), 0, 0, t.yaw - 0.15, 0.2, 0.5, 24); for k in 0..<12 { let a = Float(k) / 12 * 2 * .pi; b.round([hex(0xe04050), hex(0xf4c030), hex(0xf4f0ea)][k % 3], cos(a) * t.yaw * 0.55, sin(a) * t.yaw * 0.55, 0.22, 0.05, 0.5, 0.95, 6) }; b.at(.zero); continue }
            b.at(p, t.yaw); let base = V3(p.x, p.y, p.z), y = t.yaw
            if t.kind == "house" { Street.house(b, i &* 7 + 3) } else if t.kind == "flat" { Street.flat(b, i &* 5 + 1) } else { Street.place(b, t.kind, n) { q, v in q.simdPosition = base + V3(v.x * cos(y) + v.z * sin(y), v.y, v.z * cos(y) - v.x * sin(y)); q.simdEulerAngles.y = y; kids.append(q) } }; b.at(.zero) }
        for i in buildsIn[c] ?? [] { let h = m.builds[i]; Street.block(b, h, m.tar(h.mid.x, h.mid.z) - 0.06) { q, v, y in q.simdPosition = v; q.simdEulerAngles.y = y; kids.append(q) } }
        for (i, k) in trisIn[c] ?? [] { let a = m.areas[i], (col, y): (V3, Float) = ["park": (hex(0x6fae4e), -0.075), "pave": (hex(0xa39c90), -0.065), "lot": (hex(0x77777c), -0.05), "pitch": (hex(0x3f9a45), -0.04)][a.kind] ?? (dirt, -0.07); func v(_ q: SIMD2<Float>) -> V3 { V3(q.x, m.tar(q.x, q.y) + y, q.y) }; let e = v(a.tris[k + 2]); b.quad(col, v(a.tris[k]), v(a.tris[k + 1]), e, e + V3(0, 0, 0.001)) }
        if let l = waterIn[c] { let w = Build(); for (i, k) in l { let q = m.water[i], e = q[k], f = q[k + 1]; func side(_ j: Int) -> SIMD2<Float> { let d = simd_normalize(q[min(j + 1, q.count - 1)] - q[max(j - 1, 0)]); return SIMD2(-d.y, d.x) * 3.6 }; func v(_ p: SIMD2<Float>) -> V3 { V3(p.x, m.tar(p.x, p.y) - 0.75, p.y) }; let s = side(k), t = side(k + 1); w.quad(Mats.water, v(e - s), v(e + s), v(f + t), v(f - t), uv: 4) }; kids.append(w.node()) }
        for q in m.bridges where Self.cell(q.p) == c { b.at(V3(q.p.x, m.tar(q.p.x, q.p.z), q.p.z), q.yaw); for o in [Float(-1), 1] { let x = o * (q.half + 2.3); b.box(hex(0xbab3a5), V3(x - 0.15, -1.6, -3.6), V3(x + 0.15, 0.85, 3.6)) }; b.at(.zero) }
        for (p, a, t, big) in signs where Self.cell(p) == c { let y = m.grass(p.x, p.z), q = Street.plate(t, big ? 3 : 2.7, 0.72, bg: big ? .one : hex(0x1d5fa8), ink: big ? hex(0x15161a) : .one); q.simdPosition = V3(p.x, y + 2.3, p.z); q.simdEulerAngles.y = a; kids.append(q); b.at(V3(p.x, y, p.z), a); for x in [Float(-1), 1] { b.box(hex(0x8c9096), V3(x - 0.05, -0.5, -0.09), V3(x + 0.05, 2.6, -0.03)) }; b.at(.zero) }
        let g = b.b.node(shadow: true); for q in g.childNodes where q.geometry?.firstMaterial?.name?.contains("grass") == true { q.castsShadow = false }; n.add(g); for k in kids { n.add(k) }; return n
    }
    /// Asks for the squares around `p` and forgets the far ones
    private func country(_ p: V3) {
        for (c, n) in lock.withLock({ let q = ready.prefix(2); ready.removeFirst(q.count); return Array(q) }) { busy.remove(c); made[c] = n; root.add(n) }
        func dist(_ c: Cell) -> Float { let x = (Float(c.x) + 0.5) * Self.size - 394 - p.x, z = (Float(c.y) + 0.5) * Self.size - 74 - p.z; return (x * x + z * z).squareRoot() }
        for (c, n) in made { let d = dist(c); if d > Self.view + 150 { n.removeFromParentNode(); made[c] = nil } else { n.isHidden = d > Self.view + 45 } }
        let o = Self.cell(p), k = Int32(Self.view / Self.size) + 1; var want: [Cell] = []
        for x in -k...k { for y in o.y - k...o.y + k { let c = Cell(o.x + x, y); if made[c] == nil, !busy.contains(c), dist(c) < Self.view { want.append(c) } } }
        for c in want.sorted(by: { dist($0) < dist($1) }).prefix(max(0, 8 - busy.count)) { busy.insert(c); work.async { [weak self] in guard let self else { return }; let n = build(c); lock.withLock { self.ready.append((c, n)) } } }
    }
    /// True once the ground right around him is there
    func solid(_ p: V3) -> Bool { made[Self.cell(p)] != nil }

    // MARK: the way
    func head(for key: String?, from p: V3) { goal = Self.goals.first { $0.key == key }; step = 0; think = 0; plan(p) }
    private func target(_ g: Goal) -> V3 { g.key == "home" ? V3(8.8, 0, 17) : map.places[g.key] ?? V3(8.8, 0, 17) }
    private func plan(_ p: V3) { guard let g = goal else { route = []; left = 0; return }; route = map.route(from: p, to: target(g)); step = 0; along = [0]; for (a, b) in zip(route, route.dropFirst()) { along.append(along.last! + simd_distance(a, b)) } }
    private func spot(_ s: Float) -> (V3, V3) { guard route.count > 1 else { return (route.first ?? .zero, V3(0, 0, 1)) }; let i = min(max((along.firstIndex { $0 >= s } ?? along.count - 1) - 1, 0), route.count - 2), d = simd_normalize(route[i + 1] - route[i] + V3(0, 0, 0.0001)); return (lerp(route[i], route[i + 1], clamp01((s - along[i]) / max(along[i + 1] - along[i], 0.001))), d) }
    /// Where on the way he is, and how far from it
    private func progress(_ p: V3) -> (Float, Float) {
        var best: (Float, Float) = (0, 1e9); for i in max(0, step - 3)..<min(max(route.count - 1, 0), step + 24) where i + 1 < route.count { let a = route[i], e = route[i + 1] - a, l = max(simd_length(e), 0.001), u = clamp01(((p.x - a.x) * e.x + (p.z - a.z) * e.z) / (l * l)), q = a + e * u, d = simd_length(SIMD2(q.x - p.x, q.z - p.z)); if d < best.1 { best = (along[i] + u * l, d); step = i } }; return best
    }
    /// Trees between the camera and the car become see-through
    func clearView(_ eye: V3, _ car: V3, _ on: Bool) {
        for n in thin { n.opacity = 1 }; thin = []; guard on else { return }; let o = Self.cell(car), d = V3(car.x - eye.x, 0, car.z - eye.z), l = max(simd_length(d), 0.1)
        for x in -1...1 as ClosedRange<Int32> { for y in -1...1 as ClosedRange<Int32> { for n in made[Cell(o.x + x, o.y + y)]?.childNodes ?? [] where n.name == "tree" { let q = n.simdPosition, v = V3(q.x - eye.x, 0, q.z - eye.z), a = simd_dot(v, d) / l; if a > -3, a < l + 1, abs(v.x * d.z - v.z * d.x) / l < 2.6 { n.opacity = 0.22; thin.append(n) } } } }
    }
    func update(_ dt: Float, _ t: Float, car: Merc, driving: Bool, _ me: V3) -> [Hit] {
        var out: [Hit] = []; country(me)
        // the way on the ground, and the light at its end
        if let g = goal, driving, car.out || g.key != "home" { think -= dt; let p = car.pos; if route.count < 2 { if think <= 0 { think = 1; plan(p) } } else { let (s, d) = progress(p); left = along.last! - s; if d > 14, think <= 0 { think = 0.8; plan(p) }
                let first = ((s + 13) / 10).rounded(.up) * 10; for (i, n) in marks.enumerated() { let a = first + Float(i) * 10; n.isHidden = a > along.last! - 3; if !n.isHidden { let (q, d) = spot(a), w = q + V3(-d.z, 0, d.x) * RoadMap.lane; n.simdPosition = V3(w.x, map.tar(w.x, w.z) + 0.07, w.z); n.simdOrientation = simd_quatf(from: V3(0, 0, 1), to: simd_normalize(V3(d.x, map.tar(q.x + d.x, q.z + d.z) - map.tar(q.x, q.z), d.z) + V3(0.0001, 0, 0))) } } }
            let e = target(g); beam.isHidden = false; beam.simdPosition = V3(e.x, map.tar(e.x, e.z), e.z); beam.simdScale = V3(1 + 0.05 * sin(t * 3), 1, 1 + 0.05 * sin(t * 3)); if simd_length(SIMD2(e.x - p.x, e.z - p.z)) < 8 { out.append(.arrived(g)); goal = nil; route = [] }
        } else { beam.isHidden = true; marks.forEach { $0.isHidden = true } }
        // coins on the right side of the road
        for i in coins.indices { let (s, n) = coins[i]; if s >= 0 { let p = slots[s]; n.simdEulerAngles.y = t * 2.2; if driving ? car.distance(p) < 1.5 : simd_length(SIMD2(p.x - me.x, p.z - me.z)) < 1 { taken.insert(s); coins[i].slot = -1; n.isHidden = true; out.append(.coin) } else if simd_distance(V3(p.x, 0, p.z), V3(me.x, 0, me.z)) > 150 { coins[i].slot = -1; n.isHidden = true } } }
        if let i = coins.firstIndex(where: { $0.slot < 0 }) { let on = Set(coins.map(\.slot)); var best = -1, m: Float = 130; for (k, p) in slots.enumerated() where !taken.contains(k) && !on.contains(k) { let d = simd_length(SIMD2(p.x - me.x, p.z - me.z)); if d < m { m = d; best = k } }; if best >= 0 { let p = slots[best]; coins[i].slot = best; coins[i].node.isHidden = false; coins[i].node.simdPosition = V3(p.x, map.tar(p.x, p.z) + 0.85, p.z) } }
        // dust and smoke from the tyres
        smoke -= dt; if driving, smoke <= 0, car.slip > 2.4 || car.grass && abs(car.speed) > 5 { smoke = 0.05; let q = car.at(V3(puff % 2 == 0 ? 0.75 : -0.75, 0.25, -1.5)); puffs[puff] = (puffs[puff].node, 0, V3(car.vel.x * 0.15, 0.7, car.vel.z * 0.15)); puffs[puff].node.simdPosition = q; puff = (puff + 1) % puffs.count }
        for i in puffs.indices where puffs[i].age < 1 { puffs[i].age += dt * 1.5; let k = puffs[i].age, n = puffs[i].node; n.isHidden = k >= 1; n.simdPosition += puffs[i].go * dt; n.simdScale = V3(repeating: 0.6 + k * 2); n.opacity = CGFloat(0.5 * (1 - k)) }
        out += traffic(dt, car, driving, me); return out
    }
    // MARK: the others on the road
    private func traffic(_ dt: Float, _ car: Merc, _ driving: Bool, _ me: V3) -> [Hit] {
        var out: [Hit] = []
        for i in others.indices {
            var o = others[i]; let away = o.live ? simd_length(SIMD2(o.at.x - me.x, o.at.z - me.z)) : 999
            if away > 270 { // comes back somewhere on the road, out of sight
                o.live = false; o.node.isHidden = true; others[i] = o; let a = r.next() * 2 * .pi, d = r.range(150, 235), q = me + V3(cos(a), 0, sin(a)) * d
                guard r.chance(0.2), let s = map.near(q.x, q.z), s.d < 60, map.roads[s.road].kind < 2 || o.kind < 2 && r.chance(0.2), simd_length(SIMD2(s.p.x - me.x, s.p.z - me.z)) > 130, map.roads[s.road].name != "Rruga e Noarit", !others.contains(where: { $0.live && simd_distance($0.at, s.p) < 45 }) else { continue }
                o.road = s.road; o.s = s.s; o.dir = r.chance(0.5) ? 1 : -1; o.live = true; o.speed = 8; o.stun = 0; o.off = .zero; o.wait = 0; let p = map.point(o.road, o.s, dir: o.dir, off: RoadMap.lane); o.at = p.p; o.yaw = atan2(p.d.x, p.d.z); o.node.isHidden = false }
            let road = map.roads[o.road], end = o.dir > 0 ? road.length - o.s : o.s, node = o.dir > 0 ? road.b : road.a, f = V3(sin(o.yaw), 0, cos(o.yaw))
            var want: Float = [17, 13, 8][road.kind]; if o.kind == 3 { want *= 0.8 }; if end < 22, map.links[node].count > 2 { want = min(want, 8) }
            let ahead = map.point(o.road, o.s + o.dir * 14, dir: o.dir).d; want *= lerp(0.45, 1, clamp01((simd_dot(ahead, f) - 0.6) / 0.38))
            func block(_ p: V3, _ long: Float) { let d = V3(p.x - o.at.x, 0, p.z - o.at.z), a = simd_dot(d, f), l = abs(d.x * f.z - d.z * f.x); if a > 0, a < 22, l < 2.0 { want = min(want, max(0, (a - long) * 0.9)) } }
            // of two cars that cross, one goes first
            for k in others.indices where k != i && others[k].live && o.wait >= 0 { let e = V3(sin(others[k].yaw), 0, cos(others[k].yaw)), c = simd_dot(e, f); if c > 0.6 || c > -0.6 && k < i { block(others[k].at, 7 + (o.kind == 3 ? 3 : 0)) } }
            if driving || car.out { block(car.pos, 6.5 + (o.kind == 3 ? 3 : 0)) }; if !driving { block(me, 5) }
            if o.wait < 0 { o.wait = min(0, o.wait + dt) } else if want < 0.5 { o.wait += dt; if o.wait > 3.5 { o.wait = -4; o.fed += 1; if away < 30, driving, o.fed == 1 { out.append(.honk) }; if o.fed > 1 { o.fed = 0; o.dir *= -1 } } } else { o.wait = 0; o.fed = 0 }
            if o.stun > 0 { o.stun -= dt; want = 0 }; o.speed += min(max(want - o.speed, -9 * dt), 3 * dt); o.s += o.dir * o.speed * dt; o.off *= exp(-0.8 * dt)
            if o.dir > 0 ? o.s >= road.length : o.s <= 0 { // a junction: any way but back
                let ways = map.links[node].filter { $0 != o.road && map.roads[$0].name != "Rruga e Noarit" }, big = ways.filter { map.roads[$0].kind < 2 }
                if let n = (big.isEmpty || r.chance(0.2) ? ways : big).randomElement() { let q = map.roads[n]; o.road = n; o.dir = q.a == node ? 1 : -1; o.s = o.dir > 0 ? 0 : q.length } else if away > 90 { o.live = false; o.node.isHidden = true; others[i] = o; continue } else { o.dir *= -1 } }
            let p = map.point(o.road, o.s, dir: o.dir, off: RoadMap.lane), goal = p.p + o.off; let was = o.at; o.at = damp(V3(o.at.x, 0, o.at.z), V3(goal.x, 0, goal.z), 7, dt); let m = o.at - V3(was.x, 0, was.z), face = simd_length(m) > 0.02 && o.stun <= 0 ? atan2(m.x, m.z) : o.yaw; o.yaw += remainder(face - o.yaw, 2 * .pi) * (1 - exp(-6 * dt)); o.at.y = map.tar(o.at.x, o.at.z)
            // two cars touch: both are pushed, both stop for a moment, nobody is hurt
            if away < 14, driving || car.out { let l: Float = o.kind == 3 ? 3.4 : 1.25; for a in o.kind == 3 ? [-l, -1.1, 1.1, l] : [-l, l] { for b in [Float(-1.3), 1.3] { let q = o.at + f * a, c = car.at(V3(0, 0, b)), d = V3(c.x - q.x, 0, c.z - q.z), n = simd_length(d), min: Float = o.kind == 3 ? 2.15 : 1.9
                if n < min, n > 0.01 { let u = d / n, hit = -simd_dot(car.vel - f * o.speed, u); car.shove(u * (min - n) * 0.6, hit > 0 ? u * hit * 0.8 : .zero); o.off -= u * (min - n) * 0.4 + (hit > 1 ? u * Swift.min(hit, 14) * 0.09 : .zero); if hit > 1.2 { o.speed = 0; o.stun = 1.6; out.append(.car(hit)) } } } } }
            o.node.simdPosition = o.at; let slope = atan2(map.tar(o.at.x + f.x * 2, o.at.z + f.z * 2) - map.tar(o.at.x - f.x * 2, o.at.z - f.z * 2), 4); o.node.simdEulerAngles = V3(-slope, o.yaw, 0); others[i] = o
        }
        return out
    }
    #if DEBUG
    var state: String { "squares \(made.count) cars \(others.filter(\.live).count)" }
    /// Drives the way by himself
    func auto(_ car: Merc) -> Merc.Pedals {
        var p = Merc.Pedals(); if car.pos.z < 15, car.pos.x > -20 { let to = V3(8.8, 0, car.pos.z + 6), a = remainder(atan2(to.x - car.pos.x, 6) - car.yaw, 2 * .pi); p.steer = min(max(-a * 2.4, -1), 1); p.gas = car.speed < 6 ? 0.7 : 0; return p }
        guard route.count > 1 else { p.brake = car.speed > 0.5 ? 1 : 0; return p }
        let (s, _) = progress(car.pos), v = max(car.speed, 0); func aim(_ d: Float) -> Float { let (q, d) = spot(s + d), w = q + V3(-d.z, 0, d.x) * RoadMap.lane - car.pos; return remainder(atan2(w.x, w.z) - car.yaw, 2 * .pi) }
        p.steer = min(max(-aim(3.6 + v * 0.5) * (2.2 + v * 0.16), -1), 1); var top: Float = 25; for d in stride(from: Float(0), through: 56, by: 7) { let (_, a) = spot(s + d), (_, b) = spot(s + d + 8); let k = acos(min(1, simd_dot(a, b))) / 8; top = min(top, max(3.4, (3.2 / max(k, 0.001) + d * 7).squareRoot())) }
        for o in others where o.live { let d = o.at - car.pos, a = simd_dot(d, car.ahead), l = abs(d.x * car.ahead.z - d.z * car.ahead.x); if a > 0, a < 34, l < 2, o.fed == 0 { top = min(top, max(0, (a - 8) * 0.8)) } }
        if v < top { p.gas = min(1, (top - v) * 0.5) } else if v > top + 1 { p.brake = min(1, (v - top) * 0.6) }; return p
    }
    #endif
}
