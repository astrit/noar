import SceneKit

/// Walking around Gurrakoc: the Malsija house, the 300 m road that starts on its left, and the Bibaj house (Dajt) at the other end.
/// Everything moves on the render thread; the interface sends commands through `send`.
final class VisitStage: Stage {
    enum Step { case home, gate, walk, dajt, tug, photo, free }
    enum Command { case stick(SIMD2<Float>), tap(SIMD2<Float>, Float), endTalk, talk(Voice), speaker(Voice), flag(Voice), photo, look, tug, go, pull, crowning, crown, present(Voice?, Bool), ropes, tattoos }
    enum Event { case talk(Voice, Int), near(Voice?), met(Set<Voice>), metres(Int?), flowers(Int), toast(String), say(String, Voice), sfx(String), rope(Float), won }

    let scene = SCNScene(), camera = makeCamera(fov: 58)
    var emit: (Event) -> Void = { _ in }
    var autopilot = false
    var screen: Float = 0.46 // width over height
    static let gateZ: Float = -20, dajtZ: Float = -320, seg: Float = 12, photoAt = V3(19.1, 0, -3.9)
    private struct Person { var body: Noar, at: V3, yaw: Float, stand: V3 }
    private let light: Lighting, noar: Noar, cat = Cat(), kian = Noar(who: .kian)
    private var people: [Voice: Person] = [:], badges: [Voice: SCNNode] = [:], slices: [(Float, SCNNode)] = [], ridge = SCNNode(), gate: [SCNNode] = [], arrow = SCNNode()
    private var blooms: [(V3, SCNNode)] = [], flock: [SCNNode] = [], solid: [(Float, Float, Float)] = []
    private var step = Step.home, met: Set<Voice> = [], talking: Voice?, speaking: Voice?, t: Float = 0, pos = V3(12.8, 0, 8.6), yaw: Float = .pi, vel = SIMD2<Float>.zero
    private var stick = SIMD2<Float>.zero, goal: SIMD2<Float>?, stuck: Float = 0, near: Voice?, eye = V3(0, 5, 17), look = V3(0, 1, 5), first = true, open: Float = 0, picked = 0, metres: Int?, said = 0, wait: Float = 0, crossed = false, start: Float = 4.2, flags: [Voice: SCNNode] = [:], raised: Set<Voice> = [], bump: Float = 0, auto: Float = 0, tries = 0, steps = SCNNode(), detour: Float = 0, bend: Float = 1
    private var jump: String?
    private var match: TugOfWar?
    private var posed: Bool { step == .photo || step == .tug }
    private let lock = NSLock(); private var queue: [Command] = []
    func send(_ c: Command) { lock.withLock { queue.append(c) } }

    /// Level lawn around both houses, rolling hills everywhere else
    static func ground(_ x: Float, _ z: Float) -> Float {
        let a = x > 0 && z > -60 ? max(0, x - 23) : abs(x), k = max(ease((-z - 14) / 9) * ease((z + 321) / 9), 0), flat = ease((a - 13) / 14)
        return Village.hill(x, z) * lerp(flat, 1, k) - (1 - k) * 0.02
    }

    init(hat: Hat) {
        let th = Theme.all[6]; light = Lighting(scene, th); noar = Noar(hat: hat); Mats.setBend(0, 0, 0)
        let R = scene.rootNode, h = Self.ground; R.add(camera, noar.root, cat.root, kian.root)
        // the two gardens
        let b = Build(), paving = Mats.tex("floor_stone", rough: 0.9, tint: hex(0xe8dcc4)), wood = Mats.solid(hex(0x9a6a3c), rough: 0.9), dark = Mats.solid(hex(0x7a4a26), rough: 0.8)
        b.terrain(Village.grass, x0: -75, x1: 75, z0: 34, z1: -24.3, nx: 76, nz: 36, uv: 5, h)
        b.terrain(Village.grass, x0: -75, x1: 75, z0: -311.7, z1: -400, nx: 76, nz: 44, uv: 5, h)
        for (x0, x1, z0, z1) in [(-1.7, 1.7, 14, -24), (1.7, 5.45, 0.4, -2.2), (-1.7, 1.7, -312, -324.5)] as [(Float, Float, Float, Float)] { b.quad(paving, V3(x0, 0.02, z0), V3(x1, 0.02, z0), V3(x1, 0.02, z1), V3(x0, 0.02, z1), uv: 3.3) }
        for s in [Float(-1), 1] { // fence beside the gate, and gate posts
            for x in stride(from: Float(3.75), to: s < 0 ? 16 : 44, by: 2) { b.box(wood, V3(s * x - 0.09, -0.3, Self.gateZ - 0.09), V3(s * x + 0.09, 1.05, Self.gateZ + 0.09)) }
            for y in [Float(0.42), 0.78] { b.box(wood, V3(min(s * 2, s < 0 ? -16 : 44), y, Self.gateZ - 0.045), V3(max(s * 2, s < 0 ? -16 : 44), y + 0.13, Self.gateZ + 0.045), skip: "") }
            b.box(dark, V3(s * 1.95 - 0.13, -0.2, Self.gateZ - 0.13), V3(s * 1.95 + 0.13, 1.6, Self.gateZ + 0.13))
            let g = Build(); for y in [Float(0.3), 0.62, 0.94] { g.box(wood, V3(s < 0 ? 0 : -1.8, y, -0.04), V3(s < 0 ? 1.8 : 0, y + 0.13, 0.04), skip: "") }; g.box(wood, V3(s < 0 ? 1.6 : -1.72, 0.2, -0.05), V3(s < 0 ? 1.72 : -1.6, 1.15, 0.05), skip: "")
            let n = g.node(shadow: true); n.simdPosition = V3(s * 1.85, 0, Self.gateZ); gate.append(n); R.add(n)
        }
        // the house and its drive, and Uncle Astrit's table with his computer
        R.add(Malsija.drive(b, x0: 5.9, x1: 11.7, z0: 13, z1: -10))
        b.box(wood, V3(-5.2, 0.7, -3.6), V3(-3.0, 0.79, -2.7), skip: ""); for (x, z) in [(-3.1, -3.5), (-5.1, -3.5), (-3.1, -2.8), (-5.1, -2.8)] as [(Float, Float)] { b.box(wood, V3(x - 0.06, 0, z - 0.06), V3(x + 0.06, 0.72, z + 0.06)) }
        b.box(dark, V3(-4.5, 0.4, -4.4), V3(-3.7, 0.47, -3.8), skip: ""); b.box(dark, V3(-4.42, 0, -4.3), V3(-3.78, 0.4, -3.9))
        let steel = Mats.solid(hex(0xb8bec8), rough: 0.35, metal: 0.7); b.box(steel, V3(-4.45, 0.79, -3.45), V3(-3.75, 0.815, -3.0), skip: ""); b.box(steel, V3(-4.45, 0.81, -3.0), V3(-3.75, 1.18, -2.97), skip: "")
        let st = Build(); st.box(Mats.tex("wall_lime"), Self.photoAt + V3(-2.45, 0, -4.7), Self.photoAt + V3(2.45, 0.42, -3.3), uv: 2); st.box(Mats.tex("wall_lime"), Self.photoAt + V3(-2.3, 0.4, -4.7), Self.photoAt + V3(2.3, 0.84, -3.95), uv: 2); steps = st.node(shadow: true); steps.isHidden = true; R.add(steps) // only for the photo
        R.add(b.node(shadow: true), Kit.card(0.24, 0.24, Mats.named("logo") { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = Mats.image("face_noar", "png"); return m }, V3(-4.1, 1.0, -2.955), billboard: false))
        // houses, trees, animals
        func put(_ n: SCNNode, _ x: Float, _ z: Float, _ y: Float = 0) { n.simdPosition = V3(x, h(x, z) + y, z); R.add(n) }
        func house(_ k: Int, _ x: Float, _ z: Float, _ y: Float, _ name: String? = nil) { let n = Village.house(k); n.simdEulerAngles.y = y; put(n, x, z, 0.06); if let name { let s = Self.sign(name, 3.5, 0.62); s.simdPosition = V3(0, 3.38, 0.16); n.add(s) } }
        let own = Malsija.house(); own.simdPosition = V3(19, 0, -9); let shade = Malsija.pergola(); shade.simdPosition = V3(25.7, 0, -5.6); R.add(own, shade)
        let board = SCNNode(), bp = Build(); bp.box(dark, V3(-1.0, 0, -0.05), V3(-0.9, 1.5, 0.05)); bp.box(dark, V3(0.9, 0, -0.05), V3(1.0, 1.5, 0.05)); let bs = Self.sign("Familja Malsija", 2.1, 0.5); bs.simdPosition = V3(0, 1.25, 0.08); board.add(bp.node(shadow: true), bs); board.simdPosition = V3(14.4, 0, 1.2); board.simdEulerAngles.y = -0.15; R.add(board)
        house(1, -5.6, -325, 0.2, "Familja Bibaj")
        house(2, -17, -13, 0.7); house(1, -23, 2, 1.1); house(2, 46, -12, -0.9); house(0, 15, -331, -0.6); house(2, -18, -342, 0.4)
        for (x, z, s) in [(-13, -6, 1.5), (-9, -17.5, 1.3), (-12, 9, 1.6), (22, -24, 2.1), (4.6, -326, 1.3), (-8, -333, 1.8), (8.5, -334, 1.7), (1, -338, 2), (-13, -318, 1.6), (13, -317, 1.5), (4, -350, 2.3), (-20, -345, 2.3)] as [(Float, Float, Float)] { put(Kit.node("pine", yaw: x, scale: s), x, z) }
        for (x, z, s) in [(5.4, -18.5, 1.05), (10, -21.5, 1.2), (31, -17, 1.3), (34.5, -9, 1.2), (36, 6, 1.3), (-11, -1, 1), (-15, 5, 1.2)] as [(Float, Float, Float)] { put(Kit.node("tree", yaw: x, scale: s), x, z) }
        for (m, x, z, y, s) in [("hay", 30.4, 2.6, 0.5, 1.1), ("hay", 32.0, 4.0, 1.2, 1.1), ("sheep", 28.4, 6.9, 0.9, 1), ("sheep", 30.8, 7.4, 2.2, 0.85), ("sheep", -8.5, 3, 1.8, 1), ("cart", -9.2, -12.5, -0.6, 1), ("hay", 8.4, -319, 0.5, 1.15), ("sheep", -7, -319, 0.8, 1), ("sheep", -8.4, -321.5, 2, 0.9), ("pot", -7, -2.4, 0, 0.6)] as [(String, Float, Float, Float, Float)] { put(Kit.node(m, yaw: y, scale: s), x, z) }
        for k in 0..<26 { let x = (k % 2 == 0 ? -1 : 1) * (2.4 + Float(k % 5) * 0.5), z = 9 - Float(k) * 1.12; if x > 0 || z > 2 || (z < -7 && z > -11) { put(Kit.node("flowers", yaw: Float(k), scale: 0.9 + Float(k % 3) * 0.15, mat: World.leaf, shadow: false), x, z) } }
        put(Village.flag("flag_xk", .zero), -8, -8.6); put(Village.flag("flag_al", .zero), -10.4, -9)
        for (v, f, x, z) in [(.astrit, "flag_se", -5.1, -10.6), (.gona, "flag_ch", 19.6, -1.6), (.lulja, "flag_ch", -2.7, -18.6)] as [(Voice, String, Float, Float)] { let n = Village.flag(f, .zero); n.simdScale = V3(repeating: 0.74); n.isHidden = true; n.childNodes[1].simdPosition.y = 0.7; put(n, x, z); flags[v] = n }
        put(Village.flag("flag_xk", .zero), 3.4, -321)
        // the road, one slice at a time
        let w = World(th, seed: 77); for i in 2..<26 { let n = w.village(i); slices.append((-Float(i) * Self.seg - Self.seg / 2, n)); R.add(n) }
        for (z, m) in [(-24, 300), (-120, 200), (-220, 100)] as [(Float, Int)] { let s = SCNNode(), p = Build(); p.box(dark, V3(-0.06, 0, -0.06), V3(0.06, 1.9, 0.06)); let g = Self.sign("Dajt \(m) m", 1.5, 0.5); g.simdPosition = V3(0, 1.65, 0.08); s.add(p.node(shadow: true), g); s.simdPosition = V3(2.75, 0, z); s.simdEulerAngles.y = -0.25; R.add(s) }
        for k in 0..<8 { let p = V3(k % 2 == 0 ? -1.7 : 1.7, 0, -42 - Float(k) * 33), n = SCNNode(); n.add(Kit.node("flowers", scale: 1.5, mat: World.leaf), Kit.card(2.2, 2.2, Mats.glow("rays", hex(0xffd36a), 0.45), V3(0, 0.5, -0.2))); n.simdPosition = p; blooms.append((p, n)); R.add(n) }
        for k in 0..<4 { let n = Kit.node("sheep", V3(8 + Float(k) * 1.5, 0, -170 - Float(k % 2) * 1.1), yaw: -.pi / 2); flock.append(n); R.add(n) }
        ridge = Village.mountains(3, height: 58, width: 460); R.add(ridge)
        // the family
        func person(_ v: Voice, _ x: Float, _ z: Float, _ yaw: Float, stand: V3, seat: Bool = false) {
            let n = Noar(who: Noar.Who(rawValue: v.rawValue)!); n.seated = seat; n.root.simdPosition = V3(x, 0, z); n.root.simdEulerAngles.y = yaw; R.add(n.root); people[v] = Person(body: n, at: V3(x, 0, z), yaw: yaw, stand: stand)
            let g = SCNNode(); g.add(Kit.node("scarab", scale: 0.55, shadow: false), Kit.card(1.3, 1.3, Mats.glow("rays", hex(0xffd36a), 0.55), V3(0, 0.1, -0.1))); g.isHidden = true; badges[v] = g; R.add(g)
        }
        person(.mum, 14.1, 6.0, -0.3, stand: V3(-1.05, 0, 0.55)); person(.gona, 21.1, 3.0, 0.4, stand: V3(-1.05, 0, 0.55)); person(.sokol, 26.45, -5.45, -0.3, stand: V3(-1.15, 0, 0.75), seat: true)
        person(.marta, 17.1, -6.4, 0.35, stand: V3(1.0, 0, 0.55)); person(.astrit, -4.1, -4.0, 0.15, stand: V3(1.75, 0, 1.0), seat: true); person(.lona, -3.05, -5.2, 0.1, stand: V3(1.0, 0, 0.6)); person(.lulja, -3.4, -14.2, 0.5, stand: V3(1.0, 0, 0.55))
        person(.dad, 1.35, -18.7, -0.3, stand: V3(-1.05, 0, 0.6)); person(.beni, -1.1, -318, 0.35, stand: V3(1.1, 0, 0.7)); person(.besnik, -2.5, -319.3, 0.3, stand: V3(1.05, 0, 0.6)); person(.burim, 2.0, -320.2, -0.25, stand: V3(-1.05, 0, 0.6))
        // the rest of familja Malsija on the lawn, and of familja Bibaj at their house
        person(.zef, 24.4, -3.4, 0.2, stand: V3(-1.05, 0, 0.7)); person(.agron, 28.9, 0.4, -0.5, stand: V3(-1.05, 0, 0.55)); person(.bekim, 27.6, -0.9, 0.2, stand: V3(-0.9, 0, 0.75)); person(.ndreca, 30.2, -0.8, -0.8, stand: V3(-0.6, 0, 1.0))
        person(.uka, -4.2, -320.6, 0.4, stand: V3(1.0, 0, 0.6)); person(.teodor, -5.8, -321.2, 0.5, stand: V3(1.0, 0, 0.6)); person(.anton, 3.6, -321.6, -0.4, stand: V3(-1.0, 0, 0.6)); person(.kastriot, 5.2, -320.9, -0.5, stand: V3(-1.0, 0, 0.6)); person(.blerim, 6.5, -322.3, -0.6, stand: V3(-1.0, 0, 0.6)); person(.ferdinand, -7.2, -322.4, 0.6, stand: V3(1.0, 0, 0.6))
        solid = [(-3.5, -3.2, 0.55), (-4.1, -3.2, 0.55), (-4.7, -3.2, 0.55), (26.45, -5.8, 0.6), (25.0, -6.7, 0.7), (25.8, -6.7, 0.7), (23.8, -3.7, 0.1), (27.6, -3.7, 0.1), (23.8, -5.6, 0.1), (27.6, -5.6, 0.1), (14.4, 1.2, 0.7), (30.4, 2.6, 0.95), (32.0, 4.0, 0.95), (28.4, 6.9, 0.5), (-9.2, -12.5, 1.5), (8.4, -319, 1.3)]
            + stride(from: Float(6), through: 23.4, by: 1.3).map { ($0, -10.3, 1.5) } + stride(from: Float(-9), through: -2.4, by: 1.3).map { ($0, -326.6, 1.6) }
        do { let c = Build(); Malsija.chair(c, Mats.solid(hex(0x3a2f2a), rough: 0.85), 26.45, -5.62); R.add(c.node(shadow: true)) }
        // guiding arrow on the ground
        let a = Build(), gold = Mats.solid(hex(0xffc21f), rough: 0.35, metal: 0.4); for z in [Float(0), 0.42] { a.quad(gold, V3(-0.34, 0, z), V3(0, 0, z + 0.32), V3(0, 0, z + 0.54), V3(-0.34, 0, z + 0.22)); a.quad(gold, V3(0, 0, z + 0.32), V3(0.34, 0, z), V3(0.34, 0, z + 0.22), V3(0, 0, z + 0.54)) }
        gold.isDoubleSided = true; gold.emission.contents = hex(0x7a4a00).ui; let an = a.node(); an.childNodes.forEach { $0.castsShadow = false }; an.castsShadow = false; arrow.add(an); R.add(arrow)
        kian.root.simdPosition = V3(2.3, 0, -17.6); cat.root.simdPosition = V3(11.7, 0, 9.2)
        light.set(indoor: 0); light.sun.light!.orthographicScale = 13; light.sun.light!.shadowMapSize = CGSize(width: 3072, height: 3072)
        update(0.016)
    }
    /// A painted wooden board
    static func sign(_ text: String, _ w: CGFloat, _ h: CGFloat) -> SCNNode {
        let m = Mats.named("sign " + text) {
            let z = CGSize(width: 1024, height: 1024 * h / w), img = UIGraphicsImageRenderer(size: z, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }()).image { c in
                UIColor(red: 0.42, green: 0.24, blue: 0.12, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: z))
                for i in 0..<14 { UIColor(white: 0, alpha: i % 2 == 0 ? 0.09 : 0.03).setFill(); c.fill(CGRect(x: 0, y: z.height * CGFloat(i) / 14, width: z.width, height: z.height / 30)) }
                UIColor(red: 0.95, green: 0.72, blue: 0.25, alpha: 1).setStroke(); let p = UIBezierPath(rect: CGRect(origin: .zero, size: z).insetBy(dx: 18, dy: 18)); p.lineWidth = 9; p.stroke()
                var s = z.height * 0.62; func font() -> UIFont { UIFont(name: "NoarCarved", size: s) ?? .boldSystemFont(ofSize: s) }; while (text as NSString).size(withAttributes: [.font: font()]).width > z.width - 90 { s *= 0.95 }
                let at: [NSAttributedString.Key: Any] = [.font: font(), .foregroundColor: UIColor(red: 1, green: 0.9, blue: 0.66, alpha: 1)], q = (text as NSString).size(withAttributes: at); (text as NSString).draw(at: CGPoint(x: (z.width - q.width) / 2, y: (z.height - q.height) / 2), withAttributes: at)
            }
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = img; m.roughness.contents = NSNumber(value: 0.8); m.isDoubleSided = true; return m }
        let g = SCNBox(width: w, height: h, length: 0.07, chamferRadius: 0.01); g.materials = [m, Mats.solid(hex(0x5a3318)), m, Mats.solid(hex(0x5a3318)), Mats.solid(hex(0x5a3318)), Mats.solid(hex(0x5a3318))]; return SCNNode(geometry: g)
    }

    // MARK: story steps
    private func begin(_ v: Voice) {
        guard talking == nil, let p = people[v], !p.body.root.isHidden else { return }
        talking = v; speaking = nil; goal = nil; stick = .zero; near = nil; emit(.near(nil)); emit(.talk(v, picked))
    }
    private func finish() {
        guard let v = talking else { return }; talking = nil; speaking = nil; met.insert(v); emit(.met(met))
        switch step {
        case .home where Gurrakoc.hosts.allSatisfy(met.contains): step = .gate; emit(.toast("Dad John is at the gate!"))
        case .gate where v == .dad: step = .walk; emit(.sfx("stone")); emit(.toast("Off to Dajt!")); move(.mum, V3(0.35, 0, -319.1), -0.1)
        case .dajt where v == .beni: step = .tug
        default: break
        }
    }
    private func move(_ v: Voice, _ p: V3, _ y: Float) { people[v]!.at = p; people[v]!.yaw = y; people[v]!.body.root.simdPosition = p; people[v]!.body.root.simdEulerAngles.y = y }
    private func pose() { // everybody on and in front of the step
        let c = Self.photoAt; endMatch(); step = .photo; talking = nil; pos = c + V3(-0.42, 0, 1.0); open = 1
        steps.isHidden = false
        for (v, x, y, z) in [(.agron, -1.76, 0.84, -4.3), (.lona, -0.88, 0.84, -4.3), (.astrit, 0, 0.84, -4.3), (.ndreca, 0.88, 0.84, -4.3), (.bekim, 1.76, 0.84, -4.3), (.gona, -2.0, 0.42, -3.62), (.marta, -0.95, 0.42, -3.6), (.sokol, 0, 0.42, -3.6), (.zef, 0.95, 0.42, -3.6), (.lulja, 2.0, 0.42, -3.62), (.dad, -1.42, 0, -2.75), (.mum, 1.42, 0, -2.75)] as [(Voice, Float, Float, Float)] { people[v]!.body.seated = false; people[v]!.body.root.simdPosition = c + V3(x, y, z + 0.0); people[v]!.body.root.simdEulerAngles.y = -x * 0.1 }
        pos = c + V3(-0.5, 0, -2.4); kian.root.simdPosition = c + V3(0.45, 0, -2.35); cat.root.simdPosition = c + V3(0, 0, -1.9); kian.root.simdEulerAngles.y = 0; cat.root.simdEulerAngles.y = 0; yaw = 0; arrow.isHidden = true; first = true
    }
    private func endMatch() { match?.root.removeFromParentNode(); match = nil; noar.grip = nil; kian.grip = nil; noar.gaze = nil; kian.gaze = nil; for p in people.values { p.body.root.simdEulerAngles = V3(0, p.yaw, 0); p.body.grip = nil; p.body.gaze = nil } }
    private func startMatch() { // on the lawn of the Malsija house, both families on the rope
        endMatch(); start = 0; step = .tug; talking = nil; speaking = nil; near = nil; goal = nil; stick = .zero; met.formUnion(people.keys); arrow.isHidden = true; first = true; noar.setCrown(false)
        let m = TugOfWar(); match = m; scene.rootNode.addChildNode(m.root); for p in people.values { p.body.seated = false }; steps.isHidden = true; m.presenting = true; m.team = false
        pos = TugOfWar.at; m.place(bodies, cat, 0)
    }
    private var bodies: [Voice: Noar] { var b = people.mapValues(\.body); b[.noar] = noar; b[.kian] = kian; return b }
    private func settle() { // after the photo: free to wander
        endMatch(); step = .free; speaking = nil; steps.isHidden = true; for (v, p) in people { p.body.root.simdPosition = p.at; p.body.root.simdEulerAngles.y = p.yaw; p.body.seated = v == .sokol || v == .astrit }; pos = V3(-1, 0, -5); yaw = 0; first = true; metres = nil; emit(.metres(nil))
    }
    /// Who or what the arrow points to
    private var next: Voice? { switch step { case .home: Gurrakoc.hosts.filter { !met.contains($0) }.min { simd_distance(people[$0]!.at, pos) < simd_distance(people[$1]!.at, pos) }; case .gate: .dad; case .walk, .dajt: .beni; default: nil } }

    private func run(_ c: Command) {
        switch c {
        case let .stick(v): stick = talking == nil ? v : .zero; if simd_length(v) > 0.1 { goal = nil }
        case let .tap(p, aspect): // p: -1...1 across the screen, y up
            guard talking == nil, !posed else { return }
            let k = tan(Float(58) * .pi / 360), d = simd_normalize(camera.simdWorldRight * p.x * k * aspect + camera.simdWorldUp * p.y * k + camera.simdWorldFront), o = camera.simdPosition; guard d.y < -0.02 else { return }
            let q = o - d * (o.y / d.y); goal = SIMD2(q.x, max(q.z, pos.z - 26)); stuck = 0; tries = 0
            if let v = people.filter({ !$0.value.body.root.isHidden }).min(by: { simd_distance($0.value.at + V3(0, 0, -0.6), q) < simd_distance($1.value.at + V3(0, 0, -0.6), q) }), simd_distance(v.value.at + V3(0, 0, -0.6), q) < 1.7 { if simd_distance(v.value.at, pos) < 2.6 { begin(v.key) } else { let s = v.value.at + v.value.stand; goal = SIMD2(s.x, s.z) } }
        case .endTalk: finish()
        case let .talk(v): begin(v)
        case let .speaker(v): speaking = v
        case let .flag(v): raised.insert(v)
        case .photo: pose()
        case .look: settle()
        case .tug: startMatch()
        case .go: speaking = nil; match?.presenting = false; match?.phase = .pull
        case let .present(v, malsija): match?.star = v; match?.team = malsija
        case .ropes: match?.presenting = false; match?.star = nil; first = true
        case .tattoos: match?.tattoos = true
        case .pull: match?.tap()
        case .crowning: match?.phase = .crowning; first = true
        case .crown: noar.setCrown(true); match?.crowned = true
        }
    }
    private func turn(_ a: Float, _ b: Float, _ rate: Float, _ dt: Float) -> Float { var d = (b - a).truncatingRemainder(dividingBy: 2 * .pi); if d > .pi { d -= 2 * .pi }; if d < -.pi { d += 2 * .pi }; return a + d * (1 - exp(-rate * dt)) }
    private func follow(_ n: SCNNode, _ to: V3, _ dt: Float, _ top: Float) -> Float { // returns speed
        let d = to - n.simdPosition, l = simd_length(d); guard l > 0.35 else { return 0 }; let v = min(top, l * 2.6); n.simdPosition += d / l * v * dt; n.simdEulerAngles.y = turn(n.simdEulerAngles.y, atan2(d.x, d.z), 9, dt); return v
    }

    func update(_ raw: Float) {
        let dt = min(raw, 0.05); t += dt
        for c in lock.withLock({ let q = queue; queue = []; return q }) { run(c) }
        #if DEBUG
        if let s = lock.withLock({ let j = jump; jump = nil; return j }) { skip(s) }
        #endif
        if start > 0 { start -= dt; if start <= 0 { begin(.mum) } }
        // walking
        var want = stick; if talking != nil || step == .photo { want = .zero; goal = nil }
        if autopilot, talking == nil, let v = next { let s = people[v]!.at + people[v]!.stand; goal = pos.z < -24 || step == .walk ? (pos.z > -22 && abs(pos.x) > 0.8 ? SIMD2(0, -17.4) : SIMD2(clamp(s.x), max(s.z, pos.z - 12))) : SIMD2(s.x, s.z) }
        if let g = goal { let d = g - SIMD2(pos.x, pos.z), l = simd_length(d); if l < 0.2 { goal = nil } else { want = d / l * min(1, l * 1.2); if detour > 0 { detour -= dt; let c = cos(bend * 1.45), s = sin(bend * 1.45); want = SIMD2(want.x * c - want.y * s, want.x * s + want.y * c) } } } else { detour = 0 }
        let l = simd_length(want); if l > 1 { want /= l }
        vel += (want * 5.4 - vel) * (1 - exp(-10 * dt)); let old = pos; pos.x += vel.x * dt; pos.z += vel.y * dt; collide()
        let moved = simd_distance(old, pos) / max(dt, 0.0001)
        if goal != nil { // walk around whatever is in the way; give up only after a few tries
            if moved < 1.6, detour <= 0 { bump += dt; if bump > 0.15 { bump = 0; tries += 1; if tries % 3 == 0 { bend = -bend }; detour = 0.45 + Float(tries % 3) * 0.2 } } else if detour <= 0 { bump = 0 }
            stuck += dt; if tries > 9 || stuck > 20 { goal = nil }
        } else { tries = 0; bump = 0; stuck = 0 }
        if !posed, talking == nil, moved > 0.4 { yaw = turn(yaw, atan2(vel.x, vel.y), 11, dt) }
        if step == .tug, let m = match {
            if autopilot, m.phase == .pull, !UserDefaults.standard.bool(forKey: "lazy") { auto += dt; if auto > 0.28 { auto = 0; m.tap() } }
            let was = m.phase; m.update(dt, t); if m.phase == .pull || was != m.phase { emit(.rope(m.rope)) }; if was == .pull, m.phase == .won { emit(.won) }
            pos = TugOfWar.at; m.place(bodies, cat, t)
        }
        // people
        var closest: Voice?, best: Float = 2.5
        for (v, p) in people where !posed {
            let d = simd_distance(pos, p.at); if d < (p.body.seated ? 2.5 : 2.1), d < best, !p.body.root.isHidden { best = d; closest = v }
            let face = d < 5 && !p.body.seated ? atan2(pos.x - p.at.x, pos.z - p.at.z) * 0.75 : p.yaw
            p.body.root.simdEulerAngles.y = turn(p.body.root.simdEulerAngles.y, face, 4, dt)
        }
        if talking == nil, start <= 0, !posed {
            if let v = closest, v == next || (step == .home && Gurrakoc.hosts.contains(v) && !met.contains(v)) { begin(v) }
            else if closest != near { near = closest; emit(.near(near)) }
        }
        if let v = talking, let p = people[v] { let s = p.at + p.stand; pos = damp(pos, s, 5, dt); yaw = turn(yaw, simd_distance(pos, s) > 0.3 ? atan2(s.x - pos.x, s.z - pos.z) : atan2(p.at.x - s.x, p.at.z - s.z) * 0.62, 7, dt) }
        for (v, p) in people { let far = abs(p.body.root.simdPosition.z - pos.z) > 60; p.body.root.isHidden = far; if far { badges[v]!.isHidden = true; continue }
            p.body.mood = speaking == v ? .talk : step == .tug ? (match?.mood(v) ?? .idle) : (step == .photo ? ([.gona, .lulja].contains(v) ? .wave : .idle) : (!met.contains(v) && talking == nil && simd_distance(p.at, pos) < 14 ? .wave : .idle)); p.body.update(dt, t + p.at.x)
            let show = !met.contains(v) && talking == nil && !posed && (step == .home ? Gurrakoc.hosts.contains(v) : v == next); let g = badges[v]!; g.isHidden = !show; g.simdPosition = p.at + V3(0, (p.body.seated ? 1.75 : 2.15) + sin(t * 3) * 0.08, 0); g.childNodes[0].simdEulerAngles = V3(.pi / 2, t * 2, 0) }
        if step != .tug { noar.root.simdPosition = pos; noar.root.simdEulerAngles.y = yaw }; noar.speed = moved * 1.1; noar.mood = speaking == .noar && match?.tattoos != true ? .talk : step == .tug ? (match?.mood(.noar) ?? .idle) : (step == .photo ? .wave : moved > 0.5 ? .run : .idle); noar.update(dt, t)
        // Kian and Miu
        var ks: Float = 0; let back = V3(sin(yaw), 0, cos(yaw)) * -1, side = V3(back.z, 0, -back.x)
        if !posed { if [.walk, .dajt, .free].contains(step) { if simd_distance(kian.root.simdPosition, pos) > 14 { kian.root.simdPosition = pos + back * 6 }; ks = follow(kian.root, talking.map { people[$0]!.at + people[$0]!.stand * 0.5 + V3(0, 0, -0.75) } ?? (pos + side * 0.95 + back * 0.5), dt, 6.6); if ks < 0.4 { kian.root.simdEulerAngles.y = turn(kian.root.simdEulerAngles.y, talking != nil ? 0.2 : yaw, 5, dt) } } 
            if simd_distance(cat.root.simdPosition, pos) > 14 { cat.root.simdPosition = pos + back * 5 }; let cs = follow(cat.root, talking.map { people[$0]!.at + V3(people[$0]!.stand.x < 0 ? 0.95 : -0.95, 0, people[$0]!.body.seated ? 1.0 : 0.45) } ?? (pos - side * 0.85 + back * 0.55), dt, 6.6); cat.running = cs > 0.6 } else { cat.running = false }
        kian.speed = ks * 1.1; kian.mood = speaking == .kian ? .talk : step == .tug ? (match?.mood(.kian) ?? .idle) : step == .photo ? .cheer : ks > 0.6 ? .run : (step == .gate || step == .home ? .wave : .idle); kian.update(dt, t + 0.6); cat.update(dt, t)
        road(dt); show(dt)
    }
    private func clamp(_ x: Float) -> Float { min(max(x, -2.8), 2.8) }
    private func collide() {
        let shut = step == .home || step == .gate
        func rail(_ z: Float) -> Float { z > Self.gateZ + 0.6 ? 12 : z > Self.gateZ - 1.4 ? 1.4 : z > -312 ? 2.9 : 9 }
        pos.x = min(max(pos.x, pos.z > Self.gateZ + 0.6 ? -12 : -rail(pos.z)), pos.z > Self.gateZ + 0.6 ? 36 : rail(pos.z)); pos.z = min(max(pos.z, shut ? Self.gateZ + 0.75 : -324), 11)
        if !shut, pos.z < Self.gateZ + 0.75, pos.z > Self.gateZ - 1.4 { pos.x = min(max(pos.x, -1.4), 1.4) }
        if wait > 0 { pos.z = max(pos.z, -166.5) }
        guard talking == nil, !posed else { return }
        for (x, z, r) in solid + people.values.map({ ($0.at.x, $0.at.z, 0.75) }) { let d = SIMD2(pos.x - x, pos.z - z), l = simd_length(d); if l < r + 0.25 { let q = l < 0.01 ? SIMD2<Float>(1, 0) : d / l; pos.x = x + q.x * (r + 0.25); pos.z = z + q.y * (r + 0.25) } }
    }
    /// What happens along the 300 m
    private func road(_ dt: Float) {
        open = damp(open, step == .home || step == .gate ? 0 : 1, 2.5, dt); for (i, g) in gate.enumerated() { g.simdEulerAngles.y = (i == 0 ? 1 : -1) * open * 1.75 }
        for i in blooms.indices { let (p, n) = blooms[i]; if n.isHidden { continue }; n.childNodes[0].simdEulerAngles.y = t; if simd_distance(p, pos) < 1.3, step == .walk || step == .free { n.isHidden = true; picked += 1; emit(.flowers(picked)); emit(.sfx("power")) } }
        guard step == .walk || step == .dajt else { return }
        let m = max(0, Int((pos.z - Self.dajtZ).rounded())); if m != metres, talking == nil { metres = min(m, 300); emit(.metres(metres)) }
        if said == 0, pos.z < -85 { said = 1; emit(.say("Do you know, Noar? In Albanian, daja means Mum's brother. That's why we call it Dajt!", .dad)) }
        if said == 1, pos.z < -158 { said = 2; wait = 6.5; emit(.say("Stop, boys! Let the sheep cross the road.", .dad)) }
        if wait > 0 { wait -= dt; for (k, s) in flock.enumerated() { s.simdPosition.x -= dt * 2.7; let x = abs(abs(s.simdPosition.x) - 3.75); s.simdPosition.y = max(0, 1.25 * (1 - x * x / 1.7)) + abs(sin(t * 9 + Float(k))) * 0.05 }; if wait <= 0 { emit(.sfx("listen_ok")); emit(.toast("Good waiting! ⭐️ +10")) } }
        if said == 2, pos.z < -245 { said = 3; emit(.say("House! House! Daja Beni!", .kian)) }
        if step == .walk, pos.z < -305 { step = .dajt }
    }
    private func show(_ dt: Float) {
        for (z, n) in slices { n.isHidden = z < pos.z - 118 || z > pos.z + 26 }
        for v in raised { if let f = flags[v] { f.isHidden = step == .photo && v == .gona; f.childNodes[1].simdPosition.y = damp(f.childNodes[1].simdPosition.y, 3.75, 1.1, dt) } }
        ridge.simdPosition = V3(0, 0, pos.z - 135); light.follow(pos + V3(0, 0, 3), t)
        if !posed, talking == nil, start <= 0, let v = next { let d = people[v]!.at - pos, l = simd_length(d); arrow.isHidden = l < 2.6; arrow.simdPosition = pos + d / max(l, 0.1) * (1.05 + sin(t * 5) * 0.12) + V3(0, 0.07, 0); arrow.simdEulerAngles.y = atan2(d.x, d.z) } else { arrow.isHidden = true }
        var k: Float = pos.z < -24 ? 1 : 0, e = pos + V3(-pos.x * 0.18 * k, 4.3, 7.6), a = pos + V3(-pos.x * 0.1 * k, 0.7, -1.6)
        if let v = talking, let p = people[v] { let c = p.at + p.stand * 0.5; e = c + V3(sin(t * 0.3) * 0.15, 1.75, 4.6); a = c + V3(0, p.body.seated ? 0.3 : 0.42, 0) }
        if step == .photo, !steps.isHidden { let c = Self.photoAt; e = c + V3(sin(t * 0.3) * 0.2, 2.6, 5.9); a = c + V3(0, 0.45, -3) }
        var glide: Float?; if step == .tug, let m = match { let v = m.view(t, screen); (e, a) = (v.0, v.1); glide = v.2 }
        if start > 0 { let u = ease((4.2 - start) / 4); e = V3(11.1 + u * 1.6, 1.75, 15.5); a = V3(10 + u * 10.5, 3.3, -9) } // first look at the house
        if first { eye = e; look = a; first = false }
        eye = damp(eye, e, glide ?? (talking != nil ? 3 : 5), dt); look = damp(look, a, glide.map { $0 * 1.15 } ?? (talking != nil ? 3 : 6), dt); camera.simdPosition = eye; camera.aim(look)
    }
    #if DEBUG
    var where_: String { String(format: "pos %.1f %.1f", pos.x, pos.z) }
    var debugSkip: String? { didSet { if let s = debugSkip { lock.withLock { jump = s } } } }
    func skip(_ s: String) { met = Set(Gurrakoc.hosts + [.mum]); start = 0; if s == "gate" { step = .gate; pos = V3(0, 0, -15) } else if s == "astrit" { step = .home; met.remove(.astrit); pos = V3(1, 0, 1) } else if s == "sokol" { step = .home; met.remove(.sokol); pos = V3(23, 0, -1) } else if s == "house" { start = 99 } else { met.insert(.dad); step = .walk; move(.mum, V3(0.35, 0, -319.1), -0.1); pos = V3(0, 0, s == "road" ? -60 : s == "sheep" ? -155 : -304); if s == "photo" { pose() } } }
    #endif
}
