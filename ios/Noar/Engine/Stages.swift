import SceneKit

/// A 3D scene shown behind the interface
protocol Stage: AnyObject { var scene: SCNScene { get }; var camera: SCNNode { get }; func update(_ dt: Float) }
extension RunGame: Stage {}

/// Outdoor set or treasure chamber where the story is told
final class StoryStage: Stage {
    let scene = SCNScene(), camera = makeCamera(fov: 44)
    let light: Lighting, theme: Theme, noar: Noar, cat = Cat(), king: Pharaoh?
    private var mummies: [Mummy] = [], t: Float = 0, eye = V3(0, 2, 6), look = V3(0, 1, 0), first = true, prize: SCNNode?
    /// Set from the interface; applied on the render thread in update(), so nodes are only ever moved from one thread
    var shot: Shot { get { lock.withLock { wanted.0 } } set { lock.withLock { wanted.0 = newValue; changed = true } } }
    var speaker: Voice { get { lock.withLock { wanted.1 } } set { lock.withLock { wanted.1 = newValue; changed = true } } }
    private let lock = NSLock(); private var wanted: (Shot, Voice) = (.wide, .narrator), changed = true, now: Shot = .wide
    /// The wardrobe: what to put on, which part to look at, and how far he is turned round
    enum Focus { case all, top, legs, feet, head }
    private var change: (Fit, Hat)?, zone = Focus.all, spin: Float = 0, spun: Float = 0, pose: Float = 0
    func dress(_ f: Fit, _ h: Hat) { lock.withLock { change = (f, h) } }
    func focus(_ z: Focus) { lock.withLock { zone = z } }
    func turn(_ a: Float) { lock.withLock { spin += a } }
    func face(_ a: Float) { lock.withLock { spin = a } }
    var title = false { didSet { lock.withLock { changed = true } } }
    private var shotTime: Float = 0; let inside: Bool, chapter: Int
    private let family = Family(gap: 0.35), home: Bool; private var noarAt = V3.zero, catAt = V3.zero, party = false, boat: SCNNode?, plane: SCNNode?, clouds: [SCNNode] = []
    // sets for the journey, far enough apart not to see each other
    private static let sea = V3(900, 0, 0), air = V3(0, 0, 1500), alps = V3(-900, 0, 0)

    init(chapter: Int, inside: Bool, hat: Hat, title: Bool = false, design: PyramidDesign? = nil) {
        let th = Theme.all[chapter]; theme = th; home = th.kind == .home; self.inside = inside; self.chapter = chapter; self.title = title
        light = Lighting(scene, th); noar = Noar(hat: hat); king = inside || th.kind == .home ? nil : Pharaoh()
        Mats.setBend(0, 0, 0)
        scene.rootNode.add(camera, noar.root, cat.root)
        scene.rootNode.add(family.root); home ? journey() : (inside ? chamber() : outdoors(design)); noarAt = noar.root.simdPosition; catAt = cat.root.simdPosition; if !home { family.root.simdPosition = inside ? V3(0, 0, 2.6) : V3(-3.5, 0, 1.7) }
        light.set(indoor: inside ? 1 : 0); light.follow(inside ? V3(0, 0, 4) : V3(0, 0, 3), 0)
        light.sun.light!.orthographicScale = 11
        if !inside { light.sun.light!.shadowMapSize = CGSize(width: 3072, height: 3072) }
        mood(); update(0.016)
    }
    /// Down the Nile, over the sea, home to Gurrakoc, and on to Switzerland
    private func journey() {
        let R = scene.rootNode, b = Build()
        // the village
        b.terrain(Village.grass, x0: -110, x1: 110, z0: 26, z1: -130, nx: 90, nz: 70, uv: 5, Village.hill)
        b.quad(Mats.tex("floor_stone", rough: 0.9, tint: hex(0xe8dcc4)), V3(-1.6, 0.0, 14), V3(1.6, 0.0, 14), V3(1.6, 0.02, -9.6), V3(-1.6, 0.02, -9.6), uv: 3.3)
        Village.home(R, .zero, Village.hill); let ridge = Village.mountains(3, height: 58, width: 460); ridge.simdPosition.z = -118; R.add(ridge)
        // the sea
        let s = Self.sea, w = SCNPlane(width: 700, height: 700); w.materials = [Mats.water.copy() as! SCNMaterial]; w.firstMaterial!.normal.contentsTransform = SCNMatrix4MakeScale(60, 60, 1); w.firstMaterial!.shaderModifiers = Mats.water.shaderModifiers
        let wn = SCNNode(geometry: w); wn.simdPosition = s + V3(0, -0.3, -150); wn.simdEulerAngles.x = -.pi / 2; R.add(wn)
        let bt = Kit.node("boat", s, yaw: 1.3, scale: 3.1, mat: World.leaf); boat = bt; R.add(bt)
        b.terrain(Mats.tex("sand", rough: 0.95), x0: s.x - 170, x1: s.x + 60, z0: -60, z1: -150, nx: 60, nz: 24, uv: 7) { x, z in let e = ease((-z - 66) / 26) * ease((s.x + 40 - x) / 60); return -2 + e * (2.8 + noise2(x * 0.05, z * 0.05) * 5) }
        for (i, x) in [Float(-52), -26].enumerated() { let p = Pyramid.make(Theme.all[2], door: false); p.simdScale = V3(repeating: 0.24 - Float(i) * 0.06); p.simdPosition = s + V3(x, 1, -96); R.add(p) }
        for k in 0..<9 { let x = -70 + Float(k) * 9; R.add(Kit.node("palm", s + V3(x, 0.6, -80 - Float(k % 3) * 3), yaw: x, scale: 1.8, mat: World.leaf)) }
        // the sky
        let a = Self.air, pl = Kit.node("plane", a, yaw: 0.85, scale: 1.25); plane = pl; R.add(pl)
        var r = Rand(8); for k in 0..<22 { let c = Kit.node("cloud", a + V3(r.range(-34, 34), k < 9 ? r.range(-6, -3.4) : r.range(-9, 9), r.range(-60, -7)), yaw: r.range(0, 3), scale: r.range(1.2, 3.2), shadow: false); clouds.append(c); R.add(c) }
        let below = Village.mountains(9, height: 30, width: 420); below.simdPosition = a + V3(0, -34, -70); R.add(below)
        // the Alps
        let q = Self.alps; func meadow(_ x: Float, _ z: Float) -> Float { Village.hill(x - q.x, z + 40) * 0.8 }
        b.terrain(Village.grass, x0: q.x - 110, x1: q.x + 110, z0: 26, z1: -110, nx: 70, nz: 50, uv: 5, meadow)
        let hi = Village.mountains(17, height: 66, width: 460, snow: 0.3); hi.simdPosition = q + V3(0, -3, -118); R.add(hi)
        for (i, (x, z, y)) in [(-7.5, -13, 0.4), (8.5, -17, -0.4), (-15, -30, 0.2)].enumerated() { let h = Village.house(i + 1); h.simdPosition = V3(q.x + Float(x), meadow(q.x + Float(x), Float(z)), Float(z)); h.simdEulerAngles.y = Float(y); R.add(h) }
        for (x, z, k) in [(-4.4, -12, 1.3), (4.6, -12, 1.4), (13, -14, 1.7), (-13, -20, 1.7), (2, -30, 2), (-24, -26, 2.2), (22, -30, 2.3), (9, -36, 2.2)] as [(Float, Float, Float)] { R.add(Kit.node("pine", V3(q.x + x, meadow(q.x + x, z), z), yaw: x, scale: k)) }
        let f = Village.flag("flag_ch", V3(q.x + 2.6, 0, -4.5)); R.add(f); R.add(Kit.node("sheep", V3(q.x - 3.4, 0, -4), yaw: 0.7), Kit.node("sheep", V3(q.x - 5, 0, -6.5), yaw: -1.8, scale: 0.9))
        for k in 0..<10 { let x = Float(k) * 1.3 - 6; R.add(Kit.node("flowers", V3(q.x + x, meadow(q.x + x, -2.6), -2.6 - Float(k % 3)), yaw: x, scale: 1.1, mat: World.leaf)) }
        R.add(b.node())
        noar.root.simdPosition = V3(0, 0, 0); cat.root.simdPosition = V3(0.75, 0, 0.6); cat.root.simdEulerAngles.y = -0.3
        for i in 0..<3 { let m = Mummy(lo: false, seed: Float(i) * 1.7); m.mood = .chase; m.root.simdScale = V3(repeating: 0.75); m.root.simdPosition = V3(-1.5 + Float(i) * 0.75, 0, -3 - Float(i % 2) * 0.6); R.add(m.root); mummies.append(m); m.root.isHidden = true }
    }
    /// Put everybody where this page needs them
    private func block() {
        let at: V3 = now == .alps ? Self.alps : (now == .sail ? Self.sea : .zero), group = now == .family || now == .alps || (home && now == .home)
        family.root.isHidden = home ? !(group || now == .sail) : (inside && !group)
        noar.root.simdScale = .one; cat.root.simdScale = V3(repeating: 1.25); noar.root.simdEulerAngles.y = 0
        if now == .sail { // aboard
            noar.root.simdPosition = at + V3(2.5, 0.4, 0.75); cat.root.simdPosition = at + V3(3.75, 0.9, 0.95); family.root.simdPosition = at + V3(2.3, 0.4, 0.45); family.root.simdScale = V3(repeating: 0.85)
        } else if group {
            let o = home ? at + V3(0, 0, -0.2) : family.root.simdPosition; family.root.simdPosition = o; family.root.simdScale = .one; noar.root.simdPosition = o + V3(0.22, 0, 0.42); cat.root.simdPosition = o + V3(-0.42, 0, 1.0)
        } else { noar.root.simdPosition = noarAt; cat.root.simdPosition = catAt }
        if home { mummies.forEach { $0.root.isHidden = now != .duo } }
    }
    private func outdoors(_ d: PyramidDesign?) {
        let w = World(theme, seed: 40 + chapter), b = Build(), sand = Mats.tex("sand", rough: 0.95, tint: theme.sandTint)
        func h(_ x: Float, _ z: Float) -> Float { let r = simd_length(SIMD2(x, z * 0.8)), k = ease((r - 9) / 26) * (1 - 0.9 * ease((14 - abs(x)) / 8)); var v = (noise2(x * 0.05 + 7, z * 0.05 + 3) * 8 - 1.5) * k - 0.04; if theme.river, x > 6 { v = lerp(v, -2, ease((x - 7) / 5) * (1 - ease((x - 26) / 8))) }; return v }
        b.terrain(sand, x0: -100, x1: 100, z0: 26, z1: -190, nx: 90, nz: 100, uv: 7, h)
        b.quad(Mats.tex(theme.floor, rough: 0.8), V3(-2.2, 0.0, -2.5), V3(2.2, 0.0, -2.5), V3(2.2, 0.0, -98), V3(-2.2, 0.0, -98), uv: 3.3)
        scene.rootNode.add(b.node())
        if theme.river { let g = SCNPlane(width: 26, height: 230); g.widthSegmentCount = 4; g.heightSegmentCount = 20; g.materials = [Mats.water]; let n = SCNNode(geometry: g); n.simdPosition = V3(20, -0.8, -80); n.simdEulerAngles.x = -.pi / 2; scene.rootNode.add(n); scene.rootNode.add(Kit.node("boat", V3(13.5, -0.75, -13), yaw: 0.5, scale: 1.9, mat: World.leaf)) }
        var th = theme; if d?.finished == true { th.kind = .custom }
        let p = Pyramid.make(th, door: false, design: d); p.simdPosition = V3(0, 0, -100); p.simdScale = V3(repeating: 0.44); scene.rootNode.add(p)
        let gate = Pyramid.gate(theme); gate.simdPosition = V3(0, 0, -98.5); gate.simdScale = V3(repeating: 0.72); scene.rootNode.add(gate)
        scene.rootNode.add(Kit.card(5.6, 5.4, Mats.flat(theme.inside * 0.5), V3(0, 2.6, -98.4), billboard: false))
        func put(_ m: String, _ x: Float, _ z: Float, _ s: Float, _ yaw: Float = 0, leaf: Bool = false) { scene.rootNode.add(Kit.node(m, V3(x, h(x, z) - 0.03, z), yaw: yaw, scale: s, mat: leaf ? World.leaf : nil)) }
        put("palm", -6.2, -4, 1.15, 1, leaf: true); put("palm", -8.4, -7.5, 1.45, 3, leaf: true); put("palm", 6.4, -9, 1.3, 4, leaf: true); put("palm", 7.8, -12.5, 1.6, 2.2, leaf: true); put("palm", -12, -15, 1.7, 5, leaf: true)
        put("tent", -5.2, -0.6, 1.0, 0.7, leaf: true); put("camel", -8.2, 0.4, 0.95, 1.15); put("crate", -3.5, -1.8, 0.62, 0.4); put("pot", -3.0, -1.0, 0.62); put("chest", -3.9, 0.5, 0.5, 0.9)
        for (x, z, s) in [(4.6, -1.2, 1.3), (5.6, 1.2, 1.5), (4.3, 2.8, 1.0), (-7.4, 3.0, 1.1), (6.0, -4.5, 1.6)] as [(Float, Float, Float)] { put(theme.river ? "flowers" : "bush", x, z, s, x, leaf: true); put("reeds", x + 1.1, z - 0.6, s, z, leaf: true) }
        for (x, z, s) in [(-7, 4, 0.5), (8, -1, 0.4), (-10, -3, 0.9), (3.9, -5.6, 0.5)] as [(Float, Float, Float)] { put("rock", x, z, s, x) }
        if theme.kind == .khafre || theme.kind == .great { put("sphinx", -10.5, -21, 2.1, 0.45) }
        for s in [Float(-1), 1] { put(theme.guardian.replacingOccurrences(of: "_lo", with: ""), 3.7 * s, -13, theme.guardian.hasPrefix("statue") ? 1.1 : 1.35); put("obelisk", 3.6 * s, -22, 1) }
        for k in 0..<3 { let x = -4.4 + Float(k) * 0.9; let pole = Kit.node("gate", V3(-7.2 + Float(k) * 0.75, 0, -2.6)); pole.simdScale = V3(0.3, 0.95, 0.3); _ = x; scene.rootNode.add(pole)
            let f = SCNPlane(width: [0.78, 1.08, 1.08][k], height: 0.78); f.widthSegmentCount = 12; let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = Mats.image(["flag_ch", "flag_xk", "flag_al"][k], "png"); m.isDoubleSided = true; m.roughness.contents = 0.8
            m.shaderModifiers = [.geometry: "float fx = _geometry.position.x + \(f.width / 2); _geometry.position.z += sin(fx * 6.0 - scn_frame.time * 5.0 + \(k).0) * 0.09 * fx;"]; f.materials = [m]
            let n = SCNNode(geometry: f); n.simdPosition = V3(-7.2 + Float(k) * 0.75 + Float(f.width) / 2, 2.35 - Float(k) * 0.02, -2.6); n.simdScale = V3(repeating: 0.62); n.simdPosition.x = -7.2 + Float(k) * 0.75 + Float(f.width) * 0.31; scene.rootNode.add(n) }
        _ = w
        noar.root.simdPosition = V3(-0.55, 0, 0); cat.root.simdPosition = V3(0.42, 0, 0.55); cat.root.simdEulerAngles.y = -0.3
        king!.root.simdPosition = V3(1.55, 0, -0.35); king!.root.simdEulerAngles.y = -0.35; scene.rootNode.add(king!.root)
        if !title, chapter == 0 { let m = Mummy(lo: false); m.mood = .yawn; m.root.simdPosition = V3(-2.6, 0, -2.6); m.root.simdEulerAngles.y = 0.4; scene.rootNode.add(m.root); mummies = [m] }
    }
    private func chamber() {
        let w = World(theme, seed: 9 + chapter), b = Build()
        for i in 0..<3 { let n = w.room(i == 2 ? .vault : .hall, i, frame: i == 2); n.simdPosition.z = 14; scene.rootNode.add(n) }
        b.box(Mats.tex(theme.glyph), V3(-12, 0, -23.5), V3(12, 11, -21.9), uv: 4); b.quad(Mats.tex("gold", rough: 0.3, metal: 0.8), V3(-2.6, 0, -21.8), V3(2.6, 0, -21.8), V3(2.6, 6, -21.8), V3(-2.6, 6, -21.8), uv: 2)
        b.box(Mats.tex(theme.wall), V3(-3, 0, -5.4), V3(3, 0.22, -1.2)); b.box(Mats.tex("gold", rough: 0.3, metal: 0.8), V3(-2.4, 0.22, -4.9), V3(2.4, 0.4, -1.7), uv: 2); scene.rootNode.add(b.node())
        scene.rootNode.add(Kit.node("pedestal", V3(0, 0.4, -3.2)))
        let glow = [hex(0x23b5d3), hex(0xff5a3a), hex(0xffc83a), hex(0xa060f0), hex(0x3f7bff), hex(0x46d07a)][chapter % 6]
        let p = SCNNode(); p.simdPosition = V3(0, 2.15, -3.2); p.add(Kit.node("amulet", mat: chapter == 5 ? nil : Mats.sculpt(lerp(.one, glow, 0.3), glow: glow * 0.05))); p.add(Kit.card(4.6, 4.6, Mats.glow("rays", glow, 0.4), V3(0, 0, -0.2)), Kit.card(3, 3, Mats.glow("p_soft", glow, 0.25), V3(0, 0, -0.1)))
        let sp = SCNParticleSystem(); sp.particleImage = Mats.image("p_spark", "png"); sp.birthRate = 22; sp.particleLifeSpan = 1.6; sp.particleSize = 0.09; sp.particleSizeVariation = 0.07; sp.emitterShape = SCNSphere(radius: 0.8); sp.birthLocation = .volume; sp.particleVelocity = 0.4; sp.blendMode = .additive; sp.isLightingEnabled = false; sp.particleColor = lerp(glow, .one, 0.5).ui; p.addParticleSystem(sp)
        scene.rootNode.add(p); prize = p
        let gl = SCNLight(); gl.type = .omni; gl.color = glow.ui; gl.intensity = 130; gl.attenuationEndDistance = 8; let gn = SCNNode(); gn.light = gl; gn.simdPosition = V3(0, 2.4, -2); scene.rootNode.add(gn)
        for (i, x) in [Float(-2.5), 2.45, -3.5].enumerated() {
            let m = Mummy(lo: false, seed: Float(i) * 2.1); m.mood = [.yawn, .idle, .sleep][i]; m.root.simdPosition = V3(x, 0, [-0.9, -1.1, -2.8][i]); m.root.simdEulerAngles.y = -simd_sign(x) * 0.4; scene.rootNode.add(m.root); mummies.append(m)
            scene.rootNode.add(Kit.node("coffin_base", V3(x * 1.15, 0, -5.6 - Float(i % 2) * 0.4), yaw: -simd_sign(x) * 0.3, scale: 1.25))
        }
        for (x, z) in [(-1.8, -1.0), (1.8, -1.0)] as [(Float, Float)] { scene.rootNode.add(Kit.node("brazier", V3(x * 1.75, 0, z - 3.4)), Kit.fire(V3(x * 1.75, 1.32, z - 3.4), 1.2, hot: theme.fire.0, cool: theme.fire.1)) }
        scene.rootNode.add(Kit.node("chest", V3(1.9, 0, -3.4), yaw: -0.5, scale: 0.8), Kit.node("pot", V3(-1.5, 0.4, -4), scale: 0.7))
        noar.root.simdPosition = V3(0.0, 0, 0.7); cat.root.simdPosition = V3(0.85, 0, 1.0); cat.root.simdEulerAngles.y = -0.4
        light.torches[0].simdPosition = V3(-3.1, 2, -3.4); light.torches[1].simdPosition = V3(3.1, 2, -3.4)
    }
    private func mood() {
        king?.talking = speaker == .king || title
        family.mood(party ? .cheer : (now == .sail ? .idle : .wave), speaker: speaker)
        if party { mummies.forEach { $0.mood = .dance } }
        noar.mood = party ? .cheer : title ? .wave : (speaker == .noar ? (inside && now == .treasure ? .cheer : .talk) : .idle)
    }
    func celebrate() { party = true; shot = home ? .family : (chapter == 5 ? .family : .room) }

    private func frame() -> (V3, V3) {
        let d = shotTime, s = sin(t * 0.25)
        if now == .dress { // he stands in the upper half; the clothes are on the panel below
            let z = lock.withLock { zone }, (y, far): (Float, Float) = [.all: (0.94, 5.1), .top: (1.02, 4.0), .legs: (0.55, 4.0), .feet: (0.2, 2.0), .head: (1.52, 2.6)][z]!
            let l = y - 0.2 * far, o = noar.root.simdPosition; return (o + V3(0, max(0.34, l + 0.5), far), o + V3(0, l, 0))
        }
        if home {
            switch now {
            case .sail: return (Self.sea + V3(3.4 + s * 0.5, 2.5, 12.6 - min(d * 0.1, 0.8)), Self.sea + V3(1.75, 1.7, 0))
            case .fly: return (Self.air + V3(1.5 + s * 1.5, 1.3, 11.5), Self.air + V3(0, -0.7, 0))
            case .alps: return (Self.alps + V3(s * 0.5, 1.8, 10.2 - min(d * 0.05, 0.6)), Self.alps + V3(-0.05, 1.45, 0))
            case .family, .home: return (V3(s * 0.5, 1.8, 10.2 - min(d * 0.05, 0.6)), V3(-0.05, 1.3, 0))
            case .duo: return (V3(0.4 + s * 0.3, 1.5, 5.6), V3(0, 0.95, 0))
            case .cat: return (V3(1.2 + s * 0.15, 0.8, 3.6), V3(0.55, 0.62, 0.4))
            case .noar: return (V3(0.3 + s * 0.2, 1.4, 3.6), V3(0, 0.92, 0))
            default: return (V3(3.2 - d * 0.16, 3.0 + d * 0.05, 14 - d * 0.25), V3(-0.2, 3.2, -8))
            }
        }
        if now == .family { let o = family.root.simdPosition; return (o + V3(s * 0.4, 1.8, 8.7 - min(d * 0.05, 0.5)), o + V3(-0.05, 1.1, 0)) }
        if inside {
            switch now {
            case .treasure: return (V3(0.7 + s * 0.35, 2.25, 2.3 - d * 0.03), V3(0, 1.8, -3.2))
            case .mummies: return (V3(-0.5 + s * 0.3, 1.75, 4.6), V3(-2.35, 1.0, -1.2))
            case .cat: return (V3(0.9 + s * 0.2, 0.75, 3.6), V3(0.45, 0.62, 0.8))
            case .noar, .duo, .king: return (V3(-0.5 + s * 0.2, 1.55, 4.15), V3(0.1, 0.93, 0.5))
            default: return (V3(s * 1.2, 2.7, 8.2 - min(d * 0.12, 1.4)), V3(0, 1.35, -2))
            }
        }
        if title { return (V3(0.5 + s * 0.35, 2.0, 9.4), V3(0.45, 0.72, 0)) }
        switch now {
        case .noar: return (V3(-0.2 + s * 0.2, 1.4, 3.3), V3(-0.5, 0.92, 0))
        case .cat: return chapter == 0 ? (V3(-1.9 + s * 0.2, 1.4, 1.4), V3(-2.6, 0.9, -2.6)) : (V3(0.75 + s * 0.15, 0.7, 3.2), V3(0.2, 0.62, 0.4))
        case .pyramid: return (V3(s * 2.5, 2.2 + d * 0.12, 3.5), V3(-0.5, 8 + d * 0.3, -100))
        case .king: return (V3(1.15 + s * 0.15, 1.65, 3.7), V3(1.5, 1.06, -0.3))
        case .duo: return (V3(0.4 + s * 0.3, 1.5, 5.6), V3(0.4, 1.02, 0))
        default: return (V3(2.4 - d * 0.16, 2.6 + d * 0.05, 11.5 - d * 0.25), V3(-0.4, 3.6, -8))
        }
    }
    func update(_ raw: Float) {
        let dt = min(raw, 0.05); t += dt; shotTime += dt
        let new: Shot? = lock.withLock { if changed { changed = false; return wanted.0 }; return nil }
        if let new { if new != now || first { now = new; shotTime = 0; block() }; mood() }
        let (e, l) = frame()
        if first || shotTime < 0.02 { if first || simd_distance(eye, e) > 1.2 { eye = e; look = l }; first = false }
        eye = damp(eye, e, 2.2, dt); look = damp(look, l, 2.2, dt); camera.simdPosition = eye; camera.aim(look)
        let (wear, a) = lock.withLock { let c = change; change = nil; return (c, spin) }
        if let wear { noar.change(wear.0, wear.1); if now == .dress { pose = 1.3; noar.mood = .proud } }
        if pose > 0 { pose -= dt; if pose <= 0 { mood() } }
        if now == .dress { spun = damp(spun, a, 9, dt); noar.root.simdEulerAngles.y = spun }
        noar.update(dt, t); cat.update(dt, t); king?.update(dt, t); mummies.forEach { $0.update(dt, t) }
        if !family.root.isHidden { family.update(dt, t) }
        if let b = boat { let y = sin(t * 1.4) * 0.09, r = sin(t * 1.1) * 0.035; b.simdPosition.y = y - 0.12; b.simdEulerAngles = V3(r, 1.3, r); if now == .sail { noar.root.simdPosition.y = 0.62 + y; cat.root.simdPosition.y = 1.15 + y; family.root.simdPosition.y = 0.55 + y } }
        if let p = plane { p.simdPosition = Self.air + V3(sin(t * 0.5) * 0.4, sin(t * 0.9) * 0.3, 0); p.simdEulerAngles = V3(-0.06, 0.95, sin(t * 0.7) * 0.07); for c in clouds { c.simdPosition.x -= dt * 5; c.simdPosition.z -= dt * 1.4; if c.simdPosition.x < -40 { c.simdPosition.x += 78; c.simdPosition.z += 22 } } }
        if home { light.follow((now == .sail ? Self.sea : now == .fly ? Self.air : now == .alps ? Self.alps : .zero) + V3(0, 0, 3), t) }
        prize?.childNodes[0].simdEulerAngles.y = sin(t * 0.9) * 0.6; prize?.simdPosition.y = 2.15 + sin(t * 1.6) * 0.08
        if inside { light.follow(V3(0, 0, 4), t) }
    }
}

/// The Nile from above, with a stop at every pyramid
final class MapStage: Stage {
    let scene = SCNScene(), camera = makeCamera(fov: 40)
    private let light: Lighting, boat = SCNNode(), noar: Noar
    private var t: Float = 0, pos: Float, look = V3.zero
    var target: Int
    private var beacons: [SCNNode] = []
    /// Where each stop is along the way: six pyramids up the Nile, then north over the sea to Kosovo and Switzerland
    static func along(_ i: Int) -> Float { i < 6 ? Float(i) : (i == 6 ? -3.7 : -7.4) }
    private let plane = SCNNode(); private var sky: Float = 0
    static func river(_ u: Float) -> V3 { V3(sin(u * 1.25) * 2.6 + sin(u * 0.5 + 1) * 1.4, 0, -u * 11) }
    static func stop(_ i: Int) -> V3 { let r = river(along(i)); return r + V3(i % 2 == 0 ? -4.6 : 4.6, 0.25, -0.5) }

    init(selected: Int, unlocked: Int, hat: Hat) {
        target = selected; pos = Self.along(selected); noar = Noar(hat: hat)
        var th = Theme.all[2]; th.sunDir = V3(-0.6, 0.75, 0.35); light = Lighting(scene, th); Mats.setBend(0, 0, 0)
        light.sun.light!.orthographicScale = 20; scene.fogStartDistance = 30; scene.fogEndDistance = 75
        let b = Build(), sand = Mats.tex("sand", rough: 0.95), green = Mats.named("bank") { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = hex(0x7fae48).ui; m.roughness.contents = NSNumber(value: 0.95); return m }
        func edge(_ x: Float, _ z: Float) -> Float { abs(x - Self.river(-z / 11).x) }
        b.terrain(sand, x0: -46, x1: 46, z0: 24, z1: -92, nx: 150, nz: 184, uv: 5) { x, z in if z > 14 { let c = ease((z - 14.5 - noise2(x * 0.2, 4) * 4) / 4); if c >= 1 { return -1.6 }; let e = edge(x, z); return lerp(-0.9 + 1.05 * ease((e - 1.5) / 0.9), -1.6, c) }; let e = edge(x, z); let near = (0..<6).map { simd_distance(SIMD2(x, z), SIMD2(Self.stop($0).x, Self.stop($0).z)) }.min()!; return -0.9 + 1.05 * ease((e - 1.5) / 0.9) + (noise2(x * 0.16, z * 0.16) * 2.6 - 0.5) * ease((e - 4) / 7) * ease((near - 3.2) / 4) }
        for s in [Float(-1), 1] { for k in 0..<200 { let z0 = 20 - Float(k) * 0.55, z1 = z0 - 0.55, a = Self.river(-z0 / 11).x + s * 2.05, c = Self.river(-z1 / 11).x + s * 2.05, w0 = s * (0.75 + noise2(z0 * 0.5, s) * 0.9), w1 = s * (0.75 + noise2(z1 * 0.5, s) * 0.9)
            s < 0 ? b.quad(green, V3(a + w0, 0.2, z0), V3(a, 0.13, z0), V3(c, 0.13, z1), V3(c + w1, 0.2, z1), uv: 2) : b.quad(green, V3(a, 0.13, z0), V3(a + w0, 0.2, z0), V3(c + w1, 0.2, z1), V3(c, 0.13, z1), uv: 2) } }
        // Europe, on the other side of the sea
        b.terrain(Village.grass, x0: -46, x1: 46, z0: 114, z1: 27, nx: 120, nz: 120, uv: 4) { x, z in let near = [6, 7].map { simd_distance(SIMD2(x, z), SIMD2(Self.stop($0).x, Self.stop($0).z)) }.min()!; let shore = ease((z - 29 - noise2(x * 0.18, 9) * 4) / 3); return -1.5 + shore * 1.72 + (noise2(x * 0.17 + 3, z * 0.17) * 2.4 - 0.5) * ease((z - 33) / 6) * ease((near - 3) / 4) }
        for (i, k) in [(6, Float(0.085)), (7, 0.12)] { let at = Self.stop(i), m = Village.mountains(i == 6 ? 3 : 17, height: 40, width: 260, snow: i == 6 ? 0.55 : 0.36); m.simdScale = V3(k, k, k * 0.9); m.simdPosition = at + V3(0, 0, -2.2); scene.rootNode.add(m)
            let h = i == 6 ? Malsija.house(garage: false) : Village.house(1); h.simdScale = V3(repeating: i == 6 ? 0.29 : 0.34); h.simdPosition = at + V3(0, 0, 1.4); scene.rootNode.add(h)
            for f in (i == 6 ? ["flag_xk", "flag_al"] : ["flag_ch"]).enumerated() { let g = Village.flag(f.element, at + V3(i == 6 ? 1.5 + Float(f.offset) * 1.3 : -1.9, 0, 2)); g.simdScale = V3(repeating: 0.62); scene.rootNode.add(g) }
            for q in 0..<7 { let a = Float(q) * 0.9; scene.rootNode.add(Kit.node("pine", at + V3(cos(a) * 3.2, 0, sin(a) * 2.4 + 0.6), scale: 0.3 + Float(q % 3) * 0.06)) }
            scene.rootNode.enumerateChildNodes { n, _ in if n.parent === scene.rootNode, simd_distance(n.simdPosition, at) < 4.5, n.name == nil { n.enumerateHierarchy { c, _ in c.name = "stop\(i)" } } } }
        scene.rootNode.add(b.node())
        let sea = SCNPlane(width: 92, height: 60); sea.materials = [Mats.water]; let sn = SCNNode(geometry: sea); sn.simdPosition = V3(0, -0.14, 42); sn.simdEulerAngles.x = -.pi / 2; scene.rootNode.add(sn)
        let w = SCNPlane(width: 30, height: 120); w.materials = [Mats.water]; let wn = SCNNode(geometry: w); wn.simdPosition = V3(0, -0.12, -36); wn.simdEulerAngles.x = -.pi / 2; scene.rootNode.add(wn)
        var r = Rand(5)
        for k in 0..<70 { let u = r.range(-1.2, 6.6), s: Float = r.chance(0.5) ? 1 : -1, p = Self.river(u) + V3(s * r.range(2.5, 3.4), 0.12, 0); let near = (0..<6).map { simd_distance(p, Self.stop($0)) }.min()!; if near < 2.6 { continue }; scene.rootNode.add(Kit.node(k % 3 == 0 ? "reeds" : "palm", p, yaw: r.range(0, 6), scale: k % 3 == 0 ? 0.6 : r.range(0.26, 0.42), mat: World.leaf)) }
        for i in 0..<6 {
            var th = Theme.all[i]; if i > unlocked { th.pyramidTex = "wall_lime" }
            let p = Pyramid.make(th, door: false), at = Self.stop(i); p.simdScale = V3(repeating: 0.046); p.simdPosition = at + V3(0, -0.1, 0.8); p.enumerateHierarchy { n, _ in n.castsShadow = true; n.name = "stop\(i)" }
            scene.rootNode.add(p)
            if i == 3 { scene.rootNode.add(Kit.node("sphinx", at + V3(0.9, -0.1, 3.7), yaw: -0.4, scale: 0.5)) }
            if i == 5 { scene.rootNode.add(Kit.node("lion", at + V3(-2.2, -0.1, 1.6), yaw: 0.4, scale: 0.6)) }
            if i <= unlocked { let g = Kit.card(0.9, 7, Mats.glow("shaft", hex(0xffe08a), 0.55), at + V3(0, 3.4, -1.6)); g.constraints = [{ let c = SCNBillboardConstraint(); c.freeAxes = .Y; return c }()]; beacons.append(g); scene.rootNode.add(g) }
        }
        scene.rootNode.add(boat, camera); boat.add(Kit.node("boat", scale: 0.72, mat: World.leaf)); noar.root.simdScale = V3(repeating: 0.55); noar.root.simdPosition = V3(0, 0.02, -0.45); noar.mood = .wave; boat.add(noar.root)
        plane.add(Kit.node("plane", yaw: 0, scale: 0.55)); scene.rootNode.add(plane)
        look = Self.stop(selected); update(0.016)
    }
    func update(_ raw: Float) {
        let dt = min(raw, 0.05); t += dt; let d = Self.along(target) - pos, top = max(1.1, min(2.6, abs(d) * 0.8)); pos += simd_clamp(d * 1.6, -top, top) * dt
        let p = Self.river(pos), n = Self.river(pos + 0.03) - p, moving = abs(d) > 0.05
        boat.simdPosition = p + V3(0, 0.0 + sin(t * 1.7) * 0.035, 0.6); boat.simdEulerAngles = V3(sin(t * 1.3) * 0.03, atan2(n.x, n.z) * 1 + (moving && d < 0 ? .pi : 0), sin(t * 1.1) * 0.05)
        // sail on the river, fly over the sea
        sky = damp(sky, pos < -1.6 ? 1 : 0, 3, dt); let up = moving ? Float(2.3) : 0.75; plane.isHidden = pos > -1.2; boat.isHidden = pos < -1.9
        plane.simdPosition = p + V3(0, damp(plane.simdPosition.y, pos < -1.9 ? up : 0.4, 2, dt), 0.6); plane.simdScale = V3(repeating: 0.3 + 0.7 * sky); if moving || plane.isHidden { plane.simdEulerAngles = V3(0, atan2(n.x, n.z) + (d < 0 ? .pi : 0), sin(t * 1.4) * 0.08) }
        noar.mood = moving ? .point : .wave; noar.update(dt, t)
        let mid = (Self.stop(target) * 0.55 + p * 0.45); look = damp(look, mid, 2.4, dt)
        camera.simdPosition = look + V3(sin(t * 0.2) * 0.6, 15, 18.5); camera.aim(look + V3(0, 0, 2.6)); light.follow(look, t)
        for (i, g) in beacons.enumerated() { g.opacity = CGFloat(i == target ? 0.75 + sin(t * 3) * 0.25 : 0.3) }
    }
    func hit(_ names: [String]) -> Int? { names.compactMap { $0.hasPrefix("stop") ? Int($0.dropFirst(4)) : nil }.first }
}

/// Build your own pyramid, block by block
final class BuilderStage: Stage {
    let scene = SCNScene(), camera = makeCamera(fov: 42)
    private let light: Lighting, noar: Noar, cat = Cat(), king = Pharaoh(), holder = SCNNode(), deco = SCNNode(), ghost = SCNNode()
    private var t: Float = 0, dist: Float = 37, high: Float = 3, spin: Float = 0.5, party: Float = 0, arm = SCNNode()
    private(set) var design: PyramidDesign
    private var slots: [V3], blocks: [SCNNode] = []
    var turn: Float = 0
    var onLand: (() -> Void)?
    private var flying = 0
    private let lock = NSRecursiveLock()

    init(_ d: PyramidDesign, hat: Hat) {
        design = d; slots = PyramidDesign.slots(d.shape); noar = Noar(hat: hat); light = Lighting(scene, Theme.all[0]); Mats.setBend(0, 0, 0)
        light.sun.light!.orthographicScale = 17
        let b = Build(), sand = Mats.tex("sand", rough: 0.95)
        func h(_ x: Float, _ z: Float) -> Float { let r = simd_length(SIMD2(x, z)); var v = (noise2(x * 0.06 + 2, z * 0.06) * 9 - 2) * ease((r - 17) / 22) - 0.05; if x > 12 { v = lerp(v, -2, ease((x - 14) / 4) * (1 - ease((x - 32) / 8))) }; return v }
        b.terrain(sand, x0: -95, x1: 95, z0: 60, z1: -95, nx: 90, nz: 74, uv: 6, h)
        b.box(Mats.tex("floor_stone"), V3(-6.6, -0.3, -6.6), V3(6.6, 0.12, 6.6), uv: 3.3); scene.rootNode.add(b.node())
        let g = SCNPlane(width: 24, height: 170); g.materials = [Mats.water]; let wn = SCNNode(geometry: g); wn.simdPosition = V3(24, -0.8, -10); wn.simdEulerAngles.x = -.pi / 2; scene.rootNode.add(wn, camera, holder, deco, ghost, noar.root, cat.root, king.root)
        func put(_ m: String, _ x: Float, _ z: Float, _ s: Float, _ y: Float = 0, leaf: Bool = false) { scene.rootNode.add(Kit.node(m, V3(x, h(x, z), z), yaw: y, scale: s, mat: leaf ? World.leaf : nil)) }
        for (x, z, s) in [(-14, -12, 1.6), (-17, -8, 1.3), (14, -14, 1.5), (-19, 4, 1.4), (12.5, 13, 1.2), (-12, -20, 1.8)] as [(Float, Float, Float)] { put("palm", x, z, s, x, leaf: true) }
        for (x, z) in [(12.8, 6), (13.4, 2), (13, -5), (13.5, 10)] as [(Float, Float)] { put("reeds", x, z, 1.7, z, leaf: true); put("flowers", x - 0.8, z + 1.2, 1.5, x, leaf: true) }
        // builders' yard with a wooden catapult-ramp
        put("cart", -9.8, 6.5, 1.1, 0.8); put("cart", -11.6, 4.2, 1.1, 0.5); put("crate", -8.6, 9.0, 1.0, 0.3); put("boat", 19, 4, 2.2, 0.2, leaf: true)
        for (i, p) in [V3(-10.5, 0, 9), V3(-11.6, 0, 9.4), V3(-11, 0.95, 9.2), V3(-12.4, 0, 7.6)].enumerated() { scene.rootNode.add(Kit.node("block_a", p, yaw: Float(i) * 0.2)) }
        arm.simdPosition = V3(-8.4, 0, 6.6); let beam = Kit.node("lintel", V3(0, 1.2, 0), scale: 1.25); beam.simdEulerAngles = V3(0, 0, 0.5); arm.add(beam, Kit.node("block_b", V3(0.2, 0, 0), yaw: 1.5, scale: 0.9)); scene.rootNode.add(arm)
        noar.root.simdPosition = V3(-3.9, 0, 10.4); noar.root.simdEulerAngles.y = 0.5; noar.root.simdScale = V3(repeating: 1.35); cat.root.simdPosition = V3(-2.4, 0, 11); cat.root.simdScale = V3(repeating: 1.6); king.root.simdPosition = V3(3.9, 0, 10.4); king.root.simdEulerAngles.y = -0.45; king.root.simdScale = V3(repeating: 1.45)
        let gb = Kit.node("block_low", mat: Mats.named("ghost") { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = hex(0xfff2b0).ui; m.blendMode = .add; m.transparency = 0.4; return m }, shadow: false); ghost.add(gb)
        load(d); light.follow(V3(0, 0, 6), 0); update(0.016)
    }
    private var tall: Float { design.shape == .tall ? 1.18 : 0.86 }
    private func place(_ p: V3) -> V3 { V3(p.x, 0.12 + p.y * tall, p.z) }
    private func block(_ i: Int, _ b: PyramidDesign.Block) -> SCNNode {
        let n = Kit.node("block_white", place(slots[i]), yaw: Float(i % 4) * .pi / 2, mat: b.material); n.simdScale = V3(1, tall, 1); n.name = "block\(i)"; return n
    }
    func load(_ d: PyramidDesign) {
        lock.lock(); defer { lock.unlock() }
        let same = d.shape == design.shape; design = d; if !same { slots = PyramidDesign.slots(d.shape) }
        holder.removeAll(); blocks = []; for (i, b) in d.blocks.enumerated() where i < slots.count { let n = block(i, b); holder.add(n); blocks.append(n) }
        if d.finished { cap(false) }; decorate(); moveGhost()
    }
    private func moveGhost() { let i = design.blocks.count; ghost.isHidden = i >= slots.count; if i < slots.count { ghost.simdPosition = place(slots[i]); ghost.simdScale = V3(1.03, tall * 1.03, 1.03) } }
    private func cap(_ drop: Bool) {
        let n = Kit.node("capstone", V3(0, 0.12 + Float(design.shape.layers.count) * tall + (drop ? 9 : 0), 0), scale: design.shape == .step ? 2 : 1.04); n.name = "cap"; holder.add(n)
        if drop { let m = SCNAction.moveBy(x: 0, y: -9, z: 0, duration: 0.8); m.timingMode = .easeIn; n.runAction(m); party = 5 } else { party = 0 }
    }
    /// Launch the next block. Returns false when the pyramid is complete.
    @discardableResult func add(_ b: PyramidDesign.Block) -> Bool {
        lock.lock(); defer { lock.unlock() }
        let i = design.blocks.count; guard i < slots.count else { return false }
        design.blocks.append(b); let n = block(i, b), to = n.simdPosition, from = V3(-8, 2.4, 6.6), up = to.y + 4.5; holder.add(n); blocks.append(n); moveGhost()
        n.simdPosition = from; let dur = 0.62
        n.runAction(.sequence([.customAction(duration: dur) { n, e in let u = Float(e / dur), v = 1 - u; let mid = (from + to) / 2 + V3(0, up - (from.y + to.y) / 2 + 2, 0); n.simdPosition = from * v * v + mid * 2 * u * v + to * u * u; n.simdEulerAngles.x = (1 - u) * 5 }, .run { [weak self] n in n.simdPosition = to; n.simdEulerAngles.x = 0; self?.landed(to) }, .scale(by: 1.08, duration: 0.05), .scale(by: 1 / 1.08, duration: 0.08)]))
        arm.childNodes[0].runAction(.sequence([.rotateTo(x: 0, y: 0, z: -0.5, duration: 0.1), .rotateTo(x: 0, y: 0, z: 0.5, duration: 0.25)]))
        if design.blocks.count == slots.count { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.cap(true) } }
        return true
    }
    private func landed(_ p: V3) {
        let s = SCNParticleSystem(); s.particleImage = Mats.image("p_smoke", "png"); s.loops = false; s.birthRate = 120; s.emissionDuration = 0.05; s.particleLifeSpan = 0.5; s.particleSize = 0.35; s.particleVelocity = 1.6; s.spreadingAngle = 180; s.particleColor = hex(0xf0d2a0).ui.withAlphaComponent(0.5); s.isLightingEnabled = false
        scene.addParticleSystem(s, transform: SCNMatrix4MakeTranslation(p.x, p.y, p.z)); onLand?()
    }
    func undo() { lock.lock(); defer { lock.unlock() }; guard !blocks.isEmpty else { return }; holder.childNode(withName: "cap", recursively: false)?.removeFromParentNode(); blocks.removeLast().removeFromParentNode(); design.blocks.removeLast(); moveGhost() }
    func paint(_ i: Int, _ b: PyramidDesign.Block) { lock.lock(); defer { lock.unlock() }; guard blocks.indices.contains(i) else { return }; design.blocks[i] = b; blocks[i].geometry = Kit.geo("block_white", b.material) }
    func toggle(_ d: PyramidDesign.Decor) { lock.lock(); defer { lock.unlock() }; if design.decor.contains(d) { design.decor.remove(d) } else { design.decor.insert(d) }; decorate() }
    private func decorate() {
        deco.removeAll()
        func put(_ m: String, _ x: Float, _ z: Float, _ s: Float, _ y: Float = 0, leaf: Bool = false) { deco.add(Kit.node(m, V3(x, 0, z), yaw: y, scale: s, mat: leaf ? World.leaf : nil)) }
        for d in design.decor { switch d {
        case .palms: for (x, z) in [(-8.2, -8.2), (8.2, -8.2), (-8.6, 1.5), (8.6, 0.5)] as [(Float, Float)] { put("palm", x, z, 1.15, x + z, leaf: true) }
        case .sphinx: put("sphinx", 0, 9.4, 0.95)
        case .statues: for s in [Float(-1), 1] { put("statue_king", 2.6 * s, 7.9, 0.95); put("anubis", 5.2 * s, 7.6, 0.95) }
        case .torches: for (x, z) in [(-7, 7), (7, 7), (-7, -7), (7, -7)] as [(Float, Float)] { put("brazier", x, z, 1.1); deco.add(Kit.fire(V3(x, 1.5, z), 1.5)) }
        case .obelisks: for s in [Float(-1), 1] { put("obelisk", 7.6 * s, 4.4, 1.05); put("obelisk", 7.6 * s, -4.4, 1.05) }
        case .flags: for (k, f) in ["flag_ch", "flag_xk", "flag_al"].enumerated() { let x = Float(k - 1) * 1.9, p = Kit.node("gate", V3(x - 0.7, 0, 7.3)); p.simdScale = V3(0.45, 0.9, 0.45); deco.add(p); let g = SCNPlane(width: k == 0 ? 1 : 1.35, height: 1); let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = Mats.image(f, "png"); m.isDoubleSided = true; m.roughness.contents = 0.8; g.materials = [m]; let n = SCNNode(geometry: g); n.simdPosition = V3(x - 0.62 + Float(g.width) / 2, 2.0, 7.3); deco.add(n) }
        case .camels: put("camel", -8.8, 4.5, 0.95, 0.9); put("camel", 9.4, 5.4, 0.95, -0.9)
        case .flowers: for k in 0..<14 { let a = Float(k) / 14 * 2 * .pi; put("flowers", cos(a) * 7.7, sin(a) * 7.7, 1.5, a, leaf: true) }
        } }
    }
    func celebrate() { party = 5 }
    func update(_ raw: Float) {
        let dt = min(raw, 0.05); t += dt; party = max(0, party - dt)
        spin = damp(spin, turn, 5, dt); if party > 0 { turn += dt * 0.7 }
        let layer = design.blocks.count < slots.count ? slots[min(design.blocks.count, slots.count - 1)].y * tall : Float(design.shape.layers.count) * tall; high = damp(high, layer, 1.5, dt)
        let look = V3(0, -2.6 + high * 0.42, 0), a = spin + sin(t * 0.15) * 0.05, D = dist + high * 0.75; camera.simdPosition = look + V3(sin(a) * D, 9.5 + high * 0.3, cos(a) * D); camera.aim(look)
        noar.mood = party > 0 ? .cheer : .point; noar.update(dt, t); cat.update(dt, t); king.talking = party > 0 || Int(t / 5) % 2 == 0; king.update(dt, t); ghost.opacity = CGFloat(0.55 + sin(t * 5) * 0.35)
    }
}
