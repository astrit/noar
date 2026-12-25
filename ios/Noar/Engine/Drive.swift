import SceneKit

/// Babi John's black C-Class. Its own space: nose at +z, on the ground at y = 0.
final class Merc {
    static let axles: [Float] = [1.47, -1.37], home = V3(6.95, 0.04, -12.75) // in the garage, nose to the yard
    let root = SCNNode(); private let body = SCNNode(), door = SCNNode(), wheel = SCNNode(); private var wheels: [SCNNode] = [], front: [SCNNode] = []
    private(set) var pos = Merc.home, yaw: Float = 0, speed: Float = 0, steer: Float = 0
    var open: Float = 0 // the driver's door
    private var spin: Float = 0, dive: Float = 0, roll: Float = 0
    init() {
        let glass = Mats.named("merc glass") { let m = Mats.sculpt().copy() as! SCNMaterial; m.transparency = 0.42; m.isDoubleSided = true; m.writesToDepthBuffer = false; return m }
        let g = Kit.node("merc_glass", mat: glass, shadow: false); g.renderingOrder = 4
        let hinge = V3(0.86, 0, 0.88), d = Kit.node("merc_door", -hinge); door.simdPosition = hinge; door.add(d)
        wheel.simdPosition = V3(0.37, 0.93, 0.5); wheel.simdEulerAngles.x = 0.42; let rim = Kit.node("merc_steer", shadow: false); wheel.add(rim)
        body.add(Kit.node("merc_body"), door, wheel, g); root.add(body)
        for (i, z) in Self.axles.enumerated() { for x in [Float(0.79), -0.79] { let k = SCNNode(), w = Kit.node("merc_wheel"); k.simdPosition = V3(x, 0.335, z); k.simdEulerAngles.y = x < 0 ? .pi : 0; k.add(w); root.add(k); wheels.append(w); if i == 0 { front.append(k) } } }
        for (z, y, a, w) in [(-2.352, 0.625, Float.pi, 0.5), (2.36, 0.425, 0, 0.46)] as [(Float, Float, Float, CGFloat)] { let p = SCNPlane(width: w, height: 0.11); p.cornerRadius = 0.012; p.materials = [Wheels.plate(Logo.text)]; let n = SCNNode(geometry: p); n.simdPosition = V3(0, y, z); n.simdEulerAngles.y = a; body.add(n) }
        place()
    }
    var ahead: V3 { V3(sin(yaw), 0, cos(yaw)) }
    /// A point of the car in the world
    func at(_ p: V3) -> V3 { pos + V3(p.x * cos(yaw) + p.z * sin(yaw), p.y, p.z * cos(yaw) - p.x * sin(yaw)) }
    func distance(_ p: V3) -> Float { let f = ahead, d = p - pos, s = min(max(simd_dot(d, f), -2.2), 2.2), q = d - f * s; return simd_length(SIMD2(q.x, q.z)) }
    /// Drag up to go, down to brake and then to go backwards, sideways to steer. Returns how hard it touched something.
    func drive(_ s: SIMD2<Float>, _ dt: Float, _ keep: (V3) -> V3) -> Float {
        let l = simd_length(s), gas: Float = l < 0.15 ? 0 : s.y > 0.45 ? -1 : min(1, l), old = speed, want: Float = gas < 0 ? (speed > 0.3 ? 0 : -3.2) : gas * 10.5
        let rate: Float = gas < 0 ? (speed > 0.3 ? 11 : 4) : gas == 0 ? 4.5 : speed < want ? 4.6 : 5; speed += min(max(want - speed, -rate * dt), rate * dt)
        steer = damp(steer, -s.x * (0.6 - 0.27 * min(1, abs(speed) / 10)), 7, dt); yaw += speed / 2.84 * tan(steer) * dt; pos += ahead * speed * dt
        // both ends of the car stay on the road: whatever pushes one end back also turns the car
        let f = at(V3(0, 0, 1.25)), b = at(V3(0, 0, -1.25)), f1 = keep(f), b1 = keep(b), push = simd_length(f1 - f) + simd_length(b1 - b)
        if push > 0.0001 { let v = f1 - b1; pos = V3((f1.x + b1.x) / 2, pos.y, (f1.z + b1.z) / 2); yaw = atan2(v.x, v.z); speed -= speed * min(1, push * 9) }
        dive = damp(dive, min(max((speed - old) / max(dt, 0.001), -11), 6) * -0.0035, 6, dt); roll = damp(roll, steer * speed * 0.011, 6, dt); spin += speed * dt / 0.334; if spin > 1000 { spin -= 320 * .pi }
        place(); return push
    }
    func stop(_ dt: Float) { speed = damp(speed, 0, 6, dt); steer = damp(steer, 0, 6, dt); dive = damp(dive, 0, 6, dt); roll = damp(roll, 0, 6, dt); if abs(speed) > 0.05 { pos += ahead * speed * dt } else { speed = 0 }; place() }
    private func place() {
        root.simdPosition = pos; root.simdEulerAngles.y = yaw; body.simdEulerAngles = V3(dive, 0, roll); door.simdEulerAngles.y = -open * 0.95
        for (i, w) in wheels.enumerated() { w.simdEulerAngles.x = i % 2 == 0 ? spin.truncatingRemainder(dividingBy: 2 * .pi) : -spin.truncatingRemainder(dividingBy: 2 * .pi) }
        for (i, k) in front.enumerated() { k.simdEulerAngles.y = (i == 1 ? .pi : 0) + steer }; wheel.childNodes[0].simdEulerAngles.z = -steer * 2.6
    }
    /// Where the driver's hands are, in the space of somebody who sits at `seat`
    func hands(_ seat: V3) -> (V3, V3) { let c = V3(0.37, 0.93, 0.5) - seat, a = -steer * 2.6
        func h(_ s: Float) -> V3 { let u = s * 0.17; return c + V3(u * cos(a), u * sin(a) * 0.92 + 0.02, u * sin(a) * 0.4 - 0.02) }; return (h(-1), h(1)) }
}

/// The family's own little road in front of the yard: a loop with coins, cones, a finish line and trees in the middle
final class Circuit {
    static let x0: Float = -8, x1: Float = 32, z0: Float = 21, z1: Float = 56, r: Float = 9, half: Float = 3.3
    let root = SCNNode(); private(set) var path: [V3] = [], solids: [(Float, Float, Float)] = []
    private var coins: [(V3, SCNNode)] = [], cones: [(at: V3, node: SCNNode, v: V3, wait: Float)] = [], gates = 0
    private(set) var laps = 0, got = 0, clock: Float = 0
    init(_ ground: (Float, Float) -> Float) {
        // the middle line, clockwise seen from above, starting where the drive comes in
        func arc(_ cx: Float, _ cz: Float, _ a: Float) { for k in 0...8 { let u = a + Float(k) / 8 * .pi / 2; path.append(V3(cx + cos(u) * Self.r, 0, cz + sin(u) * Self.r)) } }
        for x in stride(from: Float(8.8), to: Self.x1 - Self.r, by: 2.4) { path.append(V3(x, 0, Self.z0)) }
        arc(Self.x1 - Self.r, Self.z0 + Self.r, -.pi / 2); for z in stride(from: Self.z0 + Self.r + 2.4, to: Self.z1 - Self.r, by: 2.4) { path.append(V3(Self.x1, 0, z)) }
        arc(Self.x1 - Self.r, Self.z1 - Self.r, 0); for x in stride(from: Self.x1 - Self.r - 2.4, to: Self.x0 + Self.r, by: -2.4) { path.append(V3(x, 0, Self.z1)) }
        arc(Self.x0 + Self.r, Self.z1 - Self.r, .pi / 2); for z in stride(from: Self.z1 - Self.r - 2.4, to: Self.z0 + Self.r, by: -2.4) { path.append(V3(Self.x0, 0, z)) }
        arc(Self.x0 + Self.r, Self.z0 + Self.r, .pi); for x in stride(from: Self.x0 + Self.r + 2.4, to: 7.6, by: 2.4) { path.append(V3(x, 0, Self.z0)) }
        let b = Build(), tar = Mats.solid(hex(0x4a4c52), rough: 0.95), white = Mats.solid(hex(0xf2f2ee), rough: 0.8), dark = Mats.solid(hex(0x26272b), rough: 0.8), red = Mats.solid(hex(0xd42a2a), rough: 0.7), n = path.count
        func side(_ i: Int) -> V3 { let a = path[(i + n - 1) % n], c = path[(i + 1) % n], d = simd_normalize(c - a); return V3(-d.z, 0, d.x) } // to the right
        func strip(_ m: SCNMaterial, _ i: Int, _ u: Float, _ w: Float, _ y: Float) { let j = (i + 1) % n, s = side(i), e = side(j), h = V3(0, y, 0)
            b.quad(m, path[i] + s * w + h, path[i] + s * u + h, path[j] + e * u + h, path[j] + e * w + h, uv: 3) }
        for i in 0..<n { strip(tar, i, Self.half, -Self.half, 0.03); strip(white, i, -Self.half + 0.28, -Self.half + 0.14, 0.036); strip(white, i, Self.half - 0.14, Self.half - 0.28, 0.036); if i % 2 == 0 { strip(white, i, 0.07, -0.07, 0.036) }
            strip(i % 2 == 0 ? red : white, i, Self.half + 0.3, Self.half, 0.05); if path[i].x < 4.6 || path[i].x > 13 || path[i].z > 30 { strip(i % 2 == 0 ? red : white, i, -Self.half, -Self.half - 0.3, 0.05) } }
        b.quad(tar, V3(5.9, 0.028, 18.5), V3(11.7, 0.028, 18.5), V3(11.7, 0.028, 13), V3(5.9, 0.028, 13), uv: 3)
        for k in 0..<12 { for j in 0..<2 { let z = Self.z0 - Self.half + 0.3 + Float(k) * 0.5, x = 15 + Float(j) * 0.5; b.quad((k + j) % 2 == 0 ? white : dark, V3(x, 0.04, z + 0.5), V3(x + 0.5, 0.04, z + 0.5), V3(x + 0.5, 0.04, z), V3(x, 0.04, z)) } } // finish line
        for z in [Self.z0 - Self.half - 0.7, Self.z0 + Self.half + 0.7] { b.box(red, V3(15.4, 0, z - 0.1), V3(15.6, 3.9, z + 0.1), skip: ""); solids.append((15.5, z, 0.2)) }; b.box(red, V3(15.36, 3.8, Self.z0 - Self.half - 0.9), V3(15.64, 4.0, Self.z0 + Self.half + 0.9), skip: "")
        let s = VisitStage.sign("Noar's road", 3.6, 0.8); s.simdPosition = V3(15.4, 3.35, Self.z0); s.simdEulerAngles.y = -.pi / 2; root.add(b.node(shadow: true), s); root.childNodes[0].childNodes.forEach { $0.castsShadow = $0.geometry?.firstMaterial === red }
        for i in stride(from: 5, to: n - 2, by: 3) { let p = path[i] + side(i) * (i % 2 == 0 ? 1.5 : -1.5), c = Kit.node("scarab_lo", p + V3(0, 0.8, 0), scale: 1.5, shadow: false); coins.append((p, c)); root.add(c) }
        let orange = Mats.solid(hex(0xff6a1a), rough: 0.6)
        for k in 0..<5 { let c = SCNNode(), g = SCNCone(topRadius: 0.03, bottomRadius: 0.17, height: 0.62), w = SCNCone(topRadius: 0.09, bottomRadius: 0.125, height: 0.15), f = SCNBox(width: 0.46, height: 0.05, length: 0.46, chamferRadius: 0.02); g.materials = [orange]; w.materials = [white]; f.materials = [orange]
            for (q, y) in [(g, 0.33), (w, 0.36), (f, 0.025)] as [(SCNGeometry, Float)] { let m = SCNNode(geometry: q); m.simdPosition.y = y; if q === w { m.simdScale = V3(1.05, 1, 1.05) }; c.add(m) }
            let p = V3(20.5 - Float(k) * 5, 0, Self.z1 + (k % 2 == 0 ? 0.9 : -0.9)); c.simdPosition = p; cones.append((p, c, .zero, 0)); root.add(c) }
        for (m, x, z, k, r) in [("tree", 4, 34, 1.2, 0.7), ("tree", 19, 45, 1.35, 0.7), ("pine", 11, 46, 1.5, 0.6), ("pine", 1.5, 45, 1.3, 0.6), ("tree", 23, 33, 1.1, 0.7), ("hay", 12, 33, 1.2, 1.0), ("hay", 14.2, 34.5, 1.2, 1.0), ("sheep", 8, 40, 1, 0.6), ("sheep", 10, 41.5, 0.9, 0.6), ("sheep", 15, 40, 1, 0.6)] as [(String, Float, Float, Float, Float)] {
            root.add(Kit.node(m, V3(x, ground(x, z), z), yaw: x, scale: k)); solids.append((x, z, r)) }
        for (x, z, k) in [(-19, 30, 1.9), (-20, 47, 2.2), (-14, 66, 2.1), (5, 69, 2.3), (24, 68, 2.0), (42, 62, 2.4), (45, 40, 2.1), (44, 22, 1.8)] as [(Float, Float, Float)] { root.add(Kit.node("pine", V3(x, ground(x, z), z), yaw: x, scale: k)) }
    }
    /// Keeps one end of the car on the drive, in the garage or on the field
    func keep(_ p: V3) -> V3 {
        var q = p
        if q.z < 14 { if q.x < 5.4 || q.x > 12.2 { q.z = 14 } else { q.x = min(max(q.x, 6.6), 11.0); if q.z < -9.6 { if q.x > 8.6 { q.z = -9.6 } else { q.x = min(max(q.x, 6.86), 7.66) } }; q.z = max(q.z, -14.1) } }
        else { q.x = min(max(q.x, -12.5), 36.5); q.z = min(q.z, 60.5) }
        for (x, z, r) in solids { let d = SIMD2(q.x - x, q.z - z), l = simd_length(d), m = r + 0.85; if l < m { let u = l < 0.01 ? SIMD2<Float>(1, 0) : d / l; q.x = x + u.x * m; q.z = z + u.y * m } }
        return q
    }
    enum Hit { case coin, cone, lap(Int, Int), none }
    func update(_ dt: Float, _ t: Float, car: Merc, driving: Bool) -> [Hit] {
        for (_, n) in coins { n.simdEulerAngles.y = t * 2 }
        var out: [Hit] = []
        for i in cones.indices where cones[i].wait > 0 { cones[i].wait -= dt; let n = cones[i].node; cones[i].v.y -= 12 * dt; n.simdPosition += cones[i].v * dt; if n.simdPosition.y < 0.12 { n.simdPosition.y = 0.12; cones[i].v *= 0.5; cones[i].v.y = 0 } else { n.simdEulerAngles += V3(5, 3, 2) * dt }
            if cones[i].wait <= 0 { n.simdPosition = cones[i].at; n.simdEulerAngles = .zero; cones[i].v = .zero } }
        guard driving else { return out }; clock += dt
        for (p, n) in coins where !n.isHidden && car.distance(p) < 1.35 { n.isHidden = true; got += 1; out.append(.coin) }
        for i in cones.indices where cones[i].wait <= 0 && car.distance(cones[i].at) < 1.05 { cones[i].wait = 7; cones[i].v = car.ahead * car.speed * 0.8 + V3(0, 3.6, 0); out.append(.cone) }
        // once round: past the far right, the back, the far left, and over the line
        let p = car.pos; switch gates % 4 { case 0 where p.x > 28 && p.z > 34: gates += 1; case 1 where p.z > 52 && p.x < 12: gates += 1; case 2 where p.x < -4 && p.z < 40: gates += 1
        case 3 where p.x > 15 && p.z < 27: gates += 1; laps += 1; out.append(.lap(laps, Int(clock.rounded()))); clock = 0; for (_, n) in coins { n.isHidden = false }
        default: break }
        if gates == 0, p.x < 15 { clock = 0 }
        return out
    }
    #if DEBUG
    /// The stick for somebody who drives by himself
    func auto(_ car: Merc) -> SIMD2<Float> {
        var to = V3(8.8, 0, 19); if car.pos.z > 15 { let i = path.indices.min { simd_distance(path[$0], car.pos) < simd_distance(path[$1], car.pos) }!; to = path[(i + 3) % path.count] }
        let d = to - car.pos, a = remainder(atan2(d.x, d.z) - car.yaw, 2 * .pi); return SIMD2(min(max(-a * 1.6, -1), 1), -0.75) }
    #endif
}
