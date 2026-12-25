import SceneKit

/// One hen, or the rooster: walks about, pecks, and runs when somebody comes too close
final class Hen {
    let root = SCNNode(); private let body: SCNNode, head: SCNNode, legs: [SCNNode], base: V3, seed: Float
    private var to: V3, wait: Float, phase: Float = 0, dip: Float = 0, fright: Float = 0, going: Float = 0
    let sits: Bool, cock: Bool
    init(_ kind: String, at p: V3, scale: Float, seed s: Float, sits q: Bool = false) {
        body = joint(root, V3(0, 0.235, 0), kind + "_body"); head = joint(body, V3(0, 0.225, 0.148), kind + "_head"); legs = [-1, 1].map { [body] in joint(body, V3(Float($0) * 0.052, -0.035, 0.01), "hen_leg") }
        base = p; to = p; seed = s; wait = 1 + s.truncatingRemainder(dividingBy: 3); sits = q; cock = kind == "cock"
        root.simdPosition = p; root.simdScale = V3(repeating: scale); root.simdEulerAngles.y = s * 1.7; if q { body.simdPosition.y = 0.1; legs.forEach { $0.isHidden = true }; root.simdEulerAngles.y = 0.35 }
    }
    /// Says whether it got a fright just now
    func update(_ dt: Float, _ t: Float, _ who: V3) -> Bool {
        var scared = false; let p = root.simdPosition; var off = p - who; off.y = 0; let gap = simd_length(off)
        if sits { head.simdEulerAngles = V3(sin(t * 0.7 + seed) * 0.1, (sin(t * 0.9 + seed) * 1.6).rounded() * 0.35, 0); body.simdScale.y = 1 + sin(t * 2 + seed) * 0.012; return false }
        fright = max(0, fright - dt)
        if gap < 0.95 { if fright <= 0 { scared = true }; fright = 0.7; to = Coop.inside(p + off / max(gap, 0.05) * 1.3 + V3(off.z, 0, -off.x) * 0.5); wait = 0 }
        var d = to - p; d.y = 0; let l = simd_length(d)
        if l < 0.06 { going = 0; wait -= dt; if wait <= 0 { wait = Float.random(in: 1.6...5); to = Coop.inside(base + V3(.random(in: -1.0...1.0), 0, .random(in: -0.7...0.7))) } }
        else { going = min(l * 4, fright > 0 ? 2.6 : 0.55); root.simdPosition = p + d / l * min(l, going * dt); var a = (atan2(d.x, d.z) - root.simdEulerAngles.y).truncatingRemainder(dividingBy: 2 * .pi); if a > .pi { a -= 2 * .pi }; if a < -.pi { a += 2 * .pi }; root.simdEulerAngles.y += a * (1 - exp(-9 * dt)) }
        let walks = going > 0.1; phase += dt * (walks ? 6 + going * 6 : 0); let s = sin(phase), w: Float = walks ? 1 : 0
        for (i, n) in legs.enumerated() { n.simdEulerAngles.x = damp(n.simdEulerAngles.x, (i == 0 ? s : -s) * 0.6 * w - body.simdEulerAngles.x, 25, dt) }
        let peck: Float = !walks && sin(t * 0.8 + seed * 3) > 0.1 && !cock ? 1 : 0; dip = damp(dip, peck, 7, dt); let tap = max(0, sin(t * 9 + seed)) * dip
        body.simdEulerAngles = V3(dip * 0.62 + tap * 0.1 + (fright > 0 ? 0.15 : 0), 0, s * 0.07 * w); body.simdPosition.y = 0.235 + abs(s) * 0.012 * w
        head.simdPosition = V3(0, 0.225 - dip * 0.03, 0.148 + (walks ? sin(phase * 2) * 0.022 : 0)); head.simdEulerAngles = V3(dip * 0.75 + tap * 0.35 - (cock ? 0.1 : 0), walks || dip > 0.4 ? 0 : (sin(t * 1.3 + seed) * 1.5).rounded() * 0.4, 0)
        return scared
    }
}

/// The chicken house at the back of the garden: nests in front, straw on the ground
final class Coop {
    static let x0: Float = 14.0, x1: Float = 19.5, z0: Float = -31.3, z1: Float = -26.1
    /// The house with its nests: nobody walks through it
    static let house = Garden.Bed(kind: .egg, x0: 15.3, x1: 18.6, z0: -31.2, z1: -29.35)
    static let nests = [V3(16.75, 0.6, -29.62), V3(17.4, 0.6, -29.62), V3(18.05, 0.6, -29.62), V3(14.62, 0.1, -29.1)]
    static func inside(_ p: V3) -> V3 { V3(min(max(p.x, x0 + 0.4), x1 - 0.4), 0, min(max(p.z, -28.5), z1 - 0.35)) }
    let root = SCNNode(), alive = SCNNode(); private var hens: [Hen] = [], chicks: [SCNNode] = [], quiet: Float = 0, crowed = false, morning: Float = 14

    static func egg() -> SCNNode {
        let n = SCNNode(), s = SCNSphere(radius: 0.074); s.segmentCount = 20; s.materials = [Mats.solid(hex(0xf0cfa6), rough: 0.45)]; let e = SCNNode(geometry: s); e.simdScale = V3(1, 1.32, 1); e.simdEulerAngles = V3(1.25, 0.5, 0); e.simdPosition.y = 0.075; n.add(e); return n
    }
    init() {
        let b = Build(), red = Mats.solid(hex(0xa63c2a), rough: 0.85), dim = Mats.solid(hex(0x8c3022), rough: 0.88), white = Mats.solid(hex(0xf6f1e6), rough: 0.7), hole = Mats.solid(hex(0x1d120c), rough: 1), wood = Mats.solid(hex(0xa8743f), rough: 0.88), dark = Mats.solid(hex(0x7a4a26), rough: 0.85), straw = Mats.solid(hex(0xe6c064), rough: 1), straw2 = Mats.solid(hex(0xcfa347), rough: 1), slate = Mats.solid(hex(0x4a4f58), rough: 0.8)
        let x0 = Self.x0, x1 = Self.x1, z0 = Self.z0, z1 = Self.z1, still = SCNNode()
        b.quad(Mats.tex("sand", rough: 1, tint: V3(1.0, 0.95, 0.74)), V3(x0, 0.032, z1), V3(x1, 0.032, z1), V3(x1, 0.032, z0), V3(x0, 0.032, z0), uv: 2)
        for (a, c, e, f) in [(x0, x1, z1, z1 + 0.12), (x0, x1, z0 - 0.12, z0), (x0 - 0.12, x0, z0 - 0.12, z1 + 0.12), (x1, x1 + 0.12, z0 - 0.12, z1 + 0.12)] { b.box(dark, V3(a, -0.1, e), V3(c, 0.13, f), skip: "") }
        // the house on short legs, planks with white corners
        let hx0: Float = 15.4, hx1: Float = 18.5, hz0: Float = -31.15, hz1: Float = -29.95, y0: Float = 0.34, y1: Float = 1.5, top: Float = 2.2, mid = (hz0 + hz1) / 2
        for x in [hx0 + 0.1, hx1 - 0.1] { for z in [hz0 + 0.1, hz1 - 0.1] { b.box(dark, V3(x - 0.07, 0, z - 0.07), V3(x + 0.07, y0, z + 0.07), skip: "") } }
        for k in 0..<5 { let h = (y1 - y0) / 5, y = y0 + Float(k) * h; b.box(k % 2 == 0 ? red : dim, V3(hx0, y, hz0), V3(hx1, y + h, hz1), skip: "") }
        for x in [hx0, hx1] { let s: Float = x == hx0 ? -1 : 1, a = V3(x, y1, hz1), c = V3(x, y1, hz0), e = V3(x, top, mid); s > 0 ? b.quad(red, a, c, e, e) : b.quad(red, c, a, e, e); for z in [hz0, hz1] { b.box(white, V3(x - 0.05, y0, z - 0.05), V3(x + 0.05, y1, z + 0.05), skip: "") } }
        for (z, s) in [(hz0, Float(-1)), (hz1, 1)] { let run = abs(z - mid) + 0.24, rise = top - y1, a = atan2(rise, abs(z - mid)), len = run / cos(a), g = SCNBox(width: CGFloat(hx1 - hx0 + 0.4), height: 0.07, length: CGFloat(len), chamferRadius: 0.015); let m = Mats.tex("roof", rough: 0.85, tint: hex(0x9aa0a8)).copy() as! SCNMaterial; for q in [m.diffuse, m.normal] { q.contentsTransform = SCNMatrix4MakeScale(2.4, 0.8, 1); q.wrapS = .repeat; q.wrapT = .repeat }; g.materials = [m]; let n = SCNNode(geometry: g); n.simdPosition = V3((hx0 + hx1) / 2, top + 0.04 - sin(a) * len / 2, mid + s * cos(a) * len / 2); n.simdEulerAngles.x = s * a; still.add(n) }
        // the little door with its ladder
        b.box(white, V3(15.55, y0 + 0.02, hz1), V3(16.25, 1.2, hz1 + 0.03), skip: ""); b.box(hole, V3(15.62, y0 + 0.02, hz1 + 0.02), V3(16.18, 1.13, hz1 + 0.04), skip: "")
        do { let g = SCNBox(width: 0.5, height: 0.04, length: 1.02, chamferRadius: 0.005); g.materials = [wood]; let n = SCNNode(geometry: g); n.simdPosition = V3(15.9, 0.19, -29.47); n.simdEulerAngles.x = 0.36; still.add(n)
            for k in 0..<5 { let r = SCNBox(width: 0.48, height: 0.035, length: 0.04, chamferRadius: 0.005); r.materials = [dark]; let q = SCNNode(geometry: r); q.simdPosition = V3(0, 0.035, -0.4 + Float(k) * 0.2); n.add(q) } }
        // the shelf with three nests
        let s0: Float = 16.42, s1: Float = 18.38, sz: Float = -29.33; b.box(wood, V3(s0, 0.42, hz1), V3(s1, 0.5, sz), skip: ""); b.box(wood, V3(s0, 0.5, sz - 0.04), V3(s1, 0.62, sz), skip: "")
        for k in 0..<4 { let x = s0 + Float(k) * (s1 - s0) / 3; b.box(white, V3(x - 0.025, 0.42, hz1), V3(x + 0.025, 0.86, sz), skip: "") }; for x in [s0 + 0.1, s1 - 0.1] { b.box(dark, V3(x - 0.05, 0, sz - 0.14), V3(x + 0.05, 0.42, sz - 0.04), skip: "") }
        root.add(b.node(shadow: true))
        func nest(_ p: V3, _ r: CGFloat) {
            for (k, (y, w)) in [(Float(-0.05), CGFloat(1)), (0.0, 1.06)].enumerated() { let g = SCNTorus(ringRadius: r * w, pipeRadius: r * 0.3); g.ringSegmentCount = 18; g.pipeSegmentCount = 8; g.materials = [k == 0 ? straw2 : straw]; let n = SCNNode(geometry: g); n.simdPosition = p + V3(0, y, 0); still.add(n) }
            let c = SCNCylinder(radius: r, height: 0.05); c.materials = [straw2]; let n = SCNNode(geometry: c); n.simdPosition = p + V3(0, -0.05, 0); still.add(n)
            for k in 0..<12 { let g = SCNBox(width: 0.012, height: 0.012, length: r * 1.1, chamferRadius: 0); g.materials = [k % 2 == 0 ? straw : straw2]; let a = Float(k) * 0.55, n = SCNNode(geometry: g); n.simdPosition = p + V3(cos(a) * Float(r) * 1.05, 0.05 + Float(k % 3) * 0.015, sin(a) * Float(r) * 1.05); n.simdEulerAngles = V3(Float(k % 3) * 0.25 - 0.25, a * 2.3, 0); still.add(n) }
        }
        for (i, p) in Self.nests.enumerated() { nest(p, i < 3 ? 0.18 : 0.24) }; let brood = V3(18.98, 0.1, -29.0); nest(brood, 0.25)
        for k in 0..<46 { let f = Float(k), g = SCNBox(width: 0.014, height: 0.01, length: 0.26, chamferRadius: 0); g.materials = [k % 2 == 0 ? straw : straw2]; let n = SCNNode(geometry: g); n.simdPosition = V3(x0 + 0.3 + (f * 0.618).truncatingRemainder(dividingBy: 1) * (x1 - x0 - 0.6), 0.045, z1 - 0.3 - (f * 0.377).truncatingRemainder(dividingBy: 1) * 2.9); n.simdEulerAngles.y = f * 1.9; still.add(n) }
        // where they eat and drink
        let tray = SCNCylinder(radius: 0.27, height: 0.09), corn = SCNCylinder(radius: 0.23, height: 0.092), bowl = SCNCylinder(radius: 0.21, height: 0.12), water = SCNCylinder(radius: 0.18, height: 0.122); tray.materials = [dark]; corn.materials = [Mats.solid(hex(0xf2b632), rough: 0.9)]; bowl.materials = [slate]; water.materials = [Mats.solid(hex(0x6fc0e8), rough: 0.1)]
        for (g, x, z) in [(tray, 15.0, -27.5), (corn, 15.0, -27.5), (bowl, 18.9, -27.6), (water, 18.9, -27.6)] as [(SCNGeometry, Float, Float)] { let n = SCNNode(geometry: g); n.simdPosition = V3(x, 0.09, z); still.add(n) }
        root.add(still.flattenedClone())
        let g = SCNPlane(width: 1.5, height: 0.44); g.cornerRadius = 0.04; g.materials = [Mats.board("🐔 Chickens")]; let sign = SCNNode(geometry: g), post = Build(); post.box(dark, V3(14.76, 0, -26.1), V3(14.84, 0.7, -26.02), skip: ""); sign.simdPosition = V3(14.8, 0.78, -25.98); sign.simdEulerAngles.x = -0.18; root.add(post.node(shadow: true), sign)
        hens = [Hen("hen", at: V3(16.0, 0, -27.6), scale: 1.15, seed: 0.3), Hen("henw", at: V3(17.3, 0, -28.1), scale: 1.12, seed: 1.9), Hen("hen", at: V3(18.3, 0, -26.9), scale: 1.08, seed: 3.1), Hen("henw", at: V3(15.1, 0, -28.2), scale: 1.1, seed: 4.6), Hen("cock", at: V3(17.0, 0, -26.8), scale: 1.32, seed: 5.5), Hen("hen", at: brood + V3(0, 0, 0), scale: 1.15, seed: 2.2, sits: true)]
        for h in hens { alive.add(h.root) }
        for k in 0..<3 { let n = Kit.node("chick"); n.simdPosition = V3(16.2 + Float(k) * 0.25, 0, -27.3); n.simdScale = V3(repeating: 1.05); chicks.append(n); alive.add(n) }
        root.add(alive)
    }
    /// Returns a sound to play
    func update(_ dt: Float, _ t: Float, _ who: V3, near: Bool) -> String? {
        alive.isHidden = !near; guard near else { return nil }; quiet = max(0, quiet - dt); var cry: String?
        for h in hens where h.update(dt, t, who) && quiet <= 0 { quiet = 2.2; cry = "cluck" }
        let m = hens[0].root, b = m.simdEulerAngles.y
        for (k, c) in chicks.enumerated() { // they run after their mother
            let a = b + .pi + (Float(k) - 1) * 0.75, to = Self.inside(m.simdPosition + V3(sin(a), 0, cos(a)) * (0.42 + Float(k % 2) * 0.12)); var d = to - c.simdPosition; d.y = 0; let l = simd_length(d), v = min(1.9, l * 3)
            if l > 0.1 { c.simdPosition += d / l * v * dt; c.simdEulerAngles.y = atan2(d.x, d.z) }; c.simdPosition.y = abs(sin(t * 13 + Float(k) * 2)) * min(1, v) * 0.05; c.simdEulerAngles.x = l > 0.1 ? 0 : max(0, sin(t * 6 + Float(k) * 2.1)) * 0.4
        }
        let d = simd_distance(who, V3(16.8, 0, -28)); if d < 9 { morning -= dt; if !crowed || morning <= 0 { crowed = true; morning = 24; quiet = 2; cry = "crow" } }
        return cry
    }
}
