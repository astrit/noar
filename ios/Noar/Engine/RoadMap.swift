import SceneKit

/// The real roads of Gurrakoc and the way to Istog, half as long as in reality. Made by Tools/Map from OpenStreetMap; north is -x, west is +z.
/// In front of the family's yard: to the right (-x) past Dajt to Gurrakoc, to the left (+x) towards Klina. That stretch is made up. Nothing in here changes after loading, so every thread may read it.
final class RoadMap {
    struct Road { var a: Int, b: Int, kind: Int, name: String, p: [V3], side: [V3], at: [Float], half: Float; var length: Float { at.last! } }
    struct Thing { var kind: String, p: V3, yaw: Float }
    struct Solid { var x: Float, z: Float, hx: Float, hz: Float, c: Float = 1, s: Float = 0, r: Float = 0 } // a turned box, or a circle when r > 0
    struct Building { var p: [SIMD2<Float>], tris: [Int], floors: Int, kind: Int, front: Set<Int>, seed: Int, says: [String], hip: [SIMD2<Float>], mid: V3 } // the outline, clockwise seen from above
    struct Area { var kind: String, tris: [SIMD2<Float>] }
    struct Town { var c: SIMD2<Float>, r: Float, level: Float }
    struct Spot { var road: Int, s: Float, p: V3, d: Float }
    static let shared = RoadMap()
    static let cell: Float = 24, lane: Float = 1.6
    private(set) var nodes: [V3] = [], links: [[Int]] = [], roads: [Road] = [], places: [String: V3] = [:], things: [Thing] = [], yard = 0, builds: [Building] = [], areas: [Area] = [], towns: [Town] = [], water: [[SIMD2<Float>]] = [], bridges: [(p: V3, yaw: Float, half: Float)] = []
    private var grid: [SIMD2<Int32>: [SIMD2<Int32>]] = [:], blocks: [SIMD2<Int32>: [Solid]] = [:]
    static func key(_ x: Float, _ z: Float) -> SIMD2<Int32> { SIMD2(Int32((x / cell).rounded(.down)), Int32((z / cell).rounded(.down))) }

    private init() {
        guard let u = Bundle.main.url(forResource: "map", withExtension: "json"), let d = try? Data(contentsOf: u), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { Kit.missing.insert("map"); return }
        func f(_ v: Any) -> Float { (v as? NSNumber)?.floatValue ?? 0 }
        nodes = (j["nodes"] as! [[Any]]).map { V3(f($0[0]), 0, f($0[1])) }; yard = j["yard"] as! Int; links = Array(repeating: [], count: nodes.count)
        for (i, r) in (j["roads"] as! [[String: Any]]).enumerated() {
            let q = (r["p"] as! [Any]).map(f), kind = r["c"] as! Int; var p: [V3] = []
            for k in stride(from: 0, to: q.count, by: 2) { let v = V3(q[k], 0, q[k + 1]); if let l = p.last { let n = max(1, Int((simd_distance(l, v) / 6).rounded(.up))); for m in 1..<max(n, 1) { p.append(lerp(l, v, Float(m) / Float(n))) } }; p.append(v) }
            let side = p.indices.map { k -> V3 in let d = p[min(k + 1, p.count - 1)] - p[max(k - 1, 0)]; return simd_normalize(V3(-d.z, 0, d.x)) }; var at: [Float] = [0]; for k in 1..<p.count { at.append(at[k - 1] + simd_distance(p[k], p[k - 1])) }
            let w = Road(a: r["a"] as! Int, b: r["b"] as! Int, kind: kind, name: r["n"] as! String, p: p, side: side, at: at, half: [3.8, 3.3, 3.0][kind]); roads.append(w); links[w.a].append(i); if w.b != w.a { links[w.b].append(i) }
            for k in 0..<p.count - 1 { for u in [Float(0), 0.5, 1] { let c = Self.key(lerp(p[k].x, p[k + 1].x, u), lerp(p[k].z, p[k + 1].z, u)), v = SIMD2(Int32(i), Int32(k)); if grid[c]?.contains(v) != true { grid[c, default: []].append(v) } } }
        }
        for (k, v) in j["places"] as! [String: [Any]] { places[k] = V3(f(v[0]), 0, f(v[1])) }
        things = (j["things"] as! [[Any]]).map { Thing(kind: $0[0] as! String, p: V3(f($0[1]), 0, f($0[2])), yaw: f($0[3])) }
        // the field in front of the yard
        for (k, x, z) in [("tree", -4, 34), ("tree", 27, 48), ("pine", -9, 52), ("pine", 32, 38), ("hay", 21, 36), ("hay", 23.4, 37.6), ("sheep", 19, 45), ("sheep", 22, 47), ("sheep", -3, 45), ("tree", 31, 66), ("pine", -10, 70)] as [(String, Float, Float)] { things.append(Thing(kind: k, p: V3(x, 0, z), yaw: x)) }
        for t in things { block(t) }
        func pairs(_ v: Any?) -> [SIMD2<Float>] { let q = (v as? [Any] ?? []).map(f); return stride(from: 0, to: q.count - 1, by: 2).map { SIMD2(q[$0], q[$0 + 1]) } }
        for t in j["towns"] as? [[Any]] ?? [] { towns.append(Town(c: SIMD2(f(t[0]), f(t[1])), r: f(t[2]), level: wave(f(t[0]), f(t[1])))) }
        for b in j["builds"] as? [[String: Any]] ?? [] { let p = pairs(b["p"]); var c = SIMD2<Float>.zero; for q in p { c += q }; c /= Float(p.count)
            builds.append(Building(p: p, tris: b["t"] as! [Int], floors: b["f"] as! Int, kind: b["k"] as! Int, front: Set(b["e"] as! [Int]), seed: b["n"] as! Int, says: b["s"] as? [String] ?? [], hip: pairs(b["r"]), mid: V3(c.x, 0, c.y)))
            for i in p.indices { let a = p[i], e = p[(i + 1) % p.count], l = simd_distance(a, e), d = (e - a) / l, n = SIMD2(-d.y, d.x), m = max(1, Int((l / 16).rounded(.up))); for k in 0..<m { let u: Float = (Float(k) + 0.5) / Float(m), q: SIMD2<Float> = a + (e - a) * u - n * 0.7; add(Solid(x: q.x, z: q.y, hx: l / Float(m) / 2, hz: 0.7, c: d.x, s: -d.y)) } } }
        areas = (j["areas"] as? [[Any]] ?? []).map { Area(kind: $0[0] as! String, tris: pairs($0[1])) }; water = (j["water"] as? [Any] ?? []).map(pairs)
        for q in j["bridges"] as? [[Any]] ?? [] { let b = (p: V3(f(q[0]), 0, f(q[1])), yaw: f(q[2]), half: f(q[3])), c = cos(b.yaw), s = sin(b.yaw); bridges.append(b); for o in [Float(-1), 1] { let x = o * (b.half + 2.3); add(Solid(x: b.p.x + x * c, z: b.p.z - x * s, hx: 0.15, hz: 3.6, c: c, s: s)) } }
    }
    private func block(_ t: Thing) {
        func box(_ x: Float, _ z: Float, _ hx: Float, _ hz: Float) { let c = cos(t.yaw), s = sin(t.yaw), q = V3(t.p.x + x * c + z * s, 0, t.p.z + z * c - x * s); add(Solid(x: q.x, z: q.z, hx: hx, hz: hz, c: c, s: s)) }
        switch t.kind {
        case "house": box(0, 0, 4.2, 3.9); case "flat": box(0, 0, 5.2, 4.8)
        case "church": box(0, -1, 3.2, 5.6); case "school": box(0, 0, 9.4, 4.6); case "market": box(0, 0, 9.4, 6.4); case "car": box(0, 0, 0.9, 2.2); case "bench": box(0, 0, 0.9, 0.3)
        case "statue": box(0, 0, 0.8, 0.8); case "fountain": add(Solid(x: t.p.x, z: t.p.z, hx: 0, hz: 0, r: 3.4)); case "island": add(Solid(x: t.p.x, z: t.p.z, hx: 0, hz: 0, r: max(t.yaw - 0.7, 0.5)))
        case "fuel", "fuel2": box(0, -5, 5, 2.4); box(-2.6, 1.6, 0.5, 0.8); box(2.6, 1.6, 0.5, 0.8); case "trout": box(-1, -2, 5, 3.4)
        case "tree", "pine": add(Solid(x: t.p.x, z: t.p.z, hx: 0, hz: 0, r: 0.45)); case "hay": add(Solid(x: t.p.x, z: t.p.z, hx: 0, hz: 0, r: 1.0)); case "sheep": add(Solid(x: t.p.x, z: t.p.z, hx: 0, hz: 0, r: 0.55))
        case "spring": for (x, z) in [(-6, -3), (6, -3), (0, -6)] as [(Float, Float)] { box(x, z, 2, 1.6) }
        default: break }
    }
    private func add(_ s: Solid) { blocks[Self.key(s.x, s.z), default: []].append(s) }

    // MARK: where things are
    /// The nearest road within about 70 m
    func near(_ x: Float, _ z: Float, reach: Int32 = 3) -> Spot? {
        let c = Self.key(x, z); var best: Spot?; var m = Float.greatestFiniteMagnitude
        for i in -reach...reach { for j in -reach...reach { guard let l = grid[SIMD2(c.x + i, c.y + j)] else { continue }
            for v in l { let r = roads[Int(v.x)], k = Int(v.y), a = r.p[k], e = r.p[k + 1] - a, q = SIMD2(x - a.x, z - a.z), n = max(e.x * e.x + e.z * e.z, 1e-6), u = clamp01((q.x * e.x + q.y * e.z) / n), dx = q.x - e.x * u, dz = q.y - e.z * u, d = dx * dx + dz * dz
                if d < m { m = d; best = Spot(road: Int(v.x), s: r.at[k] + u * n.squareRoot(), p: a + e * u, d: 0) } } } }
        best?.d = m.squareRoot(); return best
    }
    /// How far it is to the edge of the nearest road; below zero on the road
    func gap(_ x: Float, _ z: Float) -> Float { near(x, z).map { $0.d - roads[$0.road].half } ?? 99 }
    /// Hills are flat beside the roads
    func calm(_ x: Float, _ z: Float) -> Float { calm(x, z, gap(x, z)) }
    private func calm(_ x: Float, _ z: Float, _ g: Float) -> Float { ease((g - 5) / 60) }
    /// How far it is to the part of the country with the yard, the lane and Dajt, which VisitStage builds itself
    static func outside(_ x: Float, _ z: Float) -> Float { let a = max(-394 - x, x - 131, 0), b = max(-149 - z, z - 76, 0); return (a * a + b * b).squareRoot() }
    /// 1 in the middle of a town, where the ground is level and paved up to the houses, 0 in the country
    func town(_ x: Float, _ z: Float) -> Float { var k: Float = 0; for t in towns { k = max(k, 1 - ease((simd_distance(SIMD2(x, z), t.c) - t.r) / 110)) }; return k }
    private func base(_ x: Float, _ z: Float) -> Float { var h = wave(x, z); for t in towns { let d = simd_distance(SIMD2(x, z), t.c) - t.r; if d < 110 { h = lerp(t.level, h, ease(d / 110)) } }; return h }
    /// How far it is to the middle of the river
    func river(_ x: Float, _ z: Float) -> Float {
        guard towns.contains(where: { simd_distance(SIMD2(x, z), $0.c) < $0.r + 420 }) else { return 999 }; let p = SIMD2(x, z); var m: Float = 1e9
        for l in water { for (a, b) in zip(l, l.dropFirst()) { let e = b - a, u = clamp01(simd_dot(p - a, e) / max(simd_length_squared(e), 1e-6)); let q: SIMD2<Float> = p - a - e * u; m = min(m, simd_length_squared(q)) } }; return m.squareRoot()
    }
    /// How deep the wheels stand below the asphalt beside the road
    private func kerb(_ x: Float, _ z: Float) -> Float { lerp(0.5, 0.1, town(x, z)) }
    private func wave(_ x: Float, _ z: Float) -> Float { let o = Self.outside(x, z); guard o > 0 else { return 0 }; let k = ease(o / 160); return k * (6 + 6 * sin(z * 0.0105 + 1) * cos(x * 0.0088) + 3 * sin(x * 0.021 + z * 0.006)) + o * 0.007 * k }
    private func land(_ x: Float, _ z: Float, _ g: Float) -> Float {
        let o = Self.outside(x, z), c = calm(x, z, g) * (1 - town(x, z)); if o <= 0 { return VisitStage.ground(x, z, calm: c) }
        let n = noise2(x * 0.021 + 3, z * 0.021) * 11 - 3; return base(x, z) + (o < 50 ? lerp(VisitStage.ground(x, z, calm: c), n * c, ease(o / 50)) : n * c)
    }
    private func dip(_ x: Float, _ z: Float) -> Float { max(ease((z - 13) / 6), ease((-330 - x) / 40)) }
    /// The grass, a little lower beside the road so that the asphalt always lies on top
    func grass(_ x: Float, _ z: Float) -> Float { let g = gap(x, z); let w = river(x, z); return land(x, z, g) - kerb(x, z) * (town(x, z) > 0.98 ? 1 : 1 - ease((g - 3) / 6)) * dip(x, z) - (w < 6 ? 1.3 * (1 - ease((w - 2.4) / 3.4)) : 0) }
    func tar(_ x: Float, _ z: Float) -> Float { base(x, z) + 0.06 }
    /// What a wheel or a shoe stands on
    func ground(_ x: Float, _ z: Float) -> Float {
        let k = dip(x, z); if k == 0 { return 0.03 }; let g = gap(x, z); if g <= 0 { return tar(x, z) }; let t = tar(x, z)
        let e = kerb(x, z); return g < 2.5 ? lerp(t, t - e * 0.8 * k, g / 2.5) : max(grass(x, z), g < 3 ? t - e * 0.92 : -9)
    }
    /// The open country, and not the yard or the lane to Dajt
    static func wild(_ p: V3) -> Bool { p.z > 14 || p.x < -331 || p.x > 60 }
    /// Keeps something round on the drive, in the garage, out of the houses and away from the trees
    func keep(_ p: V3, _ r: Float, car: Bool = true) -> V3 {
        var q = p
        if car, q.z < 14, q.x > 5.4, q.x < 12.2 { q.x = min(max(q.x, 6.6), 11.0); if q.z < -9.6 { if q.x > 8.6 { q.z = -9.6 } else { q.x = min(max(q.x, 6.86), 7.66) } }; q.z = max(q.z, -14.1); return q }
        if q.z < 14, q.x > -332, q.x < 60 { let a = 14 - q.z, b = q.x + 332, c = 60 - q.x; if a <= min(b, c) { q.z = 14 } else if b < c { q.x = -332 } else { q.x = 60 } }
        let c = Self.key(q.x, q.z)
        for i in -1...1 { for j in -1...1 { for s in blocks[SIMD2(c.x + Int32(i), c.y + Int32(j))] ?? [] {
            let dx = q.x - s.x, dz = q.z - s.z
            if s.r > 0 { let l = (dx * dx + dz * dz).squareRoot(), m = s.r + r; if l < m { let u = l < 0.01 ? SIMD2<Float>(1, 0) : SIMD2(dx, dz) / l; q.x = s.x + u.x * m; q.z = s.z + u.y * m }; continue }
            var l = SIMD2(dx * s.c - dz * s.s, dx * s.s + dz * s.c); let n = SIMD2(min(max(l.x, -s.hx), s.hx), min(max(l.y, -s.hz), s.hz)), e = l - n, d = simd_length(e)
            if d >= r { continue }
            if d < 0.001 { let x = s.hx - abs(l.x), z = s.hz - abs(l.y); if x < z { l.x = (l.x < 0 ? -1 : 1) * (s.hx + r) } else { l.y = (l.y < 0 ? -1 : 1) * (s.hz + r) } } else { l = n + e / d * r }
            q.x = s.x + l.x * s.c + l.y * s.s; q.z = s.z + l.y * s.c - l.x * s.s } } }
        return q
    }
    /// A point on a road, `off` to the right of the way it goes (`dir` 1: from a to b)
    func point(_ i: Int, _ s: Float, dir: Float = 1, off: Float = 0) -> (p: V3, d: V3) {
        let r = roads[i], t = min(max(s, 0), r.length); var lo = 0, hi = r.at.count - 1; while hi - lo > 1 { let m = (lo + hi) / 2; if r.at[m] <= t { lo = m } else { hi = m } }
        let u = (t - r.at[lo]) / max(r.at[hi] - r.at[lo], 0.001), e = simd_normalize(r.p[hi] - r.p[lo]) * dir, n = simd_normalize(lerp(r.side[lo], r.side[hi], u)) * dir
        return (lerp(r.p[lo], r.p[hi], u) + n * off, e)
    }
    /// Where the camera can stand: from him to where it wants to be, sliding along the houses instead of into them, `r` away from the walls at the end
    func view(_ from: V3, _ to: V3, _ r: Float) -> V3 { var q = from; for i in 1...9 { let k = Float(i) / 9; q += (to - from) / 9; let v = keep(V3(q.x, 0, q.z), lerp(0.35, r, k), car: false); q.x = v.x; q.z = v.z }; return V3(q.x, to.y, q.z) }
    /// A free place beside the road, further on, where a car can stop without standing in anybody's way
    struct Bay { var way: [(road: Int, s: Float, dir: Float, d: Float)], length: Float, from: Float, to: Float }
    func bay(_ p: V3, _ ahead: V3, _ speed: Float) -> Bay? {
        guard let n = near(p.x, p.z) else { return nil }; var i = n.road, s = n.s; let e = point(i, s); var dir: Float = simd_dot(e.d, ahead) < 0 ? -1 : 1
        let w = p - e.p, right = V3(-e.d.z, 0, e.d.x) * dir, from = w.x * right.x + w.z * right.z, least = (speed < 3 ? 4 : 8) + max(speed, 0) * max(speed, 0) / 11; var way = [(road: i, s: s, dir: dir, d: Float(0))], gone: Float = 0
        while gone < least + 160 { let r = roads[i], room = dir > 0 ? r.length - s : s, poles = posts(i); var d: Float = 0
            while d <= room { if gone + d >= least { let q = point(i, s + d * dir, dir: dir), out = V3(-q.d.z, 0, q.d.x)
                for o in [r.half + 2.9, r.half + 2.4, r.half + 1.9, r.half + 1.4] { let c = q.p + out * o
                    if [Float(-2.2), 0, 2.2].allSatisfy({ let v = c + q.d * $0; return gap(v.x, v.z) > 0.95 && !poles.contains { simd_distance($0, v) < 1.7 } && simd_distance(keep(v, 1.05), v) < 0.01 && river(v.x, v.z) > 6 }) { let b = Bay(way: way, length: gone + d, from: from, to: o); if smooth(b) { return b } } } }; d += 1 }
            // straight on over the next crossing
            let end = dir > 0 ? r.b : r.a, way0 = point(i, dir > 0 ? r.length : 0, dir: dir).d; gone += room; var best: (Int, Float, Float)?
            for k in links[end] where k != i { let o = roads[k], q: Float = o.a == end ? 1 : -1, c = simd_dot(point(k, q > 0 ? 0 : o.length, dir: q).d, way0); if c > max(0.95, best?.2 ?? -1) { best = (k, q, c) } }
            guard let b = best else { return nil }; i = b.0; dir = b.1; s = dir > 0 ? 0 : roads[i].length; way.append((road: i, s: s, dir: dir, d: gone)) }
        return nil
    }
    func along(_ b: Bay, _ d: Float) -> V3 { let w = b.way.last { $0.d <= d } ?? b.way[0], turn = min(b.length, 24); return point(w.road, w.s + (d - w.d) * w.dir, dir: w.dir, off: lerp(b.from, b.to, ease((d - b.length + turn) / (turn * 0.85)))).p } // in his lane until shortly before the place
    private func smooth(_ b: Bay) -> Bool { var l = along(b, 0); for d in stride(from: Float(0.5), through: b.length, by: 0.5) { let n = along(b, d); if simd_distance(n, l) > 1.1 { return false }; l = n }; return true }
    /// Lamps and wooden poles beside a road
    private func posts(_ i: Int) -> [V3] { let r = roads[i]; return r.p.indices.compactMap { k in let c = town(r.p[k].x, r.p[k].z) > 0.9; return c && k % 5 == 2 ? r.p[k] + r.side[k] * ((k / 5) % 2 == 0 ? 1 : -1) * (r.half + 1.7) : !c && r.kind == 0 && k % 7 == 3 ? r.p[k] + r.side[k] * (r.half + 2.4) : nil } }
    /// The shortest way along the roads
    func route(from: V3, to: V3) -> [V3] {
        guard let s = near(from.x, from.z) ?? near(from.x, from.z, reach: 40), let e = near(to.x, to.z) else { return [] }
        func part(_ i: Int, _ a: Float, _ b: Float) -> [V3] { let r = roads[i], lo = min(a, b), hi = max(a, b); let m = [point(i, lo).p] + r.at.indices.filter { r.at[$0] > lo + 0.5 && r.at[$0] < hi - 0.5 }.map { r.p[$0] } + [point(i, hi).p]; return a <= b ? m : m.reversed() }
        let rs = roads[s.road], re = roads[e.road]; var cost = [Float](repeating: .greatestFiniteMagnitude, count: nodes.count), via = [Int](repeating: -1, count: nodes.count), done = [Bool](repeating: false, count: nodes.count)
        cost[rs.a] = s.s; cost[rs.b] = min(cost[rs.b], rs.length - s.s)
        while let n = nodes.indices.filter({ !done[$0] && cost[$0] < .greatestFiniteMagnitude }).min(by: { cost[$0] < cost[$1] }) { done[n] = true
            for i in links[n] { let r = roads[i], o = r.a == n ? r.b : r.a, c = cost[n] + r.length * (1 + Float(r.kind) * 0.5); if c < cost[o] { cost[o] = c; via[o] = i } } }
        let ea = cost[re.a] + e.s, eb = cost[re.b] + re.length - e.s; if s.road == e.road, abs(s.s - e.s) <= min(ea, eb) { return part(s.road, s.s, e.s) }
        var n = ea < eb ? re.a : re.b, tail = part(e.road, ea < eb ? 0 : re.length, e.s)
        while via[n] >= 0 { let i = via[n], r = roads[i], o = r.a == n ? r.b : r.a; tail = part(i, r.a == o ? 0 : r.length, r.a == o ? r.length : 0) + tail.dropFirst(); n = o }
        return part(s.road, s.s, n == rs.a ? 0 : rs.length) + tail.dropFirst()
    }
}

/// Paints simple things into one mesh: colours live in the corners, so a whole street needs a single material
final class Brush {
    let b = Build(); static var paint: SCNMaterial { Mats.named("paint") { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = UIColor.white; m.roughness.contents = NSNumber(value: 0.82); return m } }
    static var gloss: SCNMaterial { Mats.named("paint gloss") { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = UIColor.white; m.roughness.contents = NSNumber(value: 0.28); m.metalness.contents = NSNumber(value: 0.15); return m } }
    var mat = Brush.paint; private var o = V3.zero, c: Float = 1, s: Float = 0, k: Float = 1
    func at(_ p: V3, _ yaw: Float = 0, _ scale: Float = 1) { o = p; c = cos(yaw); s = sin(yaw); k = scale }
    func shift(_ v: V3) { o = out(v) }
    func out(_ v: V3) -> V3 { let q = v * k; return o + V3(q.x * c + q.z * s, q.y, q.z * c - q.x * s) }
    /// Corners against the clock; `low` darkens the first two
    func quad(_ col: V3, _ p0: V3, _ p1: V3, _ p2: V3, _ p3: V3, low: Float = 1) { let l = col.linear, d = l * low; b.quad(mat, out(p0), out(p1), out(p2), out(p3), col: [d, d, l, l]) }
    func roof(_ p0: V3, _ p1: V3, _ p2: V3, _ p3: V3) { b.quad(Mats.tex("roof", rough: 0.8), out(p0), out(p1), out(p2), out(p3), uv: 2.6) }
    func box(_ col: V3, _ a: V3, _ z: V3, low: Float = 0.8, under: Bool = false) {
        quad(col, V3(a.x, a.y, z.z), V3(z.x, a.y, z.z), V3(z.x, z.y, z.z), V3(a.x, z.y, z.z), low: low); quad(col, V3(z.x, a.y, a.z), V3(a.x, a.y, a.z), V3(a.x, z.y, a.z), V3(z.x, z.y, a.z), low: low)
        quad(col, V3(z.x, a.y, z.z), V3(z.x, a.y, a.z), V3(z.x, z.y, a.z), V3(z.x, z.y, z.z), low: low); quad(col, V3(a.x, a.y, a.z), V3(a.x, a.y, z.z), V3(a.x, z.y, z.z), V3(a.x, z.y, a.z), low: low)
        quad(col, V3(a.x, z.y, z.z), V3(z.x, z.y, z.z), V3(z.x, z.y, a.z), V3(a.x, z.y, a.z)); if under { quad(col * 0.6, V3(a.x, a.y, a.z), V3(z.x, a.y, a.z), V3(z.x, a.y, z.z), V3(a.x, a.y, z.z)) }
    }
    /// A round thing with a different radius at each end
    func round(_ col: V3, _ x: Float, _ z: Float, _ r0: Float, _ r1: Float, _ y0: Float, _ y1: Float, _ n: Int = 8, low: Float = 0.85, turn: Float = 0) {
        for i in 0..<n { let a = turn + Float(i) / Float(n) * 2 * .pi, e = turn + Float(i + 1) / Float(n) * 2 * .pi; func p(_ w: Float, _ r: Float, _ y: Float) -> V3 { V3(x + cos(w) * r, y, z + sin(w) * r) }; quad(col, p(e, r0, y0), p(a, r0, y0), p(a, max(r1, 0.004), y1), p(e, max(r1, 0.004), y1), low: low) }
    }
    func dome(_ col: V3, _ x: Float, _ z: Float, _ r: Float, _ y: Float, _ h: Float, _ n: Int = 14) { for j in 0..<5 { let a = Float(j) / 5 * .pi / 2, e = Float(j + 1) / 5 * .pi / 2; round(col, x, z, cos(a) * r, cos(e) * r, y + sin(a) * h, y + sin(e) * h, n, low: 0.95) } }
    /// Red tiles over a box, with the ridge along x
    func gable(_ hx: Float, _ hz: Float, _ y: Float, _ top: Float, _ wall: V3, _ o: Float = 0.6) {
        let e = y - (top - y) * o / hz; for q in [Float(1), -1] { roof(V3(-q * (hx + o), e, q * (hz + o)), V3(q * (hx + o), e, q * (hz + o)), V3(q * (hx + o), top, 0), V3(-q * (hx + o), top, 0))
            quad(hex(0x6b3b22), V3(-q * (hx + o), e - 0.22, q * (hz + o)), V3(q * (hx + o), e - 0.22, q * (hz + o)), V3(q * (hx + o), e, q * (hz + o)), V3(-q * (hx + o), e, q * (hz + o)))
            quad(wall, V3(q * hx, y, q * hz), V3(q * hx, y, -q * hz), V3(q * hx, top - 0.1, -0.01 * q), V3(q * hx, top - 0.1, 0.01 * q)) }
    }
    func window(_ x: Float, _ y: Float, _ z: Float, _ w: Float = 0.62, _ h: Float = 0.68, back: Bool = false) { let q: Float = back ? -1 : 1
        func f(_ c: V3, _ w: Float, _ h: Float, _ d: Float) { quad(c, V3(x - q * w, y - h, z + q * d), V3(x + q * w, y - h, z + q * d), V3(x + q * w, y + h, z + q * d), V3(x - q * w, y + h, z + q * d)) }
        f(hex(0xf3f0ea), w + 0.1, h + 0.1, 0.03); f(hex(0x41637d), w, h, 0.05); f(hex(0xf3f0ea), 0.04, h, 0.07) }
}

/// The buildings along the road, painted with a Brush. Fronts face +z, which is the road.
enum Street {
    static func house(_ b: Brush, _ seed: Int) {
        let wall = [0xf1e9da, 0xe9d2a6, 0xb9623f, 0xf0cdb2, 0xdfe5e3, 0xf4efe6, 0xc9704a, 0xe7dcc0].map { hex(UInt32($0)) }[seed % 8], brick = seed % 8 == 2 || seed % 8 == 6, tall = seed % 3 != 0, w: Float = 3.5 + Float(seed % 4) * 0.2, d: Float = 3.2 + Float(seed % 3) * 0.25, y: Float = tall ? 5.9 : 3.3
        b.box(hex(0x9b9488), V3(-w - 0.08, -3.5, -d - 0.08), V3(w + 0.08, 0.45, d + 0.08)); b.box(wall, V3(-w, 0.45, -d), V3(w, y, d))
        if brick { for f in tall ? [Float(3.05), 5.7] : [Float(3.1)] { b.box(hex(0xbdb6aa), V3(-w - 0.05, f, -d - 0.05), V3(w + 0.05, f + 0.24, d + 0.05), low: 1) } } // not plastered yet
        b.gable(w, d, y, y + 2.1, wall); b.box(hex(0xa1452c), V3(w * 0.4, y + 0.6, -0.9), V3(w * 0.4 + 0.6, y + 2.6, -0.3))
        let q: Float = seed % 2 == 0 ? -1 : 1; b.box(hex(0x6d4325), V3(q * 1.2 - 0.55, 0.4, d), V3(q * 1.2 + 0.55, 2.55, d + 0.06)); b.box(hex(0xb8b1a4), V3(q * 1.2 - 0.9, -1.2, d), V3(q * 1.2 + 0.9, 0.4, d + 0.8))
        b.window(-q * 1.6, 1.85, d, 0.85); for x in [-w * 0.5, w * 0.5] { b.window(x, 1.85, -d, back: true) }
        if tall { for x in [-w * 0.55, w * 0.55] { b.window(x, 4.5, d); b.window(x, 4.5, -d, back: true) }; b.box(hex(0xd8d2c6), V3(-1.5, 3.05, d), V3(1.5, 3.25, d + 1.2), under: true); for x in stride(from: Float(-1.45), through: 1.45, by: 0.58) { b.box(hex(0x4a4a4c), V3(x - 0.025, 3.25, d + 1.13), V3(x + 0.025, 4.1, d + 1.18)) }; b.box(hex(0x4a4a4c), V3(-1.5, 4.1, d + 1.12), V3(1.5, 4.16, d + 1.19)); b.box(hex(0x6d4325), V3(-0.45, 3.25, d), V3(0.45, 5.2, d + 0.05)) }
    }
    static func flat(_ b: Brush, _ seed: Int) {
        let wall = [0xe8e0d0, 0xd9a679, 0xcfd6d8, 0xe6c98f, 0xd8b9a8].map { hex(UInt32($0)) }[seed % 5], floors = 3 + seed % 3, w: Float = 5, d: Float = 4.6, top = 3.6 + Float(floors) * 3
        b.box(hex(0x8f8b84), V3(-w, -3.5, -d), V3(w, 3.5, d)); b.box(wall, V3(-w, 3.5, -d), V3(w, top, d)); b.box(hex(0xb7b2a8), V3(-w - 0.2, top, -d - 0.2), V3(w + 0.2, top + 0.45, d + 0.2), under: true)
        for (i, x) in [Float(-3.3), 0, 3.3].enumerated() { b.quad(hex(0x39576c), V3(x - 1.35, 0.35, d + 0.03), V3(x + 1.35, 0.35, d + 0.03), V3(x + 1.35, 2.7, d + 0.03), V3(x - 1.35, 2.7, d + 0.03))
            let c = [0xc8322d, 0x1f7a56, 0xe3a21f, 0x2a5fa8, 0x7a3f8c].map { hex(UInt32($0)) }[(seed + i) % 5]; b.quad(c, V3(x - 1.5, 2.65, d + 1.2), V3(x + 1.5, 2.65, d + 1.2), V3(x + 1.5, 3.2, d + 0.04), V3(x - 1.5, 3.2, d + 0.04)); b.quad(c * 0.55, V3(x + 1.5, 2.64, d + 1.2), V3(x - 1.5, 2.64, d + 1.2), V3(x - 1.5, 3.18, d + 0.04), V3(x + 1.5, 3.18, d + 0.04)) }
        for f in 0..<floors { let y = 5.1 + Float(f) * 3; for x in [Float(-3.5), 0, 3.5] { b.window(x, y, d, 0.8, 0.85); b.window(x, y, -d, back: true) }; if f % 2 == seed % 2 { for x in [Float(-3.5), 3.5] { b.box(hex(0xd6d0c4), V3(x - 1.25, y - 1.55, d), V3(x + 1.25, y - 0.55, d + 1.0), under: true) } } }
    }
    /// A building of the town on its real outline
    static func block(_ b: Brush, _ h: RoadMap.Building, _ y0: Float, _ add: (SCNNode, V3, Float) -> Void) {
        let home = h.kind == 0, s = h.seed, wall = (home ? [0xf1e9da, 0xe9d2a6, 0xf0cdb2, 0xdfe5e3, 0xf4efe6, 0xb9623f, 0xe7dcc0] : [0xe8e0d0, 0xd9a679, 0xcfd6d8, 0xe6c98f, 0xd8b9a8, 0xf0ece2, 0xb8c4c6, 0xc98f6a]).map { hex(UInt32($0)) }[s % (home ? 7 : 8)], shop = !home && (!h.says.isEmpty || s % 3 != 0)
        let first: Float = shop ? 3.8 : 3.1, top = 0.3 + first + Float(h.floors - 1) * 3, foot = hex(0x9b9488), frame = hex(0xb7b2a8), n = h.p.count; var left = h.says, tint = 0
        for i in 0..<n { let a = h.p[i], e = h.p[(i + 1) % n], l = simd_distance(a, e), d = (e - a) / l, q = (a + e) / 2, yaw = atan2(-d.y, d.x), w = l / 2, front = h.front.contains(i)
            b.at(V3(q.x, y0, q.y), yaw); func f(_ c: V3, _ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float, _ z: Float, low: Float = 1) { b.quad(c, V3(x0, y0, z), V3(x1, y0, z), V3(x1, y1, z), V3(x0, y1, z), low: low) }
            f(foot, -w, -2.5, w, 0.35, 0.02); f(wall, -w, 0.3, w, top, 0, low: 0.82)
            if h.hip.isEmpty { b.box(frame, V3(-w - 0.12, top - 0.05, -0.2), V3(w + 0.12, top + 0.55, 0.14), low: 1, under: true) }
            guard l > 2.4 else { continue }; let m = max(1, Int(l / 3.3)), g = l / Float(m)
            for k in 0..<m { let x = -w + (Float(k) + 0.5) * g
                if shop, front { f(frame, x - g / 2 + 0.12, 0.25, x + g / 2 - 0.12, 3.05, 0.03); f(hex(0x39576c), x - g / 2 + 0.24, 0.4, x + g / 2 - 0.24, 2.92, 0.05) } else if front, home, k == m / 2 { f(hex(0x6d4325), x - 0.5, 0.25, x + 0.5, 2.4, 0.05) } else if h.floors > 1 || home { f(frame, x - 0.66, 1.15, x + 0.66, 2.6, 0.03); f(hex(0x41637d), x - 0.56, 1.25, x + 0.56, 2.5, 0.05) }
                if h.floors > 1 { for r in 1..<h.floors { let y = 0.3 + first + Float(r - 1) * 3 + 1.6; f(hex(0xf3f0ea), x - 0.78, y - 0.8, x + 0.78, y + 0.8, 0.03); f(hex(0x41637d), x - 0.67, y - 0.69, x + 0.67, y + 0.69, 0.05)
                    if front, !home || r == 1, (k + r + s) % 3 == 0, g > 2.9 { b.box(hex(0xd6d0c4), V3(x - 1.3, y - 1.5, 0), V3(x + 1.3, y - 1.32, 1.05), under: true); b.box(s % 2 == 0 ? hex(0x5a5c60) : wall * 0.9, V3(x - 1.3, y - 1.32, 0.98), V3(x + 1.3, y - 0.5, 1.05)) } } } }
            if shop, front { let c = [0xc8322d, 0x1f7a56, 0xe3a21f, 0x2a5fa8, 0x7a3f8c].map { hex(UInt32($0)) }; let parts = max(1, Int(l / 6.5)); for k in 0..<parts { let x0 = -w + l * Float(k) / Float(parts) + 0.15, x1 = -w + l * Float(k + 1) / Float(parts) - 0.15, z = c[(s + tint) % 5]; tint += 1
                b.quad(z, V3(x0, 2.75, 1.25), V3(x1, 2.75, 1.25), V3(x1, 3.2, 0.05), V3(x0, 3.2, 0.05)); b.quad(z * 0.55, V3(x1, 2.74, 1.25), V3(x0, 2.74, 1.25), V3(x0, 3.18, 0.05), V3(x1, 3.18, 0.05))
                if !left.isEmpty, l > 4 { let t = left.removeFirst(), size = min(CGFloat(x1 - x0) * 0.9, t.count > 11 ? 7.5 : 4.6), o = (x0 + x1) / 2; let p = b.out(V3(o, 3.72, 0.14)); add(plate(t, size, size * (t.count > 11 ? 0.13 : 0.2), bg: hex([0x1d4f8f, 0x8c2020, 0x1f6b48, 0x33343a][(s + k) % 4]), ink: .one), p, yaw)
                    if t.hasPrefix("Komuna") || t == "Shkolla" { for (x, name) in [(o - 2.6, "flag_xk"), (o + 2.6, "flag_al")] { add(Village.flag(name, .zero), b.out(V3(x, 0, 2.6)), yaw) } } } } }
        }
        b.at(.zero); func v(_ q: SIMD2<Float>, _ y: Float) -> V3 { V3(q.x, y0 + y, q.y) }
        for k in stride(from: 0, to: h.tris.count, by: 3) { let c = v(h.p[h.tris[k + 2]], top); b.quad(home ? wall * 0.8 : hex(0x9a968e), v(h.p[h.tris[k]], top), v(h.p[h.tris[k + 1]], top), c, c + V3(0, 0, 0.001)) }
        if h.hip.count == 4 { let r = h.hip, long = simd_distance(r[0], r[1]), short = simd_distance(r[1], r[2]), u = (r[1] - r[0]) / long, z = (r[0] - r[3]) / short, o: Float = 0.6, y = top - 0.05, up = top + min(short * 0.27, 3.4), uo: SIMD2<Float> = u * o, zo: SIMD2<Float> = z * o, inn: SIMD2<Float> = u * (short * 0.42), c: [SIMD2<Float>] = [r[0] - uo + zo, r[1] + uo + zo, r[2] + uo - zo, r[3] - uo - zo], m0: SIMD2<Float> = (r[0] + r[3]) * 0.5 + inn, m1: SIMD2<Float> = (r[1] + r[2]) * 0.5 - inn
            b.roof(v(c[0], y), v(c[1], y), v(m1, up), v(m0, up)); b.roof(v(c[2], y), v(c[3], y), v(m0, up), v(m1, up)); b.roof(v(c[1], y), v(c[2], y), v(m1, up), v(m1, up + 0.001)); b.roof(v(c[3], y), v(c[0], y), v(m0, up), v(m0, up + 0.001))
            for i in 0..<4 { b.quad(hex(0x6b3b22), v(c[i], y - 0.2), v(c[(i + 1) % 4], y - 0.2), v(c[(i + 1) % 4], y), v(c[i], y)) }; b.quad(hex(0x5a4636), v(c[3], y - 0.2), v(c[2], y - 0.2), v(c[1], y - 0.2), v(c[0], y - 0.2)) }
    }
    static func place(_ b: Brush, _ kind: String, _ n: SCNNode, _ add: (SCNNode, V3) -> Void) {
        let white = hex(0xf6f3ec), stone = hex(0xcfc6b4), red = hex(0xc8322d)
        func sign(_ t: String, _ w: CGFloat, _ p: V3) { add(plate(t, w, w * 0.19, bg: hex(0x1d4f8f), ink: .one), p) }
        switch kind {
        case "church":
            b.box(stone, V3(-3.2, -3.5, -6.6), V3(3.2, 0.4, 4.6)); b.box(white, V3(-3, 0.4, -6.4), V3(3, 4.4, 4.4)); for q in [Float(1), -1] { b.roof(V3(q * 3.5, 4, q * 4.8 - 1), V3(q * 3.5, 4, -q * 4.8 - 2 + (q > 0 ? 0 : 2)), V3(0, 7, -q * 4.8 - 2 + (q > 0 ? 0 : 2)), V3(0, 7, q * 4.8 - 1)) }; b.quad(white, V3(-3, 4.4, 3.8), V3(3, 4.4, 3.8), V3(0.02, 6.9, 3.8), V3(-0.02, 6.9, 3.8))
            b.box(white, V3(-1.2, 4, 1.6), V3(1.2, 9.4, 4.5)); b.box(hex(0x3a3a40), V3(-0.5, 7.2, 4.5), V3(0.5, 8.7, 4.54)); b.round(hex(0x8f5a3a), 0, 3.05, 1.75, 0.02, 9.4, 12, 4, turn: .pi / 4); b.box(hex(0xd9a927), V3(-0.05, 12, 3), V3(0.05, 13.2, 3.1)); b.box(hex(0xd9a927), V3(-0.35, 12.65, 3), V3(0.35, 12.77, 3.1)); b.box(hex(0x6d4325), V3(-0.7, 0.3, 4.5), V3(0.7, 2.7, 4.56))
        case "school":
            b.box(stone, V3(-9.3, -3.5, -4.5), V3(9.3, 0.4, 4.5)); b.box(hex(0xf0c877), V3(-9.2, 0.4, -4.4), V3(9.2, 7, 4.4)); b.gable(9.2, 4.4, 7, 9.2, hex(0xf0c877)); for x in stride(from: Float(-7.6), through: 7.6, by: 2.53) { for y in [Float(2.1), 5.2] where abs(x) > 1 || y > 3 { b.window(x, y, 4.4, 0.8, 0.8) }; b.window(x, 5.2, -4.4, back: true) }; b.box(hex(0x2a5fa8), V3(-1, 0.3, 4.4), V3(1, 2.9, 4.5)); b.box(stone, V3(-1.8, -1, 4.4), V3(1.8, 0.3, 5.8)); sign("Shkolla", 5, V3(0, 3.65, 4.5)); add(Village.flag("flag_xk", .zero), V3(7, 0, 7))
        case "fuel", "fuel2":
            b.box(hex(0x8d8d90), V3(-6.5, -3, -7.6), V3(6.5, 0.05, 5)); b.box(white, V3(-4.8, 0, -7.2), V3(4.8, 3.4, -2.8)); b.quad(hex(0x39576c), V3(-3.8, 0.4, -2.77), V3(3.8, 0.4, -2.77), V3(3.8, 2.6, -2.77), V3(-3.8, 2.6, -2.77)); for x in [Float(-2.6), 2.6] { b.box(hex(0xd8d8da), V3(x - 0.16, 0, 1.4), V3(x + 0.16, 4.6, 1.8)); b.box(red, V3(x - 0.4, 0.05, 0.9), V3(x + 0.4, 1.8, 1.25)); b.box(white, V3(x - 0.4, 0.05, 1.9), V3(x + 0.4, 1.8, 2.25)) }
            b.box(white, V3(-6, 4.6, -1.6), V3(6, 5.3, 4.8), under: true); b.box(red, V3(-6.05, 4.8, -1.65), V3(6.05, 5.05, 4.85)); sign("Karburante", 4.4, V3(0, 5.75, 4.4))
        case "market": b.box(stone, V3(-9.3, -3.5, -6.3), V3(9.3, 0.3, 6.3)); b.box(white, V3(-9.2, 0.3, -6.2), V3(9.2, 5.4, 6.2)); b.box(hex(0x1f7a56), V3(-9.35, 4.4, -6.35), V3(9.35, 5.8, 6.35)); b.quad(hex(0x39576c), V3(-6, 0.4, 6.23), V3(6, 0.4, 6.23), V3(6, 3.3, 6.23), V3(-6, 3.3, 6.23)); sign("Tregu", 5.4, V3(0, 5.1, 6.45)); for (i, x) in stride(from: Float(-8), through: 8, by: 3.2).enumerated() where abs(x) > 2 { b.box(hex(0x9a6a3c), V3(x - 1.1, 0, 7.3), V3(x + 1.1, 0.8, 8.3)); let c = [0xe04030, 0xf0a020, 0x50a040, 0xe8d040].map { hex(UInt32($0)) }[i % 4]; for k in 0..<5 { b.round(c, x - 0.8 + Float(k) * 0.4, 7.8, 0.2, 0.05, 0.8, 1.1, 6) } }
        case "bench": for z in [Float(-0.14), 0.14] { b.box(hex(0x8a5a30), V3(-0.9, 0.42, z - 0.11), V3(0.9, 0.48, z + 0.11), under: true) }; b.box(hex(0x8a5a30), V3(-0.9, 0.62, -0.34), V3(0.9, 0.95, -0.28)); for x in [Float(-0.7), 0.7] { b.box(hex(0x4a4a4c), V3(x - 0.04, -0.3, -0.3), V3(x + 0.04, 0.42, 0.22)) }
        case "statue": let bronze = hex(0x6f5a3c); b.box(stone, V3(-1.1, -0.6, -1.1), V3(1.1, 0.3, 1.1)); b.box(hex(0xb9b2a4), V3(-0.65, 0.3, -0.65), V3(0.65, 2.2, 0.65)); for x in [Float(-0.14), 0.14] { b.round(bronze, x, 0, 0.12, 0.13, 2.2, 3.05) }; b.round(bronze, 0, 0, 0.3, 0.34, 3.0, 3.8); b.round(bronze, 0, 0, 0.34, 0.1, 3.8, 3.95); for x in [Float(-0.4), 0.4] { b.round(bronze, x, 0, 0.09, 0.1, 3.05, 3.85) }; b.round(bronze, 0, 0, 0.1, 0.17, 3.93, 4.12); b.dome(bronze, 0, 0, 0.17, 4.12, 0.2, 10)
        case "fountain": let c = SCNCylinder(radius: 3.1, height: 0.05); c.radialSegmentCount = 24; c.materials = [Mats.water]; let w = SCNNode(geometry: c); w.castsShadow = false; add(w, V3(0, 0.5, 0)); b.round(hex(0xd8cfbd), 0, 0, 5.4, 5.4, -0.3, 0.13, 24); b.dome(hex(0xd8cfbd), 0, 0, 5.4, 0.13, 0.005, 24); b.round(stone, 0, 0, 3.5, 3.4, 0.1, 0.62, 24); b.round(stone, 0, 0, 3.05, 3.1, 0.62, 0.3, 24); b.round(stone, 0, 0, 0.35, 0.25, 0.2, 1.7, 10); b.round(stone, 0, 0, 0.3, 1.2, 1.7, 2, 16); b.round(hex(0xd8f0f6), 0, 0, 0.16, 0.05, 1.8, 3.1, 8)
        case "pitch": b.quad(hex(0x3f9a45), V3(-13, 0.12, 9), V3(13, 0.12, 9), V3(13, 0.12, -13), V3(-13, 0.12, -13)); func l(_ x0: Float, _ z0: Float, _ x1: Float, _ z1: Float) { b.quad(white, V3(x0, 0.16, z1), V3(x1, 0.16, z1), V3(x1, 0.16, z0), V3(x0, 0.16, z0)) }; l(-12.5, 8.4, 12.5, 8.55); l(-12.5, -12.55, 12.5, -12.4); for x in [Float(-12.5), -0.08, 12.35] { l(x, -12.5, x + 0.15, 8.5) }
            for q in [Float(-1), 1] { let x = q * 12.4; for z in [Float(-4.4), 0.4] { b.box(white, V3(x - 0.07, 0, z - 0.07), V3(x + 0.07, 2.1, z + 0.07)) }; b.box(white, V3(x - 0.07, 2, -4.4), V3(x + 0.07, 2.14, 0.4), under: true) }; sign("Fusha e futbollit", 5.4, V3(0, 1.4, 9.6)); for x in [Float(-2), 2] { b.box(hex(0x777777), V3(x - 0.06, -1, 9.5), V3(x + 0.06, 1.4, 9.6)) }
        case "trout", "spring":
            let s = kind == "spring"; let c = SCNCylinder(radius: s ? 6.4 : 4, height: 0.05); c.radialSegmentCount = 28; c.materials = [Mats.water]; let w = SCNNode(geometry: c); w.castsShadow = false; add(w, s ? V3(0, 0.16, 1) : V3(7, 0.16, 1)); let m: (Float, Float, Float) = s ? (0, 1, 6.6) : (7, 1, 4.1)
            for k in 0..<(s ? 22 : 15) { let a = Float(k) / Float(s ? 22 : 15) * 2 * .pi, r = 0.55 + 0.3 * abs(sin(Float(k) * 2.3)); b.round(hex(0xaaa396) * (0.85 + 0.2 * abs(cos(Float(k)))), m.0 + cos(a) * m.2, m.1 + sin(a) * m.2, r, r * 0.55, -0.8, r * 0.9, 6, turn: Float(k)) }
            if s { for (x, z, r) in [(-6, -3, 2.6), (6, -3, 2.4), (0, -6, 3.4), (-3.4, -5.4, 2.4), (3.6, -5.6, 2.8)] as [(Float, Float, Float)] { b.round(hex(0x9c968a), x, z, r, r * 0.5, -2, r * 1.5, 7, turn: x); b.round(hex(0x7f9a5a), x, z, r * 0.5, 0.05, r * 1.5, r * 1.7, 7, turn: x) }; b.quad(hex(0xd8f0f6), V3(-0.9, 0.2, -2.55), V3(0.9, 0.2, -2.55), V3(0.6, 4.3, -4.2), V3(-0.6, 4.3, -4.2)); sign("Burimi i Istogut", 5, V3(0, 1.5, 8.5)); for x in [Float(-1.8), 1.8] { b.box(hex(0x777777), V3(x - 0.06, -1, 8.4), V3(x + 0.06, 1.5, 8.5)) } }
            else { b.box(stone, V3(-6, -3.5, -5.4), V3(4, 1, 1.4)); b.box(hex(0x9a6a3c), V3(-5.9, 1, -5.3), V3(3.9, 3.8, 1.3)); b.shift(V3(-1, 0, -2)); b.gable(4.9, 3.3, 3.8, 5.9, hex(0x9a6a3c)); sign("Restorant", 3.6, V3(-1, 3.1, 1.4)) }
        default: break }
    }
    /// A painted metal sign
    static func plate(_ text: String, _ w: CGFloat, _ h: CGFloat, bg: V3, ink: V3) -> SCNNode {
        let m = Mats.named("plate \(text) \(bg)") {
            let z = CGSize(width: 768, height: 768 * h / w), img = UIGraphicsImageRenderer(size: z, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }()).image { c in
                bg.ui.setFill(); c.fill(CGRect(origin: .zero, size: z)); ink.ui.setStroke(); let p = UIBezierPath(roundedRect: CGRect(origin: .zero, size: z).insetBy(dx: 11, dy: 11), cornerRadius: 12); p.lineWidth = 7; p.stroke()
                var s = z.height * 0.62; func font() -> UIFont { .systemFont(ofSize: s, weight: .bold) }; while (text as NSString).size(withAttributes: [.font: font()]).width > z.width - 60 { s *= 0.95 }
                let at: [NSAttributedString.Key: Any] = [.font: font(), .foregroundColor: ink.ui], q = (text as NSString).size(withAttributes: at); (text as NSString).draw(at: CGPoint(x: (z.width - q.width) / 2, y: (z.height - q.height) / 2), withAttributes: at) }
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = img; m.roughness.contents = NSNumber(value: 0.5); return m }
        let g = SCNBox(width: w, height: h, length: 0.06, chamferRadius: 0.01), back = Mats.solid(hex(0x8c9096)); g.materials = [m, back, back, back, back, back]; return SCNNode(geometry: g)
    }
    /// Cars of other people, nose at +z: 0 small, 1 long, 2 van, 3 bus
    static func car(_ kind: Int, _ col: V3) -> SCNNode {
        let b = Brush(); car(kind, col, b); return b.b.node(shadow: true)
    }
    static func car(_ kind: Int, _ col: V3, _ b: Brush) {
        let was = b.mat; b.mat = Brush.gloss; defer { b.mat = was }; let glass = hex(0x1c2a36), dark = hex(0x17181b)
        // the side view, from the front bumper over the roof to the back: (z, y)
        let p: [(Float, Float)] = [[(2.0, 0.35), (2.05, 0.72), (1.1, 0.98), (0.45, 1.46), (-1.3, 1.5), (-1.95, 1.0), (-2.0, 0.35)], [(2.25, 0.35), (2.3, 0.7), (1.15, 0.94), (0.35, 1.4), (-1.0, 1.42), (-1.75, 1.02), (-2.3, 0.98), (-2.3, 0.35)], [(2.4, 0.35), (2.45, 0.95), (1.9, 1.2), (1.3, 2.05), (-2.3, 2.1), (-2.4, 0.35)], [(4.6, 0.4), (4.7, 1.3), (4.5, 2.9), (-4.6, 2.95), (-4.7, 0.4)]][kind]
        let w: Float = [0.84, 0.88, 0.95, 1.2][kind], belt: Float = [0.96, 0.94, 1.15, 1.35][kind], roof = p.map(\.1).max()!; func x(_ y: Float) -> Float { w - max(0, y - belt) / max(roof - belt, 0.1) * 0.17 }
        for i in 0..<p.count - 1 { let (z0, y0) = p[i], (z1, y1) = p[i + 1], pane = min(y0, y1) >= belt - 0.05 && abs(y1 - y0) > 0.3 || kind == 3 && (i == 1); b.quad(col, V3(-x(y0), y0, z0), V3(x(y0), y0, z0), V3(x(y1), y1, z1), V3(-x(y1), y1, z1))
            if pane { func m(_ k: Float, _ s: Float) -> V3 { V3(s * (x(lerp(y0, y1, k)) - 0.1), lerp(y0, y1, k), lerp(z0, z1, k)) + simd_normalize(V3(0, z0 - z1, y1 - y0)) * 0.015 }; b.quad(glass, m(0.1, -1), m(0.1, 1), m(0.9, 1), m(0.9, -1)) } }
        for q in [Float(1), -1] { // the sides, cut into slices
            for i in 1..<p.count - 1 { let c = V3(0, 0.35, 0); let (z0, y0) = p[i - 1], (z1, y1) = p[i]; func f(_ z: Float, _ y: Float) -> V3 { V3(q * x(y), y, z) }; let a = f(z0, y0), e = f(z1, y1), m = V3(q * w, c.y, 0); if q > 0 { b.quad(col, m, a, e, m + V3(0, 0.001, 0), low: 0.9) } else { b.quad(col, m, e, a, m + V3(0, 0.001, 0), low: 0.9) } }
            let (z0, y0) = p[p.count - 2], (z1, y1) = p[p.count - 1], m = V3(q * w, 0.35, 0), a = V3(q * x(y0), y0, z0), e = V3(q * x(y1), y1, z1); if q > 0 { b.quad(col, m, a, e, m + V3(0, 0.001, 0)) } else { b.quad(col, m, e, a, m + V3(0, 0.001, 0)) }
            // side windows
            let top = roof - 0.12, lo = belt + 0.04, (f0, f1, r1, r0): (Float, Float, Float, Float) = [(0.85, 0.32, -1.25, -1.6), (0.9, 0.24, -0.95, -1.4), (1.6, 1.15, 0.1, 0.1), (4.3, 4.2, -4.3, -4.4)][kind]
            func g(_ z: Float, _ y: Float) -> V3 { V3(q * (x(y) + 0.012), y, z) }; let cuts = kind == 3 ? 6 : kind == 2 ? 1 : 2
            for k in 0..<cuts { let a = Float(k) / Float(cuts), e = Float(k + 1) / Float(cuts) - 0.03, l0 = lerp(f0, r0, a), l1 = lerp(f0, r0, e), t0 = lerp(f1, r1, a), t1 = lerp(f1, r1, e); if q > 0 { b.quad(glass, g(l0, lo), g(l1, lo), g(t1, top), g(t0, top)) } else { b.quad(glass, g(l1, lo), g(l0, lo), g(t0, top), g(t1, top)) } }
            let front = p[1].0 - 0.02, back = p.last!.0; b.box(hex(0xfdf6dc), V3(q * (w - 0.3) - 0.16, 0.62, front - 0.05), V3(q * (w - 0.3) + 0.16, 0.78, front + 0.05)); b.box(hex(0xc01818), V3(q * (w - 0.22) - 0.14, 0.68, back - 0.04), V3(q * (w - 0.22) + 0.14, 0.86, back + 0.06))
            let ax: Float = [1.25, 1.42, 1.5, 3.1][kind], r: Float = kind == 3 ? 0.45 : 0.32 // wheels
            for z in [ax, -ax] { for k in 0..<10 { let a = Float(k) / 10 * 2 * .pi, e = Float(k + 1) / 10 * 2 * .pi; func v(_ t: Float, _ s: Float, _ d: Float) -> V3 { V3(q * (w + d), r + sin(t) * s, z + cos(t) * s) }
                let c = V3(q * (w + 0.03), r, z); if q > 0 { b.quad(dark, v(a, r, 0.03), c, c + V3(0, 0.001, 0), v(e, r, 0.03)); b.quad(hex(0xb9bcc2), v(a, r * 0.58, 0.04), c + V3(0.012, 0, 0), c + V3(0.012, 0.001, 0), v(e, r * 0.58, 0.04)) } else { b.quad(dark, v(e, r, 0.03), c, c + V3(0, 0.001, 0), v(a, r, 0.03)); b.quad(hex(0xb9bcc2), v(e, r * 0.58, 0.04), c - V3(0.012, 0, 0), c + V3(-0.012, 0.001, 0), v(a, r * 0.58, 0.04)) }
                b.quad(dark, v(a, r, q > 0 ? 0.03 : -0.25), v(a, r, q > 0 ? -0.25 : 0.03), v(e, r, q > 0 ? -0.25 : 0.03), v(e, r, q > 0 ? 0.03 : -0.25)) } }
        }
    }
}
