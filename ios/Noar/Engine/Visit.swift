import SceneKit

/// Walking around Gurrakoc: the Malsija house with the play garden behind it, the 300 m road that leaves the yard on the left, and the Bibaj house (Dajt) far away at its other end.
/// The road has its own coordinates (across, along): along runs from the gate at -20 to Dajt at -320, and points left in the world. See `world` and `lane`.
/// Everything moves on the render thread; the interface sends commands through `send`.
final class VisitStage: Stage {
    enum Step { case home, gate, walk, dajt, tug, photo, free }
    enum Command { case stick(SIMD2<Float>), tap(SIMD2<Float>, Float), endTalk, talk(Voice), speaker(Voice), flag(Voice), photo, look, tug, go, pull, crowning, crown, present(Voice?, Bool), trick(Noar.Trick), five(Voice), horn, park, wheel(Float?), gas(Float), brake(Float), slide(Bool), head(String?), hand, reward(Fit, Hat), ropes, tattoos }
    /// What the big button does in the garden
    enum Hand: Equatable { case take, plant, water, pick(Garden.Fruit), drive, fetch(String) }
    /// The bed he stands at; `own` is the one where he plants
    enum Plot: Hashable { case fruit(Garden.Fruit), own }
    enum Event { case talk(Voice, Int), near(Voice?), met(Set<Voice>), metres(Int?), flowers(Int), coins(Int), list([Garden.Fruit: Int]?), hand(Hand?), bed(Plot?), ride(Bool), motor(Float?), dash(Dash.Frame), arrived(OpenRoad.Goal), way(OpenRoad.Goal?), bounce(Bool), reward, garden, toast(String), say(String, Voice), sfx(String), rope(Float), won }

    let scene = SCNScene(), camera = makeCamera(fov: 58)
    var emit: (Event) -> Void = { _ in }
    var autopilot = false
    var screen: Float = 0.46 // width over height
    static let gateZ: Float = -20, dajtZ: Float = -320, seg: Float = 12, photoAt = V3(19.1, 0, -3.9)
    private struct Person { var body: Noar, at: V3, yaw: Float, stand: V3, turn: Float = 0 } // turn: which way "towards the camera" is
    private static let quarter = Float.pi / 2
    /// From the road's own coordinates to the world, and back
    static func world(_ p: V3) -> V3 { V3(p.z + 6, p.y, 1 - p.x) }
    static func lane(_ p: V3) -> V3 { V3(1 - p.z, p.y, p.x - 6) }
    private static func spin(_ v: V3, _ a: Float) -> V3 { V3(v.x * cos(a) + v.z * sin(a), v.y, v.z * cos(a) - v.x * sin(a)) }
    private let light: Lighting, noar: Noar, cat = Cat(), kian = Noar(who: .kian)
    private var people: [Voice: Person] = [:], badges: [Voice: SCNNode] = [:], slices: [(Float, SCNNode)] = [], ridge = SCNNode(), gate: [SCNNode] = [], arrow = SCNNode()
    private var blooms: [(V3, SCNNode)] = [], flock: [SCNNode] = [], solid: [(Float, Float, Float)] = []
    private var step = Step.home, met: Set<Voice> = [], talking: Voice?, speaking: Voice?, t: Float = 0, pos = V3(12.8, 0, 8.6), yaw: Float = .pi, vel = SIMD2<Float>.zero
    private var stick = SIMD2<Float>.zero, goal: SIMD2<Float>?, stuck: Float = 0, near: Voice?, eye = V3(0, 5, 17), look = V3(0, 1, 5), first = true, open: Float = 0, picked = 0, metres: Int?, said = 0, wait: Float = 0, crossed = false, start: Float = 4.2, flags: [Voice: SCNNode] = [:], raised: Set<Voice> = [], bump: Float = 0, auto: Float = 0, tries = 0, steps = SCNNode(), detour: Float = 0, bend: Float = 1
    private var facing: Float = 0, up: Float = 0, far = SCNNode(), own = SCNNode(), shade = SCNNode(), cut: Float = 1; private let garden = Garden(), dogs = [Dog("Noizy"), Dog("Tayna")], kennel = [V3(1.2, 0, -19.5), V3(7.1, 0, -19.5)]; private var greeted = false
    private enum Play { case swing(Float), slide(Float), board(Float), drive, pull(Float), alight(Float) }; private var play: Play?; private var bay: RoadMap.Bay?, aside = false, stopping = false, look4: Float = 0
    /// Babi John comes into the garden when the basket is full, and goes back to his place afterwards
    private enum Guest { case away, coming, here, leaving }; private var guest = Guest.away, taught = false, stroll: Float = 0, carrying = false, basketAt = Garden.home, hand: Hand?, work: (crop: Int?, hole: Int?, time: Float)?, wish: Int?, plot: Plot?, wantsBasket = false, joy: Float = 0, press: Float = 0, place: Person?, feet: Float = 0
    private var rest: Float = 0, bounce: Float = 0
    // the trampoline: this jump, the next trick, and what he has shown so far
    private var hop: (t: Float, time: Float, high: Float, trick: Noar.Trick?) = (0, 0.8, 1.2, nil), queued: Noar.Trick?, shown: Set<Noar.Trick> = [], chain = 0, latest: Noar.Trick?, dip: Float = 0, cheering: Float = 0
    // the Mercedes and its road
    private let merc = Merc(), backs = [Village.mountains(5, height: 58, width: 460), Village.mountains(9, height: 58, width: 460)]; private let country = OpenRoad(); private var pedals = (wheel: Float?.none, gas: Float(0), brake: Float(0), slide: false), tell: Float = 0, screech: Float = 0, jolt: Float = 0, swing: Float = 0, stuckFor: Float = 0, outward: Float = 0, floor: Float = 0, nest = SCNNode(), been: Set<String> = [], hooted = false, greet: Float = 0, glance: Float = 0, beep: Float = 0, left = false, haze: Float = 0, away = false, pause: Float = 0, hoot = false, clock: Float = 0, keyed = false, acted = false, from = V3.zero, kianAt = V3.zero, hum: Float = 0
    private static let seat = V3(0.37, -0.2, 0.06)
    /// The car stands or drives somewhere outside, and Babi John and Kian are in it
    private var trip: Bool { driving || merc.out }
    /// He walks around on foot out there
    private var roaming: Bool { play == nil && RoadMap.wild(pos) }
    private var driving: Bool { switch play { case .board, .drive, .pull, .alight: true; default: false } }
    // football against Bekim, the ball for the dogs, high fives, and who goes for a stroll
    private let ball = VisitStage.football(), tennis = SCNNode(geometry: SCNSphere(radius: 0.06)); private var ballAt = VisitStage.spot, ballGo = V3.zero, goals = 0, again: Float = 0, kicked: Float = 0
    private static let spot = V3(-4.6, 0.16, 8.2), mouth: (x: Float, z0: Float, z1: Float, top: Float) = (-12.3, 6.3, 10.1, 1.75)
    private var fetch: (dog: Int, back: Bool, at: V3, go: V3)?, five: (who: Voice, time: Float)?, fived: Set<Voice> = [], watering = false, still: Float = 0
    private enum Sokol { case welcomes, walks, works }; private var sokol = Sokol.welcomes, eggs = 0, wishEgg: Int?; private let clash = Kit.card(1.1, 1.1, Mats.glow("rays", hex(0xffe08a), 0.95))
    /// Where the grandparents wait for him when he arrives
    private static let porch = (marta: V3(12.5, 0, 5.3), sokol: V3(13.4, 0, 5.2))
    private var strolls: [Voice: (way: [V3], to: Int, wait: Float)] = [.mum: ([V3(14.1, 0, 6), V3(17.6, 0, 7.6), V3(13.6, 0, 8.6)], 1, 3), .gona: ([V3(21.1, 0, 3), V3(24.4, 0, 5.4), V3(20.4, 0, 6.6)], 1, 5), .marta: ([V3(17.1, 0, -6.4), V3(20.8, 0, -6.1)], 1, 7), .zef: ([V3(32.2, 0, 0.2), V3(34.6, 0, 3.4), V3(33.6, 0, 8)], 1, 4), .lona: ([V3(28.4, 0, -4.3), V3(28.3, 0, -2.2)], 1, 6)]
    private var jump: String?
    private var match: TugOfWar?
    private var posed: Bool { step == .photo || step == .tug }
    private let lock = NSLock(); private var queue: [Command] = []
    func send(_ c: Command) { lock.withLock { queue.append(c) } }

    /// Level lawn around both houses, rolling hills everywhere else
    static func ground(_ x: Float, _ z: Float) -> Float { RoadMap.shared.grass(x, z) }
    /// The same without the road; `calm` makes the hills lower beside it
    static func ground(_ x: Float, _ z: Float, calm: Float) -> Float {
        let p = lane(V3(x, 0, z)), k = max(ease((-p.z - 14) / 9) * ease((p.z + 321) / 9), 0) * (1 - ease((z - 12) / 5) * ease((x + 18) / 4)), flat = p.z > -60 ? ease(max(x - 38, -37 - z, z - 66, 0) / 14) : ease((abs(p.x) - 13) / 14)
        return Village.hill(p.x, p.z) * lerp(flat, 1, k) * calm - (1 - k) * 0.02
    }

    init(hat: Hat) {
        let th = Theme.all[6]; light = Lighting(scene, th); noar = Noar(hat: hat); Mats.setStraight()
        let R = scene.rootNode, h: (Float, Float) -> Float = { Self.ground($0, $1) }, road = SCNNode(), l = Build(); road.simdPosition = V3(6, 0, 1); road.simdEulerAngles.y = Self.quarter; R.add(camera, noar.root, cat.root, kian.root, road, garden.root)
        func hl(_ x: Float, _ z: Float) -> Float { let q = Self.world(V3(x, 0, z)); return Self.ground(q.x, q.z) }
        // the two gardens
        let b = Build(), paving = Mats.tex("floor_stone", rough: 0.9, tint: hex(0xe8dcc4)), wood = Mats.solid(hex(0x9a6a3c), rough: 0.9), dark = Mats.solid(hex(0x7a4a26), rough: 0.8)
        b.terrain(Village.grass, x0: -18.3, x1: 131, z0: 76, z1: -150, nx: 76, nz: 108, uv: 5, h)
        b.quad(Village.grass, V3(-390, -3.4, 74), V3(128, -3.4, 74), V3(128, -3.4, -147), V3(-390, -3.4, -147), uv: 5)
        l.terrain(Village.grass, x0: -75, x1: 75, z0: -311.7, z1: -400, nx: 76, nz: 44, uv: 5, hl)
        for (z0, z1) in [(-0.6, -24), (-312, -324.5)] as [(Float, Float)] { l.quad(paving, V3(-1.7, 0.02, z0), V3(1.7, 0.02, z0), V3(1.7, 0.02, z1), V3(-1.7, 0.02, z1), uv: 3.3) }
        for (x0, x1, z0, z1) in [(2.2, 4.6, -0.7, -19.6)] as [(Float, Float, Float, Float)] { b.quad(paving, V3(x0, 0.015, z0), V3(x1, 0.015, z0), V3(x1, 0.015, z1), V3(x0, 0.015, z1), uv: 3.3) } // round the house to the garden
        for x in stride(from: Float(-14), through: 38, by: 2) { b.box(wood, V3(x - 0.09, -0.3, -36.09), V3(x + 0.09, 1.05, -35.91)) }; for y in [Float(0.42), 0.78] { b.box(wood, V3(-14, y, -36.045), V3(38, y + 0.13, -35.955), skip: "") }
        for s in [Float(-1), 1] { // fence beside the gate, and gate posts
            let end: Float = s < 0 ? 13 : 37
            for x in stride(from: Float(3.75), to: end, by: 2) { l.box(wood, V3(s * x - 0.09, -0.3, Self.gateZ - 0.09), V3(s * x + 0.09, 1.05, Self.gateZ + 0.09)) }
            for y in [Float(0.42), 0.78] { l.box(wood, V3(min(s * 2, s * end), y, Self.gateZ - 0.045), V3(max(s * 2, s * end), y + 0.13, Self.gateZ + 0.045), skip: "") }
            l.box(dark, V3(s * 1.95 - 0.13, -0.2, Self.gateZ - 0.13), V3(s * 1.95 + 0.13, 1.6, Self.gateZ + 0.13))
            let g = Build(); for y in [Float(0.3), 0.62, 0.94] { g.box(wood, V3(s < 0 ? 0 : -1.8, y, -0.04), V3(s < 0 ? 1.8 : 0, y + 0.13, 0.04), skip: "") }; g.box(wood, V3(s < 0 ? 1.6 : -1.72, 0.2, -0.05), V3(s < 0 ? 1.72 : -1.6, 1.15, 0.05), skip: "")
            let n = g.node(shadow: true); n.simdPosition = V3(s * 1.85, 0, Self.gateZ); gate.append(n); road.add(n)
        }
        // the house and its drive, and Uncle Astrit's table with his computer
        R.add(Malsija.drive(b, x0: 5.9, x1: 11.7, z0: 13, z1: -10))
        let o = V3(30.1, 0, -1.2) // under the pergola, beside the house
        b.box(wood, V3(-5.2, 0.7, -3.6) + o, V3(-3.0, 0.79, -2.7) + o, skip: ""); for (x, z) in [(-3.1, -3.5), (-5.1, -3.5), (-3.1, -2.8), (-5.1, -2.8)] as [(Float, Float)] { b.box(wood, V3(x - 0.06, 0, z - 0.06) + o, V3(x + 0.06, 0.72, z + 0.06) + o) }
        b.box(dark, V3(-4.5, 0.4, -4.4) + o, V3(-3.7, 0.47, -3.8) + o, skip: ""); b.box(dark, V3(-4.42, 0, -4.3) + o, V3(-3.78, 0.4, -3.9) + o)
        let steel = Mats.solid(hex(0xb8bec8), rough: 0.35, metal: 0.7); b.box(steel, V3(-4.45, 0.79, -3.45) + o, V3(-3.75, 0.815, -3.0) + o, skip: ""); b.box(steel, V3(-4.45, 0.81, -3.0) + o, V3(-3.75, 1.18, -2.97) + o, skip: "")
        let st = Build(); st.box(Mats.tex("wall_lime"), Self.photoAt + V3(-2.45, 0, -4.7), Self.photoAt + V3(2.45, 0.42, -3.3), uv: 2); st.box(Mats.tex("wall_lime"), Self.photoAt + V3(-2.3, 0.4, -4.7), Self.photoAt + V3(2.3, 0.84, -3.95), uv: 2); steps = st.node(shadow: true); steps.isHidden = true; R.add(steps) // only for the photo
        road.add(l.node(shadow: true)); R.add(b.node(shadow: true), Kit.card(0.24, 0.24, Mats.named("logo") { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = Mats.image("face_noar", "png"); return m }, V3(-4.1, 1.0, -2.955) + o, billboard: false))
        // houses, trees, animals
        func put(_ n: SCNNode, _ x: Float, _ z: Float, _ y: Float = 0) { // anything beyond -100 stands at Dajt, in the road's coordinates
            if z < -100 { n.simdPosition = V3(x, hl(x, z) + y, z); road.add(n) } else { n.simdPosition = V3(x, h(x, z) + y, z); R.add(n) } }
        func house(_ k: Int, _ x: Float, _ z: Float, _ y: Float, _ name: String? = nil) { let n = Village.house(k); n.simdEulerAngles.y = y; put(n, x, z, 0.06); if let name { let s = Self.sign(name, 3.5, 0.62); s.simdPosition = V3(0, 3.38, 0.16); n.add(s) } }
        R.add(merc.root, country.root, ball, tennis); for n in backs { R.add(n) }; backs[0].simdEulerAngles.y = .pi; backs[1].simdEulerAngles.y = -Self.quarter
        tennis.geometry!.materials = [Mats.solid(hex(0xd8f03a), rough: 0.8)]; tennis.isHidden = true; ball.simdPosition = ballAt
        do { // the goal, with its net
            let g = Build(), m = Self.mouth, white = Mats.solid(hex(0xf6f6f2), rough: 0.4), net = Mats.solid(hex(0xd6dade), rough: 0.9), w: Float = 0.05, d: Float = 1.0
            for z in [m.z0, m.z1] { g.box(white, V3(m.x - w, 0, z - w), V3(m.x + w, m.top + w, z + w), skip: ""); g.box(white, V3(m.x - d, 0, z - w), V3(m.x, 0.06, z + w), skip: "") }; g.box(white, V3(m.x - w, m.top - w, m.z0), V3(m.x + w, m.top + w, m.z1), skip: ""); g.box(white, V3(m.x - d - w, 0, m.z0), V3(m.x - d + w, 0.06, m.z1), skip: "")
            func thread(_ a: V3, _ c: V3) { let u = V3(0.007, 0.007, 0.007); g.box(net, simd_min(a, c) - u, simd_max(a, c) + u, skip: "") }
            for k in 0...12 { let z = lerp(m.z0, m.z1, Float(k) / 12); thread(V3(m.x - d, 0, z), V3(m.x - d, m.top, z)); thread(V3(m.x - d, m.top, z), V3(m.x, m.top, z)) }
            for k in 1...6 { let y = m.top * Float(k) / 6; thread(V3(m.x - d, y, m.z0), V3(m.x - d, y, m.z1)); for z in [m.z0, m.z1] { thread(V3(m.x - d, y, z), V3(m.x, y, z)) } }
            for k in 1...3 { let x = m.x - d * Float(k) / 4; thread(V3(x, m.top, m.z0), V3(x, m.top, m.z1)); for z in [m.z0, m.z1] { thread(V3(x, 0, z), V3(x, m.top, z)) } }
            R.add(g.node(shadow: true)) }
        own = Malsija.house(); own.simdPosition = V3(19, 0, -9); shade = Malsija.pergola(); shade.simdPosition = V3(25.7, 0, -5.6); R.add(own, shade)
        let board = SCNNode(), bp = Build(); bp.box(dark, V3(-1.0, 0, -0.05), V3(-0.9, 1.5, 0.05)); bp.box(dark, V3(0.9, 0, -0.05), V3(1.0, 1.5, 0.05)); let bs = Self.sign("Familja Malsija", 2.1, 0.5); bs.simdPosition = V3(0, 1.25, 0.08); board.add(bp.node(shadow: true), bs); board.simdPosition = V3(14.4, 0, 1.2); board.simdEulerAngles.y = -0.15; R.add(board)
        house(1, -5.6, -325, 0.2, "Familja Bibaj")
        house(2, 50, -14, -0.9); house(0, 6, -58, 0.3); house(2, 34, -62, -0.3); house(0, 15, -331, -0.6); house(2, 24, -352, 0.4)
        for (x, z, s) in [(-18, -12, 1.4), (-18, -24, 1.5), (-18, -32, 1.8), (3, -41, 2.0), (12, -43, 2.2), (21, -40, 1.9), (29, -44, 2.3), (39, -40, 2.0), (-4, -46, 2.3), (41, -26, 1.8), (4.6, -326, 1.3), (-8, -333, 1.8), (8.5, -334, 1.7), (1, -338, 2), (-13, -318, 1.6), (13, -317, 1.5), (4, -350, 2.3), (28, -346, 2.3)] as [(Float, Float, Float)] { put(Kit.node("pine", yaw: x, scale: s), x, z) }
        for (x, z, s) in [(-18.5, -18, 1.2), (18.6, -33.6, 1.1), (30, -33, 1.2), (34.5, -10, 1.2), (37, 6, 1.3), (-18, -7, 1.1), (-20, 9, 1.1)] as [(Float, Float, Float)] { put(Kit.node("tree", yaw: x, scale: s), x, z) }
        for (m, x, z, y, s) in [("hay", 30.4, 2.6, 0.5, 1.1), ("hay", 32.0, 4.0, 1.2, 1.1), ("sheep", 28.4, 6.9, 0.9, 1), ("sheep", 30.8, 7.4, 2.2, 0.85), ("sheep", -10.8, -6.6, 1.8, 1), ("cart", -8.2, -16, -0.6, 1), ("hay", 8.4, -319, 0.5, 1.15), ("sheep", -7, -319, 0.8, 1), ("sheep", -8.4, -321.5, 2, 0.9), ("pot", 13.3, -19.4, 0, 0.6)] as [(String, Float, Float, Float, Float)] { put(Kit.node(m, yaw: y, scale: s), x, z) }
        for k in 0..<22 { let x = 4.4 - Float(k) * 0.86; put(Kit.node("flowers", yaw: Float(k), scale: 0.9 + Float(k % 3) * 0.15, mat: World.leaf, shadow: false), x, 1 + (k % 2 == 0 ? -1 : 1) * (2.4 + Float(k % 4) * 0.45)) }
        put(Village.flag("flag_xk", .zero), -3.4, -7.6); put(Village.flag("flag_al", .zero), -5.8, -8)
        for (v, f, x, z) in [(.astrit, "flag_se", 28.7, -8.2), (.gona, "flag_ch", 19.6, -1.6), (.lulja, "flag_ch", 13.5, -7.9)] as [(Voice, String, Float, Float)] { let n = Village.flag(f, .zero); n.simdScale = V3(repeating: 0.74); n.isHidden = true; n.childNodes[1].simdPosition.y = 0.7; put(n, x, z); flags[v] = n }
        put(Village.flag("flag_xk", .zero), 3.4, -321)
        // the road, one slice at a time
        let w = World(th, seed: 77); for i in 2..<26 { let n = w.village(i, ground: hl) { x, z, r in let q = Self.world(V3(x, 0, z)); return RoadMap.shared.gap(q.x, q.z) > r && !(q.z > 4 && (q.x < -286 || r > 4 && q.x < -225)) }; slices.append((-Float(i) * Self.seg - Self.seg / 2, n)); road.add(n) }
        for (z, m) in [(-24, 300), (-120, 200), (-220, 100)] as [(Float, Int)] { let s = SCNNode(), p = Build(); p.box(dark, V3(-0.06, 0, -0.06), V3(0.06, 1.9, 0.06)); let g = Self.sign("Dajt \(m) m", 1.5, 0.5); g.simdPosition = V3(0, 1.65, 0.08); s.add(p.node(shadow: true), g); s.simdPosition = V3(2.75, 0, z); s.simdEulerAngles.y = -0.25; road.add(s) }
        for k in 0..<8 { let p = V3(k % 2 == 0 ? -1.7 : 1.7, 0, -42 - Float(k) * 33), n = SCNNode(); n.add(Kit.node("flowers", scale: 1.5, mat: World.leaf), Kit.card(2.2, 2.2, Mats.glow("rays", hex(0xffd36a), 0.45), V3(0, 0.5, -0.2))); n.simdPosition = p; blooms.append((Self.world(p), n)); road.add(n) }
        for k in 0..<4 { let n = Kit.node("sheep", V3(8 + Float(k) * 1.5, 0, -170 - Float(k % 2) * 1.1), yaw: -.pi / 2); flock.append(n); road.add(n) }
        ridge = Village.mountains(3, height: 58, width: 460); far = Village.mountains(7, height: 58, width: 460); far.simdEulerAngles.y = Self.quarter; R.add(ridge, far)
        // the family
        func person(_ v: Voice, _ x: Float, _ z: Float, _ yaw: Float, stand: V3, seat: Bool = false) {
            let road = z < -100 || v == .dad, turn = road ? Self.quarter : 0, at = road ? Self.world(V3(x, 0, z)) : V3(x, 0, z), yaw = yaw + turn // Dad at the gate, and everybody at Dajt
            let n = Noar(who: Noar.Who(rawValue: v.rawValue)!); n.seated = seat; n.root.simdPosition = at; n.root.simdEulerAngles.y = yaw; R.add(n.root); people[v] = Person(body: n, at: at, yaw: yaw, stand: Self.spin(stand, turn), turn: turn)
            let g = SCNNode(); g.add(Kit.node("scarab", scale: 0.55, shadow: false), Kit.card(1.3, 1.3, Mats.glow("rays", hex(0xffd36a), 0.55), V3(0, 0.1, -0.1))); g.isHidden = true; badges[v] = g; R.add(g)
        }
        person(.mum, 14.1, 6.0, -0.3, stand: V3(-1.05, 0, 0.55)); person(.gona, 21.1, 3.0, 0.4, stand: V3(-1.05, 0, 0.55)); person(.sokol, Garden.sokol.x, Garden.sokol.z, -0.15, stand: V3(-1.25, 0, 0.75))
        person(.marta, 17.1, -6.4, 0.35, stand: V3(1.0, 0, 0.55)); person(.astrit, 26.0, -5.2, -0.1, stand: V3(-1.7, 0, 1.7), seat: true); person(.lona, 28.4, -4.3, -0.35, stand: V3(-0.9, 0, 0.8)); person(.lulja, 12.9, -5.6, 0.2, stand: V3(-1.05, 0, 0.55))
        person(.dad, 1.35, -18.7, -0.3, stand: V3(-1.05, 0, 0.6)); person(.beni, -1.1, -318, 0.35, stand: V3(1.1, 0, 0.7)); person(.besnik, -2.5, -319.3, 0.3, stand: V3(1.05, 0, 0.6)); person(.burim, 2.0, -320.2, -0.25, stand: V3(-1.05, 0, 0.6))
        // the rest of familja Malsija on the lawn, and of familja Bibaj at their house
        person(.zef, 32.2, 0.2, -0.8, stand: V3(-1.05, 0, 0.7)); person(.agron, 28.9, 0.4, -0.5, stand: V3(-1.05, 0, 0.55)); person(.bekim, Self.mouth.x + 0.7, 8.2, Self.quarter, stand: V3(1.1, 0, 0.6)); person(.ndreca, 30.2, -0.8, -0.8, stand: V3(-0.6, 0, 1.0))
        person(.uka, -4.2, -320.6, 0.4, stand: V3(1.0, 0, 0.6)); person(.teodor, -5.8, -321.2, 0.5, stand: V3(1.0, 0, 0.6)); person(.anton, 3.6, -321.6, -0.4, stand: V3(-1.0, 0, 0.6)); person(.kastriot, 5.2, -320.9, -0.5, stand: V3(-1.0, 0, 0.6)); person(.blerim, 6.5, -322.3, -0.6, stand: V3(-1.0, 0, 0.6)); person(.ferdinand, -7.2, -322.4, 0.6, stand: V3(1.0, 0, 0.6))
        func road2(_ s: (Float, Float, Float)) -> (Float, Float, Float) { let q = Self.world(V3(s.0, 0, s.1)); return (q.x, q.z, s.2) }
        solid = [(25.4, -4.4, 0.55), (26.0, -4.4, 0.55), (26.6, -4.4, 0.55), (25.0, -6.7, 0.7), (25.8, -6.7, 0.7), (23.8, -3.7, 0.1), (27.6, -3.7, 0.1), (23.8, -5.6, 0.1), (27.6, -5.6, 0.1), (14.4, 1.2, 0.7), (30.4, 2.6, 0.95), (32.0, 4.0, 0.95), (28.4, 6.9, 0.5), (-8.2, -16, 1.5), (31.95, -26, 0.3), (34.05, -26, 0.3)] + [(8.4, -319, 1.3)].map(road2)
            + stride(from: Float(-9), through: -2.4, by: 1.3).map { road2(($0, -326.6, 1.6)) }
        for (v, q, s) in [(.marta, Self.porch.marta, V3(-0.95, 0, 0.7)), (.sokol, Self.porch.sokol, V3(1.0, 0, 0.6)), (.mum, V3(15.6, 0, 6.6), V3(-1.05, 0, 0.55))] as [(Voice, V3, V3)] { people[v]!.at = q; people[v]!.stand = s; people[v]!.yaw = v == .sokol ? -0.35 : 0; people[v]!.body.root.simdPosition = q }
        clash.isHidden = true; clash.renderingOrder = 6; R.add(clash)
        people[.sokol]!.body.tool = true; people[.sokol]!.body.root.add(garden.hoe)
        for (d, p) in zip(dogs, kennel) { d.root.simdPosition = p; d.root.simdEulerAngles.y = p.x < 4 ? 0.3 : -0.3; R.add(d.root) }
        // guiding arrow on the ground
        let a = Build(), gold = Mats.solid(hex(0xffc21f), rough: 0.35, metal: 0.4); for z in [Float(0), 0.42] { a.quad(gold, V3(-0.34, 0, z), V3(0, 0, z + 0.32), V3(0, 0, z + 0.54), V3(-0.34, 0, z + 0.22)); a.quad(gold, V3(0, 0, z + 0.32), V3(0.34, 0, z), V3(0.34, 0, z + 0.22), V3(0, 0, z + 0.54)) }
        gold.isDoubleSided = true; gold.emission.contents = hex(0x7a4a00).ui; let an = a.node(); an.childNodes.forEach { $0.castsShadow = false }; an.castsShadow = false; arrow.add(an); R.add(arrow)
        kian.root.simdPosition = Self.world(V3(2.5, 0, -17.6)); kian.root.simdEulerAngles.y = Self.quarter; cat.root.simdPosition = V3(11.7, 0, 9.2)
        // everything that belongs to the yard and to Dajt is in one node, so that it can rest while he is far away
        let stay: [SCNNode] = [camera, noar.root, cat.root, kian.root, merc.root, country.root, people[.dad]!.body.root, arrow, clash, light.sun, light.ambient, light.fill, ridge, far] + light.torches + backs; for n in R.childNodes where !stay.contains(n) { nest.add(n) }; R.add(nest)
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
        guard talking == nil, let p = people[v], !p.body.root.isHidden, v != .dad || guest == .away else { return }
        talking = v; speaking = nil; goal = nil; stick = .zero; near = nil; emit(.near(nil)); emit(.talk(v, picked))
    }
    /// Dad's walk into the garden and back
    private func visitor(_ dt: Float) {
        stroll = 0; guard step != .tug, step != .photo else { return }
        if guest == .away, !taught, garden.done, work == nil, talking == nil, play == nil, pos.z < -16, let d = people[.dad] {
            guest = .coming; place = d; let p = V3(3.4, 0, -8.5); people[.dad]!.at = p; people[.dad]!.turn = 0; people[.dad]!.yaw = 0; d.body.root.simdPosition = p; emit(.sfx("listen_ok")); emit(.toast("Everything is in the basket! Bring it to Babi John!"))
        }
        guard guest == .coming || guest == .leaving, let d = people[.dad], let home = place else { return }
        if guest == .coming, Self.lane(pos).z < -24 { stay(); return }
        let to = guest == .coming ? Garden.meet : home.at, w = via(to, from: d.at), v = V3(w.x - d.at.x, 0, w.z - d.at.z), l = simd_length(v), left = simd_distance(to, d.at)
        if guest == .coming, left < 0.2 { // he waits at the entrance until Noar brings the basket
            let q = pos - d.at; people[.dad]!.yaw = atan2(q.x, q.z); guard talking == nil, play == nil, bounce == 0, simd_length(q) < 2.3 else { return }
            guest = .here; taught = true; people[.dad]!.stand = V3(-1.1, 0, 0.55); talking = .dad; speaking = nil; goal = nil; stick = .zero; near = nil; emit(.near(nil)); emit(.garden); return
        }
        if guest == .leaving, left < 0.3 { stay(); return }
        stroll = guest == .coming ? 5.9 : 4.2; let q = d.at + v / max(l, 0.01) * min(l, stroll * dt); people[.dad]!.at = q; d.body.root.simdPosition = q; people[.dad]!.yaw = atan2(v.x, v.z)
    }
    /// Dad is back at the gate
    private func stay() { guard let p = place else { return }; place = nil; guest = .away; stroll = 0; people[.dad] = p; p.body.root.simdPosition = p.at; p.body.root.simdEulerAngles.y = p.yaw }
    private func finish() {
        if talking == .dad, guest == .here { talking = nil; speaking = nil; guest = .leaving; if carrying { putDown(pos + Self.spin(V3(-0.75, 0, 0.55), yaw)) }; joy = 3.2; emit(.list(nil)); emit(.reward); return }
        guard let v = talking else { return }; talking = nil; speaking = nil; met.insert(v); if sokol == .welcomes { met.insert(.mum); sokol = .walks; emit(.toast("Say hello to everybody! 👋")) }; emit(.met(met))
        #if DEBUG
        if autopilot { print("MET", v, "taught", taught, "step", step, where_) }
        #endif
        switch step {
        case .home where v == .sokol && !taught && !Gurrakoc.hosts.allSatisfy(met.contains): emit(.toast("Take the basket and pick what is on the list! 🧺"))
        case .home where Gurrakoc.hosts.allSatisfy(met.contains): step = .gate; emit(.toast("Dad John is at the gate!"))
        case .gate where v == .dad: step = .walk; emit(.sfx("stone")); emit(.toast("Off to Dajt!")); bring(.mum, V3(0.35, 0, -319.1), -0.1)
        case .dajt where v == .beni: step = .tug
        default: break
        }
    }
    /// Puts somebody somewhere on the road
    private func bring(_ v: Voice, _ q: V3, _ a: Float) { let p = Self.world(q), y = a + Self.quarter; if people[v]!.turn == 0 { people[v]!.turn = Self.quarter; people[v]!.stand = Self.spin(people[v]!.stand, Self.quarter) }
        people[v]!.at = p; people[v]!.yaw = y; people[v]!.body.root.simdPosition = p; people[v]!.body.root.simdEulerAngles.y = y }
    private func pose() { // everybody on and in front of the step
        stay(); toWork(); let c = Self.photoAt; endMatch(); step = .photo; talking = nil; pos = c + V3(-0.42, 0, 1.0); open = 1
        steps.isHidden = false
        for (v, x, y, z) in [(.agron, -1.76, 0.84, -4.3), (.lona, -0.88, 0.84, -4.3), (.astrit, 0, 0.84, -4.3), (.ndreca, 0.88, 0.84, -4.3), (.bekim, 1.76, 0.84, -4.3), (.gona, -2.0, 0.42, -3.62), (.marta, -0.95, 0.42, -3.6), (.sokol, 0, 0.42, -3.6), (.zef, 0.95, 0.42, -3.6), (.lulja, 2.0, 0.42, -3.62), (.dad, -1.42, 0, -2.75), (.mum, 1.42, 0, -2.75)] as [(Voice, Float, Float, Float)] { people[v]!.body.seated = false; people[v]!.body.root.simdPosition = c + V3(x, y, z + 0.0); people[v]!.body.root.simdEulerAngles.y = -x * 0.1 }
        pos = c + V3(-0.5, 0, -2.4); kian.root.simdPosition = c + V3(0.45, 0, -2.35); cat.root.simdPosition = c + V3(0, 0, -1.9); kian.root.simdEulerAngles.y = 0; cat.root.simdEulerAngles.y = 0; yaw = 0; arrow.isHidden = true; first = true
    }
    private func endMatch() { match?.root.removeFromParentNode(); match = nil; noar.grip = nil; kian.grip = nil; noar.gaze = nil; kian.gaze = nil; for p in people.values { p.body.root.simdEulerAngles = V3(0, p.yaw, 0); p.body.grip = nil; p.body.gaze = nil } }
    private func startMatch() { // on the lawn of the Malsija house, both families on the rope
        stay(); toWork()
        endMatch(); start = 0; step = .tug; talking = nil; speaking = nil; near = nil; goal = nil; stick = .zero; met.formUnion(people.keys); arrow.isHidden = true; first = true; noar.setCrown(false)
        let m = TugOfWar(); match = m; scene.rootNode.addChildNode(m.root); for p in people.values { p.body.seated = false }; steps.isHidden = true; m.presenting = true; m.team = false
        pos = TugOfWar.at; m.place(bodies, cat, 0)
    }
    private var bodies: [Voice: Noar] { var b = people.mapValues(\.body); b[.noar] = noar; b[.kian] = kian; return b }
    private func settle() { // after the photo: free to wander
        stay(); endMatch(); step = .free; speaking = nil; steps.isHidden = true; for (v, p) in people { p.body.root.simdPosition = p.at; p.body.root.simdEulerAngles.y = p.yaw; p.body.seated = v == .astrit }; pos = V3(3, 0, -5); yaw = 0; first = true; metres = nil; emit(.metres(nil))
    }
    /// Who or what the arrow points to
    private var next: Voice? { switch step { case .home: Gurrakoc.hosts.filter { !met.contains($0) && ($0 != .sokol || sokol == .works) }.min { simd_distance(people[$0]!.at, pos) < simd_distance(people[$1]!.at, pos) }; case .gate: .dad; case .walk, .dajt: .beni; default: nil } }

    private func run(_ c: Command) {
        switch c {
        case let .stick(v): stick = talking == nil ? v : .zero; if simd_length(v) > 0.1 { goal = nil; wish = nil; wantsBasket = false }
        case let .tap(p, aspect): // p: -1...1 across the screen, y up
            guard talking == nil, !posed, !driving else { return }
            let k = tan(Float(58) * .pi / 360), d = simd_normalize(camera.simdWorldRight * p.x * k * aspect + camera.simdWorldUp * p.y * k + camera.simdWorldFront), o = camera.simdPosition; guard d.y < -0.02 else { return }
            wish = nil; wantsBasket = false
            if pos.z < -15, work == nil, !taught, reachFor(o, d) { stuck = 0; tries = 0; return }
            let q = o - d * (o.y / d.y); let m = SIMD2(q.x - pos.x, q.z - pos.z), ml = simd_length(m); goal = SIMD2(pos.x, pos.z) + m * min(1, 26 / max(ml, 0.01)); stuck = 0; tries = 0
            if let v = people.filter({ !$0.value.body.root.isHidden }).min(by: { simd_distance($0.value.at + V3(0, 0, -0.6), q) < simd_distance($1.value.at + V3(0, 0, -0.6), q) }), simd_distance(v.value.at + V3(0, 0, -0.6), q) < 1.7 { if simd_distance(v.value.at, pos) < 2.6 { begin(v.key) } else { let s = v.value.at + v.value.stand; goal = SIMD2(s.x, s.z) } }
        case .hand: act()
        case let .trick(k): if bounce > 0 { queued = k }
        case let .five(v): if five == nil, talking == nil, play == nil, work == nil, people[v] != nil { five = (v, 0); goal = nil; near = nil; emit(.near(nil)) }
        case .horn: if driving { emit(.sfx("horn")); cheering = 1.6 }
        case let .wheel(x): pedals.wheel = x
        case let .gas(x): pedals.gas = x
        case let .brake(x): pedals.brake = x
        case let .slide(on): pedals.slide = on
        case let .head(k): country.head(for: k, from: merc.pos); emit(.way(country.goal))
        case .park: if case .drive = play { leave() }
        case let .reward(f, h): noar.change(f, h); joy = 3.2; for d in dogs { d.happy = 2.5 }; emit(.sfx("bark"))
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
        let p = n.simdPosition, yard = p.z < -17.6 && to.z < -17.6, end = yard ? Garden.push(to, 0.28) : to; func flat(_ v: V3) -> Float { simd_length(SIMD2(v.x, v.z)) }
        let left = flat(end - p); guard left > 0.35 else { return 0 }; var d = (yard ? Garden.route(p, end) : end) - p; d.y = 0; let l = max(flat(d), 0.01), v = min(top, left * 2.6)
        let q = p + d / l * min(v * dt, l); n.simdPosition = yard ? Garden.push(q, 0.2) : q; n.simdEulerAngles.y = turn(n.simdEulerAngles.y, atan2(d.x, d.z), 9, dt); return v
    }

    func update(_ raw: Float) {
        let dt = min(raw, 0.05); t += dt
        for c in lock.withLock({ let q = queue; queue = []; return q }) { run(c) }
        #if DEBUG
        if let s = lock.withLock({ let j = jump; jump = nil; return j }) { skip(s) }
        #endif
        if start > 0 { start -= dt; if start <= 0 { begin(.marta) } }
        // walking
        let keys = Keys.read(); if !driving, keys.move != .zero || keyed { keyed = keys.move != .zero; stick = talking == nil ? keys.move : .zero; if keyed { goal = nil; wish = nil; wantsBasket = false } }
        if keys.act, !acted, hand != nil { act() }; acted = keys.act
        if roaming, simd_distance(pos, V3(8.8, 0, 16)) < 14 { outward = turn(outward, 0, 2, dt) }; facing = roaming ? outward : Self.quarter * ease((-3 - pos.x) / 8) * (pos.x < -15 ? 1 : 1 - ease((abs(pos.z - 1) - 6) / 6)); let st = Self.spin(V3(stick.x, 0, stick.y), facing), here = Self.lane(pos)
        var want = SIMD2(st.x, st.z); if talking != nil || step == .photo || work != nil || joy > 0 || five != nil { want = .zero; goal = nil }; if bounce > 0 { want *= 0.45; goal = nil }
        if autopilot, talking == nil, let v = next, UserDefaults.standard.string(forKey: "at") != "harvest" || taught { let s = people[v]!.at + people[v]!.stand; let q = Self.lane(s); if here.z < -24 || step == .walk { let w = here.z > -22 && abs(here.x) > 0.8 ? Self.world(V3(0, 0, -17.4)) : Self.world(V3(clamp(q.x), 0, max(q.z, here.z - 12))); goal = SIMD2(w.x, w.z) } else { goal = SIMD2(s.x, s.z) } }
        #if DEBUG
        if autopilot, hand == .drive, rest == 0, bounce == 0, merc.pos.z < -9, UserDefaults.standard.string(forKey: "at") == "garage" { press += dt; if press > 0.5 { press = 0; act() } }
        if talking == nil, let what = UserDefaults.standard.string(forKey: "at"), ["ball", "dogs", "garden", "coop"].contains(what), UserDefaults.standard.bool(forKey: "play") {
            if what == "ball", again <= 0, goals < 3 { let k = people[.bekim]!.at.z, to = V3(Self.mouth.x, 0, k > 8.2 ? Self.mouth.z0 + 0.5 : Self.mouth.z1 - 0.5), q = simd_normalize(V3(ballAt.x, 0, ballAt.z) - to), b = V3(ballAt.x, 0, ballAt.z), s = pos - b; goal = simd_dot(simd_normalize(s), q) > 0.93 ? SIMD2(b.x - q.x * 1.2, b.z - q.z * 1.2) : SIMD2(b.x + q.x * 1.7, b.z + q.z * 1.7) }
            else if hand != nil, rest == 0 { press += dt; if press > 0.6 { press = 0; act() } } else if what == "garden" { goal = SIMD2(min(pos.x + 0.6, 11.4), -27.95) } }
        if autopilot, talking == nil, !taught, guest == .away || guest == .coming, work == nil, joy <= 0, UserDefaults.standard.string(forKey: "at") == "harvest" {
            if !carrying { goal = SIMD2(basketAt.x - 1.1, basketAt.z - 0.1) } else if guest == .coming { goal = SIMD2(Garden.meet.x - 1.3, Garden.meet.z) } else if let i = garden.ripe(pos, within: 99) { goal = SIMD2(garden.crops[i].at.x, garden.crops[i].at.z + 0.84) }
            if hand == .take || carrying && hand != nil && hand != .plant { press += dt; if press > 0.35 { press = 0; act() } }
        }
        #endif
        if let g = goal { let v = via(V3(g.x, 0, g.y)), d = SIMD2(v.x - pos.x, v.z - pos.z), l = simd_length(d); if simd_distance(g, SIMD2(pos.x, pos.z)) < 0.2 { goal = nil } else { want = d / l * min(1, l * 1.2); if detour > 0 { detour -= dt; let c = cos(bend * 1.45), s = sin(bend * 1.45); want = SIMD2(want.x * c - want.y * s, want.x * s + want.y * c) } } } else { detour = 0 }
        let l = simd_length(want); if l > 1 { want /= l }
        vel += (want * 5.4 - vel) * (1 - exp(-10 * dt)); let old = pos; playing(want, dt); if play == nil { pos.x += vel.x * dt; pos.z += vel.y * dt; collide(old) } else { vel = .zero }; floor = driving ? merc.pos.y : damp(floor, roaming ? under(pos) : 0, 12, dt)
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
        gardening(dt, moved)
        if let c = garden.coop.update(dt, t, pos, near: simd_distance(pos, V3(16.8, 0, -28)) < 26 && !posed) { emit(.sfx(c)) }
        visitor(dt); football(dt); family(dt); garden.root.isHidden = pos.x < -45; feet = 0
        // Noizy and Tayna wait beside the basket and go with Noar wherever he goes behind the house
        let back0 = pos.z < -17.2 && !posed
        if back0, !greeted, talking == nil { greeted = true; for d in dogs { d.happy = 1.6 }; emit(.sfx("bark")); emit(.toast("Noizy and Tayna want to help! 🐶")) }
        for (i, d) in dogs.enumerated() {
            let s: Float = i == 0 ? 1 : -1, f = V3(sin(yaw), 0, cos(yaw)), to = back0 ? pos + V3(-f.z, 0, f.x) * s * 1.35 - f * 0.75 : kennel[i]
            d.speed = follow(d.root, fetch?.dog == i ? chase(d, dt) : to, dt, fetch?.dog == i ? 7.5 : 6.2); d.root.isHidden = garden.root.isHidden
            if d.speed == 0, back0 || simd_distance(pos, d.root.simdPosition) < 9 { let q = pos - d.root.simdPosition; d.root.simdEulerAngles.y = turn(d.root.simdEulerAngles.y, atan2(q.x, q.z), 6, dt) }
            d.tag.isHidden = talking != nil || simd_distance(pos, d.root.simdPosition) > 9; d.update(dt, t + Float(i) * 1.7)
        }
        garden.label.isHidden = taught || carrying || talking != nil; garden.label.simdPosition = basketAt + V3(0, 1.3 + sin(t * 3) * 0.08, 0)
        // people
        var closest: Voice?, best: Float = 2.5
        for (v, p) in people where !posed {
            let d = simd_distance(pos, p.at); if d < (p.body.seated ? 2.5 : 2.1), d < best, !p.body.root.isHidden, v != .dad || guest == .away, v != .sokol || sokol == .works { best = d; closest = v }
            if five?.who == v { continue }; let busy = v == .sokol && (sokol == .walks || sokol == .works && step == .home && talking != v && d > 3), to = remainder(atan2(pos.x - p.at.x, pos.z - p.at.z) - p.turn, 2 * .pi), face = d < 5 && !p.body.seated && !busy && !(v == .dad && stroll > 0) ? p.turn + to * 0.75 : p.yaw
            p.body.root.simdEulerAngles.y = turn(p.body.root.simdEulerAngles.y, strolling(v) ? p.yaw : face, 4, dt)
        }
        if talking == nil, start <= 0, !posed, play == nil, five == nil {
            if let v = closest, v == next || (step == .home && Gurrakoc.hosts.contains(v) && !met.contains(v)) { begin(v) }
            else if closest != near { near = closest; emit(.near(near)) }
        }
        if let v = talking, let p = people[v] { let s = p.at + p.stand; pos = damp(pos, s, 5, dt); yaw = turn(yaw, simd_distance(pos, s) > 0.3 ? atan2(s.x - pos.x, s.z - pos.z) : p.turn + remainder(atan2(p.at.x - s.x, p.at.z - s.z) - p.turn, 2 * .pi) * 0.62, 7, dt) }
        for (v, p) in people { let far = simd_distance(p.body.root.simdPosition, pos) > (driving ? 90 : 60); p.body.root.isHidden = far; if far { badges[v]!.isHidden = true; continue }
            p.body.speed = v == .dad ? stroll : v == .sokol && sokol == .walks ? 2.3 : 1.1; p.body.mood = five?.who == v ? .five : trip && v == .dad ? .idle : cheering > 0 && !posed && talking == nil && simd_distance(p.at, pos) < (driving ? 60 : 30) ? (v == .sokol || v == .marta ? .clap : v == .astrit ? .wave : .cheer) : strolling(v) || v == .sokol && sokol == .walks ? .walk : v == .dad && stroll > 0 ? .run : speaking == v ? .talk : step == .tug ? (match?.mood(v) ?? .idle) : (step == .photo ? ([.gona, .lulja].contains(v) ? .wave : .idle) : (!met.contains(v) && talking == nil && simd_distance(p.at, pos) < 14 ? .wave : .idle)); p.body.update(dt, t + p.at.x)
            let show = !driving && !met.contains(v) && (v != .dad || guest == .away) && talking == nil && !posed && (step == .home ? Gurrakoc.hosts.contains(v) : v == next); let g = badges[v]!; g.isHidden = !show; g.simdPosition = p.at + V3(0, (p.body.seated ? 1.75 : 2.15) + sin(t * 3) * 0.08, 0); g.childNodes[0].simdEulerAngles = V3(.pi / 2, t * 2, 0) }
        if let p = people[.sokol] { let on = step != .tug && step != .photo && sokol == .works && five?.who != .sokol; garden.hoe.isHidden = !on; if !on, !posed { p.body.grip = nil }; if on { p.body.grip = garden.dig(talking == .sokol ? 0 : t) } }
        if step != .tug { noar.root.simdPosition = pos + V3(0, up + feet + floor, 0); noar.root.simdEulerAngles.y = yaw }; noar.speed = play == nil ? moved * 1.1 : driving && !belted ? 4 : 0; aboard(dt); noar.deep = belted; noar.seated = play != nil && up > 0.1 || belted; noar.mood = five != nil ? (five!.time > 1.35 ? .cheer : .five) : driving && !belted ? .run : joy > 0 && talking == nil ? .cheer : work != nil || play != nil ? .idle : bounce > 0 ? .jump : speaking == .noar && match?.tattoos != true ? .talk : step == .tug ? (match?.mood(.noar) ?? .idle) : (step == .photo ? .wave : moved > 0.5 ? .run : .idle); noar.update(dt, t); for (n, d) in [(kian.root, Float(1)), (cat.root, 2.2)] { let on = step != .tug && step != .photo && simd_distance(V3(n.simdPosition.x, 0, n.simdPosition.z), Garden.mat) < 1.5; n.simdPosition.y = on ? 0.42 + abs(sin(t * 3.4 + d)) * 0.7 : (step == .tug || step == .photo ? n.simdPosition.y : 0) }
        if belted { noar.tool = true; noar.grip = merc.hands(Self.seat) } else if case .swing = play { noar.tool = true; noar.grip = (V3(-0.27, 1.05, 0.02), V3(0.27, 1.05, 0.02)) } else if noar.tool { noar.tool = false; noar.grip = nil }
        if case let .swing(a) = play { noar.root.simdEulerAngles.x = -sin(a * 2.1) * 0.55 } else if let (k, u) = noar.trick { // round his middle, not round his feet
            let w = ease(clamp01((u - 0.1) / 0.8)), a: Float = switch k { case .front: 2 * .pi * w; case .back: -2 * .pi * w; case .superman: 1.32 * ease(min(1, min(u, 1 - u) * 4)); default: 0 }, c = V3(0, 0.66, 0)
            let q = simd_quatf(angle: yaw + (k == .twist ? 4 * .pi * w : 0), axis: V3(0, 1, 0)) * simd_quatf(angle: a, axis: V3(1, 0, 0)); noar.root.simdOrientation = q; noar.root.simdPosition = pos + V3(0, up, 0) + c - q.act(c)
        } else if step != .tug { noar.root.simdEulerAngles = V3(0, noar.root.simdEulerAngles.y, 0) } else { noar.root.simdEulerAngles.x = 0 }
        // Kian and Miu
        var ks: Float = 0; let back = V3(sin(yaw), 0, cos(yaw)) * -1, side = V3(back.z, 0, -back.x)
        if driving { cat.running = false } else if trip { cat.running = follow(cat.root, pos - side * 0.85 + back * 0.55, dt, 6.6) > 0.6; cat.root.simdPosition.y = under(cat.root.simdPosition) } else if !posed { if [.walk, .dajt, .free].contains(step) { if simd_distance(kian.root.simdPosition, pos) > 14 { kian.root.simdPosition = pos + back * 6 }; ks = follow(kian.root, five.map { _ in pos + back * 0.55 + Self.spin(V3(0, 0, -0.75), facing) } ?? talking.map { people[$0]!.at + people[$0]!.stand * 0.5 + Self.spin(V3(0, 0, -0.75), people[$0]!.turn) } ?? (pos + side * 0.95 + back * 0.5), dt, 6.6); if ks < 0.4 { kian.root.simdEulerAngles.y = turn(kian.root.simdEulerAngles.y, talking.map { people[$0]!.turn + 0.2 } ?? yaw, 5, dt) } } 
            if simd_distance(cat.root.simdPosition, pos) > 14 { cat.root.simdPosition = pos + back * 5 }; let cs = follow(cat.root, talking.map { people[$0]!.at + Self.spin(V3(Self.spin(people[$0]!.stand, -people[$0]!.turn).x < 0 ? 0.95 : -0.95, 0, people[$0]!.body.seated ? 1.0 : 0.45), people[$0]!.turn) } ?? (pos - side * 0.85 + back * 0.55), dt, 6.6); cat.running = cs > 0.6 } else { cat.running = false }
        kian.speed = ks * 1.1; kian.deep = trip; kian.seated = trip; kian.mood = trip ? (cheering > 0 ? .wave : .idle) : speaking == .kian ? .talk : step == .tug ? (match?.mood(.kian) ?? .idle) : step == .photo ? .cheer : ks > 0.6 ? .run : (step == .gate || step == .home ? .wave : .idle); kian.update(dt, t + 0.6); cat.update(dt, t)
        cat.root.isHidden = driving && merc.out; road(dt); show(dt)
    }
    private func clamp(_ x: Float) -> Float { min(max(x, -2.8), 2.8) }
    /// The way to a place on the other side of the house leads past its left side
    private func via(_ to: V3, from: V3? = nil) -> V3 {
        let pos = from ?? self.pos, w = round(to, pos); return w.z < -17.6 && pos.z < -17.6 || pos.x < 4.6 && pos.z < -17.6 ? Garden.route(pos, w) : w
    }
    private func round(_ to: V3, _ pos: V3) -> V3 {
        let back = to.z < -17.6, behind = pos.z < -18.2, x: Float = 3.4; if to.x < 4.6, pos.x < 4.6 { return to }
        if back, !behind { return pos.z > -7.8 && abs(pos.x - x) > 0.9 ? V3(x, 0, -7) : V3(x, 0, -19) }
        if !back, pos.z < -8.4 { return behind && abs(pos.x - x) > 0.9 ? V3(x, 0, -19) : V3(x, 0, -7) }
        return to
    }
    /// The trampoline, the swing and the slide start by themselves when Noar gets to them; walking on ends them
    private func playing(_ want: SIMD2<Float>, _ dt: Float) {
        rest = max(0, rest - dt); up = 0; let free = talking == nil && !posed && start <= 0
        let on = free && play == nil && work == nil && five == nil && simd_distance(pos, Garden.mat) < 1.45
        dip = damp(dip, 0, 9, dt); garden.sag(dip); noar.trick = nil
        if on {
            if bounce == 0 { emit(.sfx("boing")); emit(.bounce(true)); hop = (0, 0.8, 1.2, nil); queued = nil; chain = 0; latest = nil }
            #if DEBUG
            if autopilot, queued == nil, hop.trick == nil { queued = Noar.Trick.allCases.first { !shown.contains($0) } }
            #endif
            bounce += dt; hop.t += dt; if simd_length(want) < 0.1 { yaw = turn(yaw, 0, 8, dt) }
            if hop.t >= hop.time { // back on the cloth
                emit(.sfx("boing")); dip = hop.trick == nil ? 0.13 : 0.22
                if let k = hop.trick { chain = k == latest ? 1 : chain + 1; latest = k; emit(.toast(chain > 1 ? "\(k.title)! \(k.icon) x\(chain)" : "\(k.title)! \(k.icon)")); emit(.coins(min(chain, 5))); emit(.sfx("coin")); cheering = 1.2; for d in dogs { d.happy = 1 }
                    if shown.insert(k).inserted, shown.count == Noar.Trick.allCases.count { emit(.sfx("win")); emit(.coins(20)); emit(.toast("All six tricks! Trampoline champion! 🏆")); cheering = 4 } } else { chain = 0; latest = nil }
                hop = queued == nil ? (0, 0.8, 1.2, nil) : (0, 1.3, 2.5, queued); if queued != nil { emit(.sfx("swish")) }; queued = nil
            }
            let u = hop.t / hop.time; up = 0.42 + 4 * u * (1 - u) * hop.high; noar.trick = hop.trick.map { ($0, u) }
        } else if bounce > 0 { bounce = 0; emit(.bounce(false)); up = 0 }
        if free, play == nil, rest == 0, work == nil {
            if simd_distance(pos, Garden.seats[0]) < 0.75 { play = .swing(0); goal = nil; emit(.sfx("swish")); emit(.toast("Wheee!")) }
            else if simd_distance(pos, Garden.ladder) < 0.75 { play = .slide(0); goal = nil }
        }
        switch play {
        case let .swing(a): let k = a + dt, w = sin(k * 2.1) * 0.62 * min(1, k / 2.5), p = Garden.seat(0, w); garden.swing(0, w); pos = V3(p.x, 0, p.z); up = p.y - 0.56; yaw = 0; play = .swing(k)
            if k > 1.5 && simd_length(want) > 0.4 || k > 12 { play = nil; rest = 2.5; garden.swing(0, 0); up = 0; pos = Garden.seats[0] + V3(0, 0, 1.3) }
        case let .slide(a): let k = a + dt, top = V3(Garden.ladder.x, 0, Garden.ladder.z + 0.9); play = .slide(k); yaw = 0
            if k < 1.3 { let u = k / 1.3; pos = lerp(Garden.ladder, top, u * u); up = u * 1.75 } else if k < 2.4 { let u = pow((k - 1.3) / 1.1, 1.6); if a < 1.3 { emit(.sfx("swish")); emit(.toast("Wheee!")) }; pos = lerp(top, Garden.bottom + V3(0, 0, -0.2), u); up = lerp(1.62, 0.02, u) } else { play = nil; rest = 1; up = 0; pos = Garden.bottom + V3(0, 0, 0.5) }
        case let .board(a): // round the bonnet to his door, in, belt on, and off
            let k = a + dt, door = merc.at(V3(1.35, 0, 0.3)), corner = merc.at(V3(1.35, 0, 2.9)), was = pos; play = k > 2.6 ? .drive : .board(k); merc.open = ease((k - 0.7) / 0.4) * (1 - ease((k - 1.7) / 0.4)); merc.stop(dt, under)
            if k < 0.55 { pos = lerp(from, corner, k / 0.55) } else if k < 1.1 { pos = lerp(corner, door, (k - 0.55) / 0.55) } else { pos = lerp(door, merc.at(Self.seat), ease((k - 1.1) / 0.5)) }; pos.y = 0
            if k < 1.1, simd_distance(pos, was) > 0.001 { yaw = turn(yaw, atan2(pos.x - was.x, pos.z - was.z), 16, dt) } else { yaw = turn(yaw, merc.yaw, 9, dt) }
            for (at, n) in [(Float(0.7), "door"), (2.05, "door"), (2.15, "ignition")] where a < at && k >= at { emit(.sfx(n)) }; if k > 2.6 { emit(.ride(true)); swing = merc.yaw; if country.goal == nil { onward() } else { emit(.way(country.goal)) }; if !hooted { hooted = true; emit(.say(Gurrakoc.belts, .dad)) } }
        case .drive:
            var c = Merc.Pedals(), k = Keys.read().move; let extra = Keys.read(); if simd_length(k) < 0.1 { k = stick }
            c.steer = pedals.wheel ?? min(max(k.x * 1.15, -1), 1); c.gas = max(pedals.gas, k.y < -0.15 ? min(1, -k.y * 1.3) : 0, extra.gas); c.brake = max(pedals.brake, k.y > 0.35 ? 1 : 0, extra.brake); c.slide = pedals.slide || extra.slide
            if extra.horn != hoot { hoot = extra.horn; if hoot { emit(.sfx("horn")); cheering = 1.6 } }; if extra.act, !acted { acted = true; leave(); break }
            #if DEBUG
            if autopilot { c = country.auto(merc); let k = UserDefaults.standard.float(forKey: "park"); press += dt; if k > 0, press > k { press = 0; leave(); break } }
            let hold = UserDefaults.standard; if let q = hold.string(forKey: "pedals") { let v = q.split(separator: ",").compactMap { Float($0) }; clock += dt; c = Merc.Pedals(steer: clock > v[3] ? v[0] : 0, gas: v[1], brake: v[2], slide: v.count > 4 && clock > v[3] && clock < v[3] + v[4]) }
            #endif
            if stopping { c = Merc.Pedals(steer: c.steer, brake: 0.55); look4 -= dt; if look4 <= 0 { look4 = 0.15; leave(); if case .pull = play { break } } } // too fast to stop here: slower first, then look again
            // the ground under the car, and the way the road goes
            let near = merc.out ? country.map.near(merc.pos.x, merc.pos.z) : nil, half = near.map { country.map.roads[$0.road].half } ?? 3; merc.grass = near.map { $0.d > half + 1.2 } ?? merc.out
            let way = near.flatMap { $0.d < half ? country.map.point($0.road, $0.s).d : nil }
            let hit = merc.drive(c, dt, lane: way, { [m = country.map] in m.keep($0, 0.95) }, under)
            if hit > 1.5 { emit(.sfx(hit > 5 ? "bump" : "kick")); jolt = min(1, hit * 0.09) }
            // somewhere he cannot get out of: back onto the road
            stuckFor = c.gas > 0.4 && abs(merc.speed) < 0.6 && merc.out ? stuckFor + dt : max(0, stuckFor - dt * 2)
            if stuckFor > 3.5, let q = near { stuckFor = 0; let p = country.map.point(q.road, q.s, dir: simd_dot(country.map.point(q.road, q.s).d, merc.ahead) < 0 ? -1 : 1, off: RoadMap.lane); merc.put(V3(p.p.x, country.map.tar(p.p.x, p.p.z), p.p.z), atan2(p.d.x, p.d.z)); emit(.sfx("swish")); emit(.toast("Back on the road!")) }
            screech -= dt; if merc.slip > 3, !merc.grass, screech <= 0 { screech = 0.34; emit(.sfx("skid")) }
            dials(dt)
        case let .pull(d): // off the road first, to a free place
            guard let b = bay else { play = .alight(0); break }; let left = b.length - d, want = min(max(merc.speed - 7 * dt, min(8, merc.speed + 4 * dt)), max(0.7, (7 * left).squareRoot())), go = min(d + want * dt, b.length)
            merc.follow(country.map.along(b, go), dt, want, under); play = go >= b.length - 0.02 ? .alight(0) : .pull(go); dials(dt)
        case let .alight(a):
            merc.stop(dt, under); let out = merc.at(V3(1.35, 0, 0.3)), inside = !merc.out && merc.pos.z < -8.5; if abs(merc.speed) > 0.3 { pos = V3(merc.pos.x, 0, merc.pos.z); yaw = merc.yaw; break }
            let k = a + dt, end = inside ? V3(8.1, 0, -7.9) : country.map.keep(merc.at(V3(aside ? -2 : 1.75, 0, 0.3)), 0.4, car: !merc.out), walk: Float = aside ? 2.2 : 0.7, was = pos; if a == 0 { emit(.sfx("door")); emit(.motor(nil)); emit(.ride(false)) }; play = .alight(k); merc.open = ease(k / 0.35) * (1 - ease((k - 1.0) / 0.3))
            pos = k < 0.7 ? lerp(merc.at(Self.seat), out, ease((k - 0.2) / 0.5)) : stroll((k - 0.7) / walk, aside ? [out, merc.at(V3(1.4, 0, 2.9)), merc.at(V3(-1.5, 0, 2.9)), end] : [out, end]); pos.y = 0; let go = pos - was; yaw = turn(yaw, k < 0.7 || simd_length(go) < 0.001 ? merc.yaw + Self.quarter : atan2(go.x, go.z), 9, dt); if a < 1.0, k >= 1.0 { emit(.sfx("door")) }
            if k > 0.75 + walk { play = nil; rest = 1; vel = .zero; acted = true; outward = merc.yaw + .pi; if trip { cat.root.simdPosition = pos; break }; if let d = people[.dad] { d.body.root.simdPosition = d.at; d.body.root.simdEulerAngles.y = d.yaw; d.body.root.simdScale = .one; d.body.seated = false; d.body.deep = false }
                kian.root.simdPosition = step == .free ? pos + V3(0.9, 0, 0.6) : kianAt; if step != .free { kian.root.simdEulerAngles.y = Self.quarter } }
        case nil: break
        }
    }
    private func dials(_ dt: Float) {
        hum -= dt; if hum <= 0 { hum = 0.08; emit(.motor(merc.rev)); emit(.dash(Dash.Frame(x: merc.pos.x, z: merc.pos.z, yaw: merc.yaw, speed: Int((abs(merc.speed) * 3.6).rounded()), left: Int(country.left), back: merc.speed < -0.5, way: country.route))) }; pos = V3(merc.pos.x, 0, merc.pos.z); yaw = merc.yaw
    }
    /// Along a few points, for `k` from 0 to 1
    private func stroll(_ k: Float, _ p: [V3]) -> V3 { let l = zip(p, p.dropFirst()).map { simd_distance($0, $1) }; var d = clamp01(k) * l.reduce(0, +); for (i, x) in l.enumerated() { if d <= x || i == l.count - 1 { return lerp(p[i], p[i + 1], min(1, d / max(x, 0.001))) }; d -= x }; return p[0] }
    /// He wants to get out. On a road the car first pulls over to a free place beside it; nobody gets out in the middle of the traffic
    private func leave() {
        aside = false; bay = nil; guard merc.out, country.map.gap(merc.pos.x, merc.pos.z) < 1.8 else { play = .alight(0); return }
        bay = country.map.bay(merc.pos, merc.ahead, merc.speed); guard let b = bay else { if merc.speed > 1 { stopping = true } else { stopping = false; emit(.toast("No room to park here. Drive on a little!")) }; return }; stopping = false
        let e = country.map.along(b, b.length), f = simd_normalize(e - country.map.along(b, b.length - 0.5)), door = e + V3(f.z, 0, -f.x) * 1.75; aside = country.map.gap(door.x, door.z) < 0.3; play = .pull(0); emit(.toast("Parking 🅿️"))
    }
    /// He sits in the car; before and after that he walks beside it
    private var belted: Bool { switch play { case let .board(k): k > 1.25; case .drive, .pull: true; case let .alight(k): k < 0.35; default: false } }
    /// Babi John next to Noar, and Kian behind them
    private func aboard(_ dt: Float) {
        jolt = damp(jolt, 0, 5, dt)
        for hit in country.update(dt, t, car: merc, driving: driving, driving ? merc.pos : pos) { switch hit {
            case .coin: emit(.sfx("coin")); emit(.coins(1))
            case let .car(v): emit(.sfx("bump")); jolt = min(1, v * 0.08); if driving, tell <= 0 { tell = 9; emit(.say(["Oops! Careful, Noar! Say sorry with the horn.", "Slow down a little, champion. Let the other cars pass.", "Ouch! Leave some room for the others."].randomElement()!, .dad)) }
            case .honk: emit(.sfx("horn"))
            case let .arrived(g): emit(.sfx("win")); emit(.coins(20)); been.insert(g.key); cheering = 3; emit(.arrived(g)); emit(.way(nil)); emit(.say(g.line, .dad)); tell = 9; pause = 5
            case .none: break } }
        tell = max(0, tell - dt); if pause > 0 { pause -= dt; if pause <= 0, driving, country.goal == nil { onward() } }
        if !trip, away { home() }; away = trip && merc.out
        if away, play == nil, !roaming, pos.x > -14, simd_distance(merc.pos, pos) > 60 { merc.put(Merc.home, 0); home(); away = false; emit(.toast("Babi John parked the car in the garage 🚗")) }
        // at Dajt the horn goes off by itself, and everybody waves
        greet = max(0, greet - dt); if driving, greet <= 0, simd_distance(merc.pos, V3(-314, merc.pos.y, 24)) < 42 { greet = 45; emit(.sfx("horn")); cheering = 4; beep = 0.95; if tell <= 0 { tell = 7; emit(.say("Look, that is Dajt! Hello Daja Beni! Hello, familja Bibaj!", .dad)) } }
        if beep > 0 { beep -= dt; if beep <= 0 { emit(.sfx("horn")) } }
        if driving, !left, merc.pos.x > 190 { left = true; emit(.say("This way goes to Klina. Gurrakoc is the other way, Noar. Let's turn around!", .dad)) }; if merc.pos.x < 60 { left = false }
        guard trip else { return }
        func sit(_ n: SCNNode, _ p: V3) { let (q, o) = merc.seat(p); n.simdPosition = q; n.simdOrientation = o }
        if belted { sit(noar.root, Self.seat - V3(0, 0.04, 0)) }
        if let d = people[.dad], guest == .away { d.body.seated = true; d.body.deep = true; d.body.root.simdScale = V3(repeating: 0.86); sit(d.body.root, V3(-0.37, -0.17, -0.06)); d.body.root.isHidden = false }
        sit(kian.root, V3(-0.3, -0.14, -0.86))
    }
    /// Babi John and Kian get out at home
    private func home() {
        if let d = people[.dad], guest == .away { d.body.root.simdPosition = d.at; d.body.root.simdEulerAngles = V3(0, d.yaw, 0); d.body.root.simdScale = .one; d.body.seated = false; d.body.deep = false }
        kian.root.simdPosition = step == .free ? pos + V3(0.9, 0, 0.6) : kianAt; kian.root.simdEulerAngles = V3(0, step == .free ? 0 : Self.quarter, 0)
    }
    private func under(_ p: V3) -> Float { country.map.ground(p.x, p.z) }
    /// The next place he has not been to, the nearest first; home when he has seen them all
    private func onward() {
        let p = merc.pos, g = OpenRoad.goals.filter { $0.key != "home" && !been.contains($0.key) }.min { a, b in func d(_ g: OpenRoad.Goal) -> Float { country.map.places[g.key].map { simd_distance(V3($0.x, 0, $0.z), V3(p.x, 0, p.z)) } ?? 1e9 }; return d(a) < d(b) }
        country.head(for: g?.key ?? "home", from: p); emit(.way(country.goal))
    }
    // MARK: football, fetch, and the family
    private static func football() -> SCNNode {
        let n = SCNNode(), s = SCNSphere(radius: 0.16), white = Mats.solid(hex(0xf7f7f4), rough: 0.4), dark = Mats.solid(hex(0x1c1d22), rough: 0.5); s.materials = [white]; n.add(SCNNode(geometry: s)); let g = (1 + sqrt(Float(5))) / 2
        for (a, b) in [(Float(1), g), (-1, g), (1, -g), (-1, -g)] { for v in [V3(0, a, b), V3(a, b, 0), V3(b, 0, a)] { let d = simd_normalize(v), c = SCNCylinder(radius: 0.052, height: 0.012); c.radialSegmentCount = 5; c.materials = [dark]; let k = SCNNode(geometry: c); k.simdPosition = d * 0.152; k.simdOrientation = simd_quatf(from: V3(0, 1, 0), to: d); n.add(k) } }
        return n
    }
    private var athome: Bool { step == .home || step == .gate || step == .free }
    private func football(_ dt: Float) {
        let m = Self.mouth; ball.isHidden = posed || pos.x < -40; guard athome, !ball.isHidden else { return }; kicked = max(0, kicked - dt)
        // Bekim follows the ball, not too fast
        if var k = people[.bekim], talking != .bekim, five?.who != .bekim { let z = min(max(ballAt.z, m.z0 + 0.6), m.z1 - 0.6), d = z - k.at.z; k.at.z += min(max(d, -0.95 * dt), 0.95 * dt); k.body.root.simdPosition = k.at; people[.bekim] = k
            let q = ballAt - k.at; if again <= 0, ballGo.x < -1, abs(q.x) < 0.45, abs(q.z) < 0.42, ballAt.y < 1.7 { ballGo = V3(3.5, 1.5, ballGo.z * 0.5 + (q.z > 0 ? 1.5 : -1.5)); emit(.sfx("kick")); emit(.toast("Saved! Try again! 🧤")) } }
        if again > 0 { again -= dt; if again <= 0 { ballAt = Self.spot + V3(0, 0.9, 0); ballGo = .zero } }
        let d = V3(ballAt.x - pos.x, 0, ballAt.z - pos.z), l = simd_length(d), sp = simd_length(vel)
        if play == nil, talking == nil, kicked == 0, again <= 0, l < 0.62, ballAt.y < 0.8, sp > 0.8 { let go = simd_normalize(simd_normalize(V3(vel.x, 0, vel.y)) * 1.4 + d / max(l, 0.01)); ballGo = go * (3.6 + sp * 1.25) + V3(0, 1.2 + sp * 0.35, 0); kicked = 0.35; emit(.sfx("kick")) }
        ballGo.y -= 9.8 * dt; ballAt += ballGo * dt
        if ballAt.y < 0.16 { ballAt.y = 0.16; ballGo.y = abs(ballGo.y) > 0.9 ? abs(ballGo.y) * 0.5 : 0; let f = exp(-1.15 * dt); ballGo.x *= f; ballGo.z *= f }
        let inside = ballAt.z > m.z0 && ballAt.z < m.z1 && ballAt.y < m.top
        if again <= 0, inside, ballAt.x < m.x - 0.1 { goals += 1; again = 2.2; cheering = 2.6; emit(.sfx("win")); emit(.coins(3)); emit(.toast("GOAL! ⚽️ \(goals)")); for d in dogs { d.happy = 2 } }
        if again > 0 { if ballAt.x < m.x - 0.8 { ballAt.x = m.x - 0.8; ballGo.x = 0; ballGo.z *= 0.3 } } else if ballAt.x < -12.9 { ballAt.x = -12.9; ballGo.x = abs(ballGo.x) * 0.6 }
        if ballAt.x > 20 { ballAt.x = 20; ballGo.x = -abs(ballGo.x) * 0.6 }; if ballAt.z > 11.5 { ballAt.z = 11.5; ballGo.z = -abs(ballGo.z) * 0.6 }; if ballAt.z < -7 { ballAt.z = -7; ballGo.z = abs(ballGo.z) * 0.6 }
        ball.simdPosition = ballAt; let g = simd_length(SIMD2(ballGo.x, ballGo.z)); if g > 0.05 { ball.simdOrientation = simd_quatf(angle: g * dt / 0.16, axis: V3(ballGo.z, 0, -ballGo.x) / g) * ball.simdOrientation }
    }
    /// Where the dog runs: to the ball, and back to Noar with it
    private func chase(_ d: Dog, _ dt: Float) -> V3 {
        guard var f = fetch else { return pos }; let p = d.root.simdPosition, fwd = V3(sin(d.root.simdEulerAngles.y), 0, cos(d.root.simdEulerAngles.y))
        if !f.back { if simd_length(f.go) > 0.05 { f.go.y -= 9.8 * dt; f.at += f.go * dt; f.at = V3(min(max(f.at.x, -13), 36), f.at.y, min(max(f.at.z, -34), -18.6)); if f.at.y < 0.06 { f.at.y = 0.06; f.go = f.go.y < -1 ? V3(f.go.x * 0.6, -f.go.y * 0.45, f.go.z * 0.6) : .zero } }
            if f.go == .zero { f.at = Garden.push(f.at, 0.3) }; if simd_distance(V3(f.at.x, 0, f.at.z), V3(p.x, 0, p.z)) < 0.55, f.at.y < 0.7 { f.back = true; emit(.sfx("bark")) } }
        else { f.at = p + fwd * 0.5 + V3(0, 0.62, 0); if simd_distance(p, pos) < 1.6 { fetch = nil; tennis.isHidden = true; d.happy = 1.8; emit(.coins(1)); emit(.toast("Good dog! 🎾")); return pos } }
        fetch = f; tennis.simdPosition = f.at; tennis.isHidden = false; return f.back ? pos : V3(f.at.x, 0, f.at.z)
    }
    private func strolling(_ v: Voice) -> Bool { guard let s = strolls[v] else { return false }; return s.wait <= 0 && athome && talking == nil && (people[v].map { simd_distance($0.at, pos) > 4.5 || driving } ?? false) }
    /// Little walks around the yard, and high fives
    private func family(_ dt: Float) {
        cheering = max(0, cheering - dt)
        if athome, talking == nil { for v in strolls.keys { guard var s = strolls[v], var p = people[v], p.at.x > -14 else { continue }; if s.wait > 0 { s.wait -= dt; strolls[v] = s; continue }; guard strolling(v), cheering <= 0 else { continue }
            let d = s.way[s.to] - p.at, l = simd_length(d); if l < 0.12 { s.to = (s.to + 1) % s.way.count; s.wait = 4 + Float(s.to) * 2.5; p.yaw = 0; strolls[v] = s } else { p.at += d / l * min(l, 1.05 * dt); p.yaw = atan2(d.x, d.z); p.body.root.simdPosition = p.at }; people[v] = p } }
        lead(dt)
        guard var f = five, let p = people[f.who] else { clash.isHidden = true; return }; let old = f.time; f.time += dt; five = f; let u = f.time, hit: Float = 0.95
        // Noar stands at their side of the camera, both turned to each other; the hands meet above his shoulder
        let own = Self.spin(p.stand, -p.turn), d = Self.spin(V3(own.x < 0 ? -1 : 1, 0, 0), p.turn), up = V3(0, 1, 0)
        let mine = noar.arm * 0.74, wrist = noar.shoulder + noar.arm * 0.5, gap = mine + 0.06 + (p.body.seated ? 0.62 : p.body.arm * 0.72)
        pos = damp(pos, p.at + d * gap, 9, dt); let m = p.at + d * gap; yaw = turn(yaw, simd_distance(pos, m) > 0.35 ? atan2(m.x - pos.x, m.z - pos.z) : atan2(-d.x, -d.z), 13, dt); p.body.root.simdEulerAngles.y = turn(p.body.root.simdEulerAngles.y, p.body.seated ? p.yaw + (own.x < 0 ? -0.6 : 0.6) : atan2(d.x, d.z), 11, dt)
        let meet = m - d * (mine + 0.03) + up * wrist, back = ease((u - 0.3) / 0.35), go = pow(clamp01((u - 0.72) / (hit - 0.72)), 2), off = ease((u - hit - 0.09) / 0.2), down = ease((u - hit - 0.3) / 0.4)
        for (n, s, tall) in [(noar, Float(1), Float(0)), (p.body, -1, 1)] as [(Noar, Float, Float)] {
            let at = n.root.simdConvertPosition(meet + d * s * 0.03, from: nil), ready = V3(-0.2 - 0.06 * tall, at.y + 0.04, at.z * 0.3), after = at + V3(-0.05, 0.05, -0.12)
            n.high = lerp(lerp(lerp(lerp(n.rest, ready, back), at, go), after, off), n.rest, down)
        }
        if old < hit, u >= hit { emit(.sfx("clap")); emit(.toast("High five! 🖐️")); if fived.insert(f.who).inserted { emit(.coins(2)) } }
        let k = clamp01((u - hit) / 0.35); clash.isHidden = u < hit || k >= 1; clash.simdPosition = meet + up * 0.08 + Self.spin(V3(0, 0, -0.16), p.turn); clash.simdScale = V3(repeating: 0.35 + k * 0.9); clash.opacity = CGFloat(1 - k)
        if u > 2.3 { five = nil; noar.high = nil; p.body.high = nil }
    }
    /// Grandfather Sokol goes ahead into his garden after the welcome
    private func lead(_ dt: Float) {
        guard sokol == .walks, var p = people[.sokol] else { return }; if posed { toWork(); return }
        let w = via(Garden.sokol, from: p.at), v = V3(w.x - p.at.x, 0, w.z - p.at.z), l = simd_length(v); if simd_distance(p.at, Garden.sokol) < 0.2 { toWork(); return }
        guard talking == nil || simd_distance(p.at, pos) > 3 else { return }
        p.at += v / max(l, 0.01) * min(l, 2.5 * dt); p.yaw = atan2(v.x, v.z); p.body.root.simdPosition = p.at; people[.sokol] = p
    }
    private func toWork() { guard sokol != .works else { return }; sokol = .works; people[.sokol]!.at = Garden.sokol; people[.sokol]!.yaw = -0.15; people[.sokol]!.stand = V3(-1.25, 0, 0.75); if !posed { people[.sokol]!.body.root.simdPosition = Garden.sokol } }
    // MARK: the harvest
    private func putDown(_ p: V3) { carrying = false; basketAt = V3(p.x, 0, p.z); noar.carry = nil }
    /// A finger on the basket or on something to pick: go there and do it
    private func reachFor(_ o: V3, _ d: V3) -> Bool {
        if !carrying, Garden.off(basketAt + V3(0, 0.4, 0), o, d) < 0.75 { wantsBasket = true; let v = pos - basketAt, l = max(simd_length(v), 0.1); goal = SIMD2(basketAt.x + v.x / l * 1.0, basketAt.z + v.z / l * 1.0); return true }
        guard let i = garden.touched(o, d) else { return false }; let c = garden.crops[i]
        if !carrying { emit(.toast("Take the basket first! 🧺")); return true }
        if !garden.needs(c.kind) { emit(.toast("We have enough \(c.kind.many)! \(c.kind.icon)")); return true }
        wish = i; let v = pos - c.at, l = max(simd_length(v), 0.1); goal = l < 1.0 ? nil : SIMD2(c.at.x, c.at.z + 0.84); return true
    }
    /// The big button
    private func act() {
        guard work == nil, talking == nil, joy <= 0 else { return }; goal = nil
        switch hand {
        case .take: carrying = true; wantsBasket = false; emit(.sfx("listen_ok")); emit(.list(garden.got)); if garden.got.isEmpty { emit(.toast("Now pick what is on the list!")) }
        case .plant: if let h = garden.hole(pos) { work = (nil, h, 0); watering = false }
        case .water: if let h = garden.dry(pos) { work = (nil, h, 0); watering = true }
        case .drive: from = pos; kianAt = kian.root.simdPosition; play = .board(0); hum = 0
        case .fetch: if let i = dogs.indices.min(by: { simd_distance(dogs[$0].root.simdPosition, pos) < simd_distance(dogs[$1].root.simdPosition, pos) }) { fetch = (i, false, pos + V3(0, 1.1, 0), V3(sin(yaw) * 6.5, 4.2, cos(yaw) * 6.5)); emit(.sfx("swish")) }
        case .pick: if let i = taught ? wishEgg : wish ?? garden.ripe(pos), garden.crops[i].ripe { work = (i, nil, 0); garden.hold(i) }; wish = nil
        case nil: break
        }
    }
    private func gardening(_ dt: Float, _ moved: Float) {
        joy = max(0, joy - dt)
        if carrying, step == .tug || step == .photo || pos.z > -11 || pos.x < -11 { putDown(Garden.home); emit(.list(nil)); if !posed, step != .tug { emit(.toast("The basket waits in the garden. 🧺")) } }
        if carrying, play != nil || bounce > 0 { putDown(pos + V3(-1.9, 0, 1.6)) }
        // which button to show
        var now: Hand?; let free = talking == nil && !posed && start <= 0 && play == nil && bounce == 0 && work == nil && joy <= 0 && step != .tug && guest != .here
        if free, !taught {
            if !carrying, simd_distance(pos, basketAt) < 1.7 { now = .take }
            else if carrying, let i = wish.flatMap({ simd_distance(garden.crops[$0].at, pos) < 1.25 ? $0 : nil }) ?? garden.ripe(pos) { now = .pick(garden.crops[i].kind) }
        }
        if free, now == nil, taught, let i = garden.egg(pos) { wishEgg = i; now = .pick(.egg) }
        if free, now == nil { if garden.dry(pos) != nil { now = .water } else if garden.hole(pos) != nil { now = .plant } else if athome, five == nil, guest == .away, merc.distance(V3(pos.x, merc.pos.y, pos.z)) < 2.7 { now = .drive }
            else if five == nil, !carrying, near == nil, fetch == nil, pos.z < -18, still > 0.5, let d = dogs.first(where: { simd_distance($0.root.simdPosition, pos) < 2.4 }), Garden.bed(pos) == nil { now = .fetch(d === dogs[0] ? "Noizy" : "Tayna") } }
        still = moved < 0.3 ? still + dt : 0
        // Grandfather Sokol explains the bed he stands at
        let here: Plot? = free && pos.z < -17.6 ? Garden.bed(pos).map { $0.kind.map { .fruit($0) } ?? .own } : work != nil ? plot : nil
        if here != plot { plot = here; emit(.bed(here)) }
        if now != hand { hand = now; emit(.hand(now)) }
        if wantsBasket, now == .take, moved < 3 || simd_distance(pos, basketAt) < 1.2 { act() }
        if let i = wish { if !garden.crops[i].ripe { wish = nil } else if free, simd_distance(garden.crops[i].at, pos) < 1.1 { act() } }
        garden.grow(dt, t, target: free && carrying && !taught ? wish ?? garden.ripe(pos) : free && taught ? garden.egg(pos) : nil)
        // the basket on the ground or in his hand
        let grip = V3(-0.4, 0.74 + (moved > 0.5 ? sin(t * 11) * 0.025 : 0), 0.05), size: Float = carrying ? 0.6 : 0.95, k = damp(garden.basket.simdScale.x, size, 9, dt)
        garden.basket.simdScale = V3(repeating: k); noar.carry = carrying ? grip : nil
        let spot = carrying ? pos + V3(0, feet, 0) + Self.spin(grip - V3(0, 0.88 * k, 0), yaw) : basketAt, gap = simd_distance(spot, garden.basket.simdPosition)
        garden.basket.simdPosition = carrying && gap < 0.35 ? spot : damp(garden.basket.simdPosition, spot, 16, dt); garden.basket.simdEulerAngles = V3(0, (carrying ? yaw : 0.4) + .pi / 2 * (carrying ? 0 : 1), moved > 0.5 && carrying ? sin(t * 9) * 0.07 : 0)
        // bending down, taking it, and laying it in the basket
        guard var w = work else { garden.pour(nil, 0, 0, t); noar.reach = nil; noar.bend = damp(noar.bend, 0, 12, dt); return }
        let old = w.time; w.time += dt; work = w; let u = w.time, target = w.crop.map { garden.crops[$0].home + V3(0, garden.crops[$0].kind == .tomato ? 0.55 : 0.2, 0) } ?? Garden.row[w.hole ?? 0] + V3(0, 0.05, 0)
        yaw = turn(yaw, atan2(target.x - pos.x, target.z - pos.z), 12, dt)
        let low = min(1, max(0.2, (1.15 - target.y) / 1.1)), rest = V3(0.3, 0.72, 0.12), there = noar.root.simdConvertPosition(target, from: nil), into = grip + V3(0.02, 0.02, 0.12)
        noar.bend = low * (u < 0.45 ? ease(u / 0.4) : 1 - ease((u - 0.5) / 0.35))
        noar.reach = u < 0.45 ? lerp(rest, there, ease(u / 0.4)) : w.crop == nil ? lerp(there, rest, ease((u - 0.6) / 0.4)) : u < 0.95 ? lerp(there, into, ease((u - 0.5) / 0.42)) + V3(0, sin(ease((u - 0.5) / 0.42) * .pi) * 0.18, 0.1 * sin(ease((u - 0.5) / 0.42) * .pi)) : lerp(into, rest, ease((u - 0.95) / 0.25))
        if watering, w.crop == nil { // both feet still, the can in his left hand
            let k = ease(u / 0.35) * (1 - ease((u - 1.7) / 0.3)); noar.bend = 0.15 * k; noar.reach = lerp(rest, V3(0.2, 0.98, 0.36), k); garden.pour(noar.handL.simdWorldPosition, yaw, k, t)
            if old < 0.3, u >= 0.3 { emit(.sfx("slide")) }; if old < 1.2, u >= 1.2, let h = w.hole { garden.water(h); emit(.sfx("power")); emit(.coins(2)); emit(.toast("Now it grows! 💧")) }; if u > 2.05 { work = nil }; return
        }
        if let i = w.crop {
            if u > 0.42, u < 0.95 { let c = garden.crops[i], g = ease((u - 0.42) / 0.14); c.fruit.simdPosition = lerp(c.home, noar.handL.simdWorldPosition - V3(0, c.kind == .tomato ? 0.32 : 0.1, 0), g); c.fruit.simdScale = V3(repeating: lerp(1, c.kind == .pumpkin ? 0.55 : 0.6, g)) }
            if old <= 0.42, u > 0.42 { emit(.sfx("tap")) }
            if old < 0.95, u >= 0.95, taught { garden.free(i, gone: true); eggs += 1; emit(.sfx("coin")); emit(.coins(2)); emit(.toast("A fresh egg! 🥚 \(eggs)")) }
            else if old < 0.95, u >= 0.95 { garden.drop(i); emit(.sfx("coin")); emit(.list(garden.got)); let f = garden.crops[i].kind; for d in dogs { d.happy = 0.9 }; if !garden.needs(f), !garden.done { emit(.toast("All the \(f.many)! \(f.icon) ✅")) } }
        } else if let h = w.hole, old < 0.5, u >= 0.5 { garden.plant(h); emit(.sfx("power")); emit(.coins(5)); if garden.planted == 6 { emit(.toast("Six tomato plants! Well done! 🍅")) } }
        if u > 1.2 { work = nil }
    }
    private func collide(_ old: V3) {
        let doors = (pos.z < 14 && pos.x > 5.7 && pos.x < 11.9) || (pos.z < 14 && pos.x > -323 && pos.x < -307) // back into the yard by the drive, and to the family at Dajt
        if RoadMap.wild(old), !(doors && pos.z < 14) { // out in the country, on foot
            pos = country.map.keep(pos, 0.35, car: false); for z in [Float(-1.35), 0, 1.35] where merc.out { let c = merc.at(V3(0, 0, z)), d = SIMD2(pos.x - c.x, pos.z - c.z), l = simd_length(d); if l < 1.15, l > 0.01 { pos.x = c.x + d.x / l * 1.15; pos.z = c.z + d.y / l * 1.15 } } ; return }
        let shut = step == .home || step == .gate; var q = Self.lane(pos); let was = Self.lane(old), g = Self.gateZ
        if was.z >= g + 0.7, shut || abs(q.x) > 1.4 { q.z = max(q.z, g + 0.75) } // the fence
        if q.z < g + 0.7 { let dajt = q.z < -312 && q.z > -329, w: Float = q.z > g - 1.4 ? 1.4 : dajt && was.x < -8.9 ? 13.6 : q.z > -312 ? 2.9 : 9; if was.z < g - 1.4, abs(q.x) > 1.4 { q.z = min(q.z, g - 1.45) }; q.x = min(max(q.x, -w), w); q.z = max(q.z, -324) }
        if wait > 0 { q.z = max(q.z, -166.5) }
        pos = Self.world(q); pos.x = min(pos.x, 37); if q.z > g + 0.6 { pos.z = min(max(pos.z, -34.8), pos.x > 5.6 && pos.x < 12 ? 14.5 : 11) }
        let e: Float = 0.35, x0 = 5.3 - e, x1 = 23.7 + e, z0 = -17.7 - e, z1 = -8.6 + e // the house
        if pos.x > x0, pos.x < x1, pos.z > z0, pos.z < z1 { let d = [pos.x - x0, x1 - pos.x, pos.z - z0, z1 - pos.z], m = d.min()!; if m == d[0] { pos.x = x0 } else if m == d[1] { pos.x = x1 } else if m == d[2] { pos.z = z0 } else { pos.z = z1 } }
        if pos.z < -17.6, play == nil { pos = Garden.push(pos, 0.32) }
        guard talking == nil, five == nil, !posed else { return }
        let crate: (Float, Float, Float) = (basketAt.x, basketAt.z, carrying ? Float(-1) : Float(0.45))
        for (x, z, r) in solid + [crate] + (merc.pos.z > -9 ? [Float(-1.35), 0, 1.35].map { let c = merc.at(V3(0, 0, $0)); return (c.x, c.z, Float(0.85)) } : []) + people.values.map({ ($0.at.x, $0.at.z, 0.75) }) { let d = SIMD2(pos.x - x, pos.z - z), l = simd_length(d); if l < r + 0.25 { let q = l < 0.01 ? SIMD2<Float>(1, 0) : d / l; pos.x = x + q.x * (r + 0.25); pos.z = z + q.y * (r + 0.25) } }
    }
    /// What happens along the 300 m
    private func road(_ dt: Float) {
        let here = Self.lane(pos)
        open = damp(open, step == .home || step == .gate ? 0 : 1, 2.5, dt); for (i, g) in gate.enumerated() { g.simdEulerAngles.y = (i == 0 ? 1 : -1) * open * 1.75 }
        for i in blooms.indices { let (p, n) = blooms[i]; if n.isHidden { continue }; n.childNodes[0].simdEulerAngles.y = t; if simd_distance(p, pos) < 1.3, step == .walk || step == .free { n.isHidden = true; picked += 1; emit(.flowers(picked)); emit(.sfx("power")) } }
        guard step == .walk || step == .dajt else { return }
        let m = max(0, Int((here.z - Self.dajtZ).rounded())); if m != metres, talking == nil { metres = min(m, 300); emit(.metres(metres)) }
        if said == 0, here.z < -85 { said = 1; emit(.say("Do you know, Noar? In Albanian, daja means Mum's brother. That's why we call it Dajt!", .dad)) }
        if said == 1, here.z < -158 { said = 2; wait = 6.5; emit(.say("Stop, boys! Let the sheep cross the road.", .dad)) }
        if wait > 0 { wait -= dt; for (k, s) in flock.enumerated() { s.simdPosition.x -= dt * 2.7; let x = abs(abs(s.simdPosition.x) - 3.75); s.simdPosition.y = max(0, 1.25 * (1 - x * x / 1.7)) + abs(sin(t * 9 + Float(k))) * 0.05 }; if wait <= 0 { emit(.sfx("listen_ok")); emit(.toast("Good waiting! ⭐️ +10")) } }
        if said == 2, here.z < -245 { said = 3; emit(.say("House! House! Daja Beni!", .kian)) }
        if step == .walk, here.z < -305 { step = .dajt }
    }
    private func show(_ dt: Float) {
        let here = Self.lane(pos), turn = facing; for (z, n) in slices { n.isHidden = z < here.z - 118 || z > here.z + 26 }
        for v in raised { if let f = flags[v] { f.isHidden = step == .photo && v == .gona; f.childNodes[1].simdPosition.y = damp(f.childNodes[1].simdPosition.y, 3.75, 1.1, dt) } }
        ridge.simdPosition = V3(max(pos.x, -60), 0, -150); far.simdPosition = V3(pos.x - 135, 0, 0); light.follow(pos + V3(0, driving ? merc.pos.y : floor, 0) + (driving ? merc.ahead * 5 + V3(0, 0, 7) : Self.spin(V3(0, 0, 3), turn)), t)
        // behind the house the house would stand in the way of the camera
        cut = damp(cut, pos.z < -15.5 && pos.x > 2 && step != .tug && step != .photo ? 0 : 1, 9, dt); for n in [own, shade] { n.opacity = CGFloat(cut); n.isHidden = cut < 0.03 }
        // the mountains: Istog lies at the foot of the big ones in the north, so they grow on the way there
        let abroad = (driving || roaming) && RoadMap.wild(pos), south = driving || pos.z > 12, wide = abroad ? max(ease((pos.z - 13) / 9), ease((-331 - pos.x) / 12)) : 0, out = wide > 0, high = (driving ? merc.pos.y : floor) - 8 * wide, d = lerp(200, 340, wide), up2 = 1.25 + 0.95 * clamp01((-300 - pos.x) / 3400); for n in backs { n.isHidden = !south }
        backs[0].simdPosition = V3(pos.x, high, pos.z + d); backs[0].simdScale = V3(lerp(1, 2.4, wide), lerp(1, 1.2, wide), lerp(1, 1.6, wide)); backs[1].simdPosition = V3(pos.x + d, high, pos.z); backs[1].simdScale = V3(lerp(1, 2.4, wide), lerp(1, 0.6, wide), lerp(1, 1.6, wide))
        if out { ridge.simdPosition = lerp(ridge.simdPosition, V3(pos.x, high, pos.z - d), wide); far.simdPosition = lerp(far.simdPosition, V3(pos.x - d, high, pos.z), wide) }; ridge.simdScale = lerp(V3.one, V3(2.4, 0.6, 1.5), wide); far.simdScale = lerp(V3.one, V3(2.4, up2, 1.6), wide)
        let clear = driving || roaming ? wide : 0; if abs(clear - haze) > 0.01 || clear == 0 && haze != 0 { haze = clear; scene.fogStartDistance = CGFloat(lerp(70, 90, clear)); scene.fogEndDistance = CGFloat(lerp(400, 700, clear)) }
        nest.isHidden = pos.x < -760; country.root.isHidden = !south && !out && start <= 0 && pos.x > -14 && pos.z < 0
        if driving || roaming { for (z, n) in slices { n.isHidden = abs(z - here.z) > 250 } }
        // the arrow leads to the next thing on the list while he carries the basket, otherwise to the next person
        let lead: V3? = guest == .coming ? Garden.meet : carrying && !taught ? (work == nil && !garden.done ? garden.ripe(pos, within: 99).map { garden.crops[$0].at + V3(0, 0, 0.84) } : nil) : next.map { people[$0]!.at }
        if !posed, !driving, bounce == 0, talking == nil, start <= 0, joy <= 0, let to = roaming ? merc.pos : lead { let d = (roaming ? V3(to.x, 0, to.z) : via(to)) - pos, l = max(simd_length(d), simd_distance(to, pos)); arrow.isHidden = l < (carrying ? 1.2 : 2.6); arrow.simdPosition = pos + d / max(simd_length(d), 0.1) * (1.05 + sin(t * 5) * 0.12) + V3(0, 0.07 + floor, 0); arrow.simdEulerAngles.y = atan2(d.x, d.z) } else { arrow.isHidden = true }
        let k: Float = here.z < -24 && !roaming ? 1 : 0; var e = pos + Self.spin(V3(-here.x * 0.18 * k, 4.3 + up * 0.3, 7.6), turn), a = pos + Self.spin(V3(-here.x * 0.1 * k, 0.7 + up * 0.5, -1.6), turn); e.y += floor; a.y += floor; if roaming { e = country.map.view(pos, e, 3) }
        if let v = talking, let p = people[v] { let c = p.at + p.stand * 0.5; e = c + Self.spin(V3(sin(t * 0.3) * 0.15, 1.75, 4.6), p.turn); a = c + V3(0, p.body.seated ? 0.3 : 0.42, 0) }
        if talking == .marta, sokol == .welcomes { let c = V3(12.35, 0, 5.7); e = c + V3(sin(t * 0.3) * 0.12, 1.6, 5.7); a = c + V3(0, 0.62, 0) }
        if step == .photo, !steps.isHidden { let c = Self.photoAt; e = c + V3(sin(t * 0.3) * 0.2, 2.6, 5.9); a = c + V3(0, 0.45, -3) }
        var glide: Float?; if step == .tug, let m = match { let v = m.view(t, screen); (e, a) = (v.0, v.1); glide = v.2 }
        if bounce > 0 { e = Garden.mat + V3(0, 2.6 + up * 0.25, 7.0); a = Garden.mat + V3(0, 1.0 + up * 0.62, 0) }
        if let f = five, let p = people[f.who] { let c = (pos + p.at) / 2; e = c + Self.spin(V3(0.25, 1.45, 3.7), p.turn); a = c + V3(0, 0.82, 0) }
        if driving { // behind the car; while it stands in the garage from the yard, and round its left side when it comes out
            let f = merc.ahead, k = lerp(1, ease((merc.pos.z - 1) / 9), merc.out ? 1 : ease(f.z * 3)), b = merc.yaw + .pi * k, v = abs(merc.speed)
            e = merc.pos + V3(sin(b) * 6.8, 2.6, cos(b) * 6.8); a = merc.pos + f * lerp(-0.2, 3.4, k) + V3(0, 0.85, 0); glide = 6
            // out on the road it hangs behind the car, a little late in the corners, further back and wider when it is fast
            let go = v > 4 && merc.speed > 0 ? atan2(merc.vel.x, merc.vel.z) : merc.yaw; swing += remainder(merc.yaw + remainder(go - merc.yaw, 2 * .pi) * 0.5 - swing, 2 * .pi) * (1 - exp(-(2.6 + v * 0.09) * dt)); let w = merc.pos.x < -300 ? 1 : ease((merc.pos.z - 9) / 7)
            if w > 0 { let near = V3(-318 - merc.pos.x, 0, 3 - merc.pos.z), side = simd_dot(near, V3(-merc.ahead.z, 0, merc.ahead.x)), front = simd_dot(near, merc.ahead); glance = damp(glance, merc.pos.x < -200 && merc.pos.x > -345 && simd_length(near) < 85 && front > 2 ? (side > 0 ? -1 : 1) * 0.42 * ease((85 - simd_length(near)) / 30) : 0, 2.6, dt); let look = swing + glance, q = V3(sin(look), 0, cos(look)); var e2 = merc.pos - q * (7.4 + v * 0.05) + V3(0, 3.0 + v * 0.012, 0); let a2 = merc.pos + q * 6 + V3(0, 1.05, 0); if merc.out { e2 = country.map.view(merc.pos, e2, 0.9) }; e2.y = max(e2.y, under(e2) + 1.3); e = lerp(e, e2, w); a = lerp(a, a2, w); glide = lerp(6, 16, w); let j = jolt * jolt * 0.5; e += V3(sin(t * 61), sin(t * 73), 0) * j; a += V3(sin(t * 67), sin(t * 59), 0) * j * 0.6 } }
        let lens = CGFloat(damp(Float(camera.camera!.fieldOfView), driving && (merc.pos.z > 9 || merc.out) ? 62 + min(14, abs(merc.speed) * 0.5) : 58, 3, dt)); if abs(lens - camera.camera!.fieldOfView) > 0.02 { camera.camera!.fieldOfView = lens }
        if start > 0 { let u = ease((4.2 - start) / 4); e = V3(11.1 + u * 1.6, 1.75, 15.5); a = V3(10 + u * 10.5, 3.3, -9) } // first look at the house
        if first { eye = e; look = a; first = false }
        eye = damp(eye, e, glide ?? (talking != nil ? 3 : 5), dt); look = damp(look, a, glide.map { $0 * 1.15 } ?? (talking != nil ? 3 : 6), dt); camera.simdPosition = eye; camera.aim(look); country.clearView(eye, merc.pos, driving && merc.out)
    }
    #if DEBUG
    var where_: String { (play == nil ? "walk " : "") + String(format: "slip %.1f pos %.1f %.1f y %.1f km/h %.0f left %.0f ", merc.slip, pos.x, pos.z, merc.pos.y, merc.speed * 3.6, country.left) + country.state }
    var debugSkip: String? { didSet { if let s = debugSkip { lock.withLock { jump = s } } } }
    func skip(_ s: String) {
        met = Set(Gurrakoc.hosts + [.mum]); start = 0; toWork()
        switch s {
        case "gate": step = .gate; pos = Self.world(V3(0, 0, -13))
        case "astrit": step = .home; met.remove(.astrit); pos = V3(24, 0, 1)
        case "lulja": step = .home; met.remove(.lulja); pos = V3(12, 0, 0)
        case "sokol": step = .home; met.remove(.sokol); pos = V3(12, 0, -20)
        case "around": step = .home; met.remove(.sokol); pos = V3(20, 0, 2)
        case "garden": step = .free; pos = V3(6.6, 0, -27.95)
        case "harvest": step = .gate; pos = V3(3.4, 0, -19.5)
        case "basket": step = .free; pos = V3(3.4, 0, -16.5); goal = SIMD2(3.4, -19.4)
        case "carry": step = .gate; pos = V3(-1.3, 0, -21.2); carrying = true; emit(.list(garden.got))
        case "swing": step = .free; pos = V3(27, 0, -22); goal = SIMD2(27, -24.4)
        case "slide": step = .free; pos = V3(31, 0, -27.5); goal = SIMD2(33, -27.1)
        case "jump": step = .free; pos = V3(22.6, 0, -23.4)
        case "house": start = 99; sokol = .welcomes
        case "garage": step = .free; pos = V3(7.4, 0, -4.5); goal = SIMD2(7.4, -8)
        case "drive": step = .free; play = .drive; kianAt = pos; hooted = true; emit(.ride(true)); let u = UserDefaults.standard; if let q = u.string(forKey: "from")?.replacingOccurrences(of: "@", with: "").split(separator: ",").compactMap({ Float($0) }), q.count > 1, let s = country.map.near(q[0], q[1], reach: 20) { let p = country.map.point(s.road, s.s, dir: q.count > 2 ? q[2] : 1, off: RoadMap.lane); merc.put(V3(p.p.x, country.map.tar(p.p.x, p.p.z), p.p.z), atan2(p.d.x, p.d.z)); swing = merc.yaw; first = true }; if let g = u.string(forKey: "to") { country.head(for: g, from: merc.pos); emit(.way(country.goal)) } else { onward() }
        case "ball": step = .free; pos = V3(-1.8, 0, 8.2); goal = SIMD2(-9, 8.3)
        case "five": step = .free; let v = Voice(rawValue: UserDefaults.standard.string(forKey: "who") ?? "gona")!; pos = people[v]!.at + people[v]!.stand * 1.3; five = (v, -1.2)
        case "coop": step = .free; taught = UserDefaults.standard.bool(forKey: "play"); pos = V3(17.0, 0, -24.6); goal = SIMD2(17.4, -28.8)
        case "dogs": step = .free; pos = V3(20, 0, -27)
        default: met.insert(.dad); step = .walk; bring(.mum, V3(0.35, 0, -319.1), -0.1); pos = Self.world(V3(0, 0, s == "road" ? -60 : s == "sheep" ? -155 : -304)); if s == "photo" { pose() }
        }
    }
    #endif
}
