import SceneKit

struct RunConfig { var chapter: Int; var endless = false; var design: PyramidDesign? = nil; var pace: Float = 1; var hat: Hat = .none; var tutorial = false; var seed = 7; var ride: Ride = .foot; var teachTurn = false }

/// What the HUD shows
struct HUD: Equatable { var hearts = 3, coins = 0, scrolls = 0, listens = 0, progress: Float = 0, meters = 0, power: Power? = nil, powerLeft: Float = 0, hint: Swipe? = nil, caller: Caller? = nil, turn: Swipe? = nil, gear = 1, cat: Float = 0
    struct Caller: Equatable { var mum: Bool, swipe: Swipe, good: Bool? } }

/// The temple run itself. Everything here runs on SceneKit's render thread.
final class RunGame {
    enum Event { case hud(HUD), sfx(String), say(String, Voice), scroll(Int), toast(String), caught, finished, inside, turned }
    enum State { case intro, running, caught, ending, done }
    let scene = SCNScene(), camera = makeCamera(fov: 64), cfg: RunConfig, theme: Theme, light: Lighting, world: World
    var level: Level
    var emit: (Event) -> Void = { _ in }
    private let hero: Noar, cat = Cat()
    private var chasers: [Mummy] = []
    private var state: State = .intro, clock: Float = 0, stateTime: Float = 0
    private var z: Float = 0, x: Float = 0, y: Float = 0, vy: Float = 0, lane = 1, speed: Float = 0, slide: Float = 0, safe: Float = 0, chase: Float = 4, slow: Float = 1
    private var hud = HUD(), lastHUD = HUD(), power: Power?, powerLeft: Float = 0
    private struct Live { var item: Item, node: SCNNode, mummy: Mummy?, done = false, x: Float }
    private var live: [Live] = [], next = 0, segs: [Int: SCNNode] = [:], nextSeg = 0, rooms: [Int: World.Room] = [:]
    private let entranceSeg: Int, pyramid: SCNNode, backdrop: SCNNode, dust = SCNNode()
    private var call: (z: Float, swipe: Swipe, done: Bool)?, camPos = V3(0, 3.6, 5.5), camLook = V3(0, 1, -6), shake: Float = 0, wasInside = false, endlessChunk = 1
    private let home: Bool, kian = Noar(who: .kian); private var kianZ: Float = 0, kianStep = 0, family: Family?
    private var road = Road(), corner = 0, answered = false, turnLean: Float = 0, turnBody: Float = 0, turning: Road.Corner?, early = false, catCoins = 0, catHop: Float = 0, gift = 0; private let wheels: Wheels?
    private var shield: SCNNode?, fx: [String: SCNParticleSystem] = [:]
    private let inputLock = NSLock(); private var inputs: [Swipe] = []
    var autopilot = false
    let laneW: Float = 1.95

    /// Metres a second. It climbs all the way: gently in a story, and on and on in a free run.
    static func pace(_ c: RunConfig, _ z: Float, _ len: Float) -> Float {
        let up: Float = c.endless ? 1 + 0.95 * (1 - exp(-z / 1500)) : 1 + Float(c.chapter) * 0.035 + 0.34 * min(1, z / len); return 8.8 * c.pace * up * c.ride.speed
    }
    private static func level(_ c: RunConfig, _ home: Bool, seed: Int, length: Float, outdoors: Float, from: Float = 0, hard: Float, last: Road.Corner? = nil) -> Level {
        Level(chapter: c.chapter, seed: seed, length: length, outdoors: outdoors, tutorial: c.tutorial && from == 0, endless: c.endless, from: from, hard: hard, turns: !home, open: !home && c.design == nil && !c.tutorial && (c.chapter > 0 || c.endless), last: last) { pace(c, $0, length) }
    }
    init(_ c: RunConfig) {
        cfg = c; var th = Theme.all[c.chapter % Theme.all.count]
        if c.design != nil { th.kind = .custom }
        theme = th
        home = th.kind == .home; let len: Float = c.endless ? 720 : (home ? 760 : 640 + Float(min(c.chapter, 5)) * 50), out: Float = home ? (c.endless ? 1e6 : len + 400) : (c.endless ? 120 : 216) // the way home never goes indoors
        entranceSeg = Int(out / World.seg)
        level = Self.level(c, home, seed: c.seed * 31 + c.chapter * 7 + 3, length: len, outdoors: out, hard: home ? 0.55 : c.endless ? 0.42 : 0.08 + Float(c.chapter) * 0.13)
        world = World(th, seed: c.seed + c.chapter * 13); road.corners = level.corners; world.road = road; wheels = c.ride == .foot ? nil : Wheels(c.ride); light = Lighting(scene, th); hero = Noar(hat: c.hat)
        if home { pyramid = SCNNode(); let m = Village.mountains(3, height: 62, width: 560); m.simdPosition.z = -150; pyramid.add(m) } else { pyramid = Pyramid.make(th, design: c.design); pyramid.add(Pyramid.gate(th)); Mats.firm(pyramid); road.door = out }
        let bg = SCNPlane(width: 90, height: 60); bg.materials = [{ let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = th.inside.ui; m.isDoubleSided = true; return m }()]; backdrop = SCNNode(geometry: bg); backdrop.castsShadow = false
        scene.rootNode.add(camera, hero.root, cat.root, pyramid, backdrop, dust)
        pyramid.simdPosition.z = home ? 0 : -out
        // Kian waits halfway, somewhere quiet, to cheer his brother on
        var kz = c.endless ? 420 : len * 0.6
        func busy(_ q: Float) -> Bool { level.items.contains { i in switch i.kind { case .listen, .scroll, .power: abs(i.z - q) < 22; default: false } } || level.corners.contains { $0.z - 12 < q && $0.end + 12 > q } }
        for k in 0..<60 { let q = kz + Float(k) * (c.endless ? 3 : 2); if !busy(q) { kz = q; break } }
        kianZ = kz; kian.root.simdPosition = V3(2.62, 0, -kz); kian.root.simdEulerAngles.y = -0.25; kian.mood = .wave; kian.root.isHidden = true; scene.rootNode.add(kian.root)
        if home, !c.endless { let f = Family(gap: 0.3); f.root.simdPosition = V3(0, 0, -len - 13); f.mood(.cheer); f.people[2].root.simdScale = V3(repeating: 1); scene.rootNode.add(f.root); family = f; let h = SCNNode(); Village.home(h, V3(9.5, 0, -len - 14), Village.hill); scene.rootNode.add(h) }
        hero.root.simdEulerAngles.y = .pi; hero.mood = .idle; cat.root.simdEulerAngles.y = .pi; if let w = wheels { hero.root.add(w.root); hero.ride = w.kind }
        for i in 0..<3 { let m = Mummy(seed: Float(i) * 1.3); m.mood = .chase; m.root.simdEulerAngles.y = .pi; scene.rootNode.add(m.root); chasers.append(m) }
        let d = SCNParticleSystem(); d.particleImage = Mats.image("p_soft", "png"); d.birthRate = 26; d.particleLifeSpan = 5; d.particleSize = 0.035; d.particleSizeVariation = 0.03; d.emitterShape = SCNBox(width: 12, height: 6, length: 22, chamferRadius: 0); d.birthLocation = .volume; d.particleVelocity = 0.25; d.particleVelocityVariation = 0.3; d.spreadingAngle = 180
        d.particleColor = lerp(th.sun, .one, 0.3).ui; d.blendMode = .additive; d.isLightingEnabled = false; d.warmupDuration = 4; dust.addParticleSystem(d)
        makeFX(); fillWorld(); spawn(); emitHUD()
    }

    func swipe(_ s: Swipe) { inputLock.lock(); inputs.append(s); inputLock.unlock() }
    func resume() { inputLock.lock(); defer { inputLock.unlock() }; pendingResume = true }
    private var pendingResume = false

    private func makeFX() {
        func burst(_ img: String, _ n: CGFloat, _ size: CGFloat, _ life: CGFloat, _ v: CGFloat, _ c: UIColor, g: Float = 0, add: Bool = true) -> SCNParticleSystem {
            let p = SCNParticleSystem(); p.particleImage = Mats.image(img, "png"); p.loops = false; p.birthRate = n / 0.05; p.emissionDuration = 0.05; p.particleLifeSpan = life; p.particleLifeSpanVariation = life * 0.4; p.particleSize = size; p.particleSizeVariation = size * 0.5
            p.particleVelocity = v; p.particleVelocityVariation = v * 0.5; p.spreadingAngle = 180; p.particleColor = c; p.blendMode = add ? .additive : .alpha; p.isLightingEnabled = false; p.acceleration = SCNVector3(0, g, 0); p.particleAngleVariation = 180
            let fade = CAKeyframeAnimation(); fade.values = [1, 1, 0]; p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]; return p
        }
        fx["coin"] = burst("p_spark", 5, 0.13, 0.32, 1.9, hex(0xd99a2a).ui); fx["power"] = burst("p_spark", 34, 0.2, 0.8, 4.5, hex(0x7fc0d8).ui)
        func dust(_ p: SCNParticleSystem) -> SCNParticleSystem { p.emittingDirection = SCNVector3(0, 0.25, -1); p.spreadingAngle = 38; p.particleVelocity = 9; p.particleVelocityVariation = 3; return p } // flies on ahead with Noar, never into the camera
        fx["smash"] = dust(burst("p_smoke", 18, 0.34, 0.28, 2.2, hex(0xc77a48).ui, g: -2, add: false)); fx["land"] = dust(burst("p_smoke", 9, 0.36, 0.3, 1.6, lerp(theme.fog, hex(0xe0b070), 0.6).ui, add: false)); fx["bump"] = burst("p_spark", 14, 0.28, 0.5, 3.4, hex(0xd8b050).ui)
    }
    private func play(_ n: String, _ p: V3) { let q = road.place(p); scene.addParticleSystem(fx[n]!, transform: SCNMatrix4MakeTranslation(q.x, q.y, q.z)) }
    private func emitHUD() { if hud != lastHUD { lastHUD = hud; emit(.hud(hud)) } }

    // MARK: world streaming
    private func fillWorld() {
        let far = Int((z + (z > level.outdoors - 30 ? 98 : 150)) / World.seg)
        while nextSeg <= far {
            let i = nextSeg, n: SCNNode
            if home { n = world.village(i) } else if i < entranceSeg { n = world.outdoor(i) } else {
                let k = i - entranceSeg, finishSeg = cfg.endless ? Int.max : Int(level.length / World.seg)
                let kind: World.Room = k == 0 || road.distance(i) <= 2 ? .corridor : (i >= finishSeg - 2 ? .vault : pickRoom(k)); rooms[i] = kind
                n = road.corner(i).map { world.bendRoom(i, $0) } ?? world.room(kind, i, frame: k > 0 && rooms[i - 1] != kind)
            }
            segs[i] = n; scene.rootNode.addChildNode(n); nextSeg += 1
        }
        let old = Int((z - 14) / World.seg)
        for (i, n) in segs where i < old { n.removeFromParentNode(); segs[i] = nil }
        if !home, z > level.outdoors + 7, pyramid.parent != nil { pyramid.removeFromParentNode() }
    }
    private func pickRoom(_ k: Int) -> World.Room {
        let order: [[World.Room]] = [[.corridor, .hall, .corridor, .bridge], [.corridor, .bridge, .gallery, .hall], [.corridor, .gallery, .gallery, .hall, .bridge], [.hall, .corridor, .hall, .bridge], [.corridor, .hall, .gallery, .corridor, .bridge], [.hall, .bridge, .corridor, .hall]]
        let o = order[cfg.chapter % order.count]; return o[(k / 3) % o.count]
    }
    private func spawn() {
        while next < level.items.count, level.items[next].z < z + 92 {
            let it = level.items[next]; next += 1
            var lx = Float(it.lane - 1) * laneW; let p = V3(lx, it.y, -it.z); let n = SCNNode(); n.simdPosition = p; var mum: Mummy?
            switch it.kind {
            case .coin: n.add(Kit.node("scarab_lo", V3(0, 0.75, 0))); n.childNodes[0].simdEulerAngles.y = it.z * 0.3
            case .log: n.add(home ? Kit.node("timber", scale: 1.02) : Kit.node("column_fallen_lo", scale: 0.92))
            case .beam: n.add(home ? Kit.node("timber", V3(0, 1.15, 0), scale: 1.04) : Kit.node("lintel_lo", V3(0, 1.12, 0), scale: 0.95)); for s in [Float(-1), 1] { n.add(Kit.node("block_low", V3(s * 0.93, 0, 0), scale: 0.001)) }
                for s in [Float(-1), 1] where Float(it.lane - 1) == s || it.lane == 1 { let g = Kit.node("gate", V3(it.lane == 1 ? s * 0.97 : s * 0.98, 0, 0)); g.simdScale = V3(0.55, 0.42, 0.55); n.add(g) }
            case .statue where home, .coffin where home, .block where home: n.add(Kit.node("hay", yaw: 0.12 * sin(it.z), scale: 1.12)); if it.kind.isBlock { n.add(Kit.node("scarab_lo", V3(0, 1.85, 0.3), scale: 1.2)) }
            case .block: n.add(Kit.node("block_c_lo", yaw: 0.06 * sin(it.z)), Kit.node("scarab_lo", V3(0, 1.15, 0.6), scale: 1.5))
            case .statue: n.add(Kit.node(theme.guardian, yaw: 0, scale: theme.guardian.hasPrefix("statue") ? 0.72 : 0.85)); n.add(Kit.node("block_b", V3(0, -0.4, 0)))
            case .crate: n.add(Kit.node("crate_lo", yaw: 0.1), Kit.node("crate_lo", V3(0.05, 1.0, 0), yaw: -0.18, scale: 0.85))
            case .coffin: n.add(Kit.node("coffin_base_lo", V3(0, 0, -0.05), scale: 1.12), Kit.node("coffin_lid_lo", V3(0, 0, -0.05), scale: 1.12))
            case .pot: n.add(Kit.node("pot_lo", yaw: it.z, scale: 1.05))
            case .mummy: let m = Mummy(seed: it.z.truncatingRemainder(dividingBy: 7)); mum = m; n.add(m.root)
            case .scroll: n.add(Kit.node("scroll_lo", V3(0, 1.1, 0), scale: 1.5), Kit.card(3.2, 3.2, Mats.glow("rays", hex(0xffe08a), 0.7), V3(0, 1.1, -0.2)))
            case let .power(pw): n.add(Kit.node(pw == .magnet ? "eye_horus_lo" : (pw == .shield ? "ankh_lo" : "wing"), V3(pw == .wings ? -0.4 : 0, 1.05, 0), scale: pw == .wings ? 0.9 : 1.15, mat: pw == .wings ? World.leaf : nil), Kit.card(3, 3, Mats.glow("rays", hex(0x7fd8ff), 0.7), V3(0, 1.05, -0.2)))
            case .heart: n.add(Kit.node("heart_lo", V3(0, 1, 0), scale: 0.95), Kit.card(2.4, 2.4, Mats.glow("p_soft", hex(0xff5a6a), 0.6), V3(0, 1, -0.2)))
            case .listen: for s in [Float(-1), 1] { n.add(Kit.node("gate", V3(3.05 * s, 0, 0)), Kit.card(2.6, 2.6, Mats.glow("p_soft", hex(0xffe27a), 0.8), V3(3.05 * s, 2.95, 0))) }; lx = 0
            case .post: break
            }
            scene.rootNode.addChildNode(n); live.append(Live(item: it, node: n, mummy: mum, x: lx))
        }
        live.removeAll { l in if l.item.z < z - 9 { l.node.removeFromParentNode(); return true }; return false }
        if cfg.endless, next >= level.items.count { // keep going for ever
            endlessChunk += 1; let from = level.length
            let more = Self.level(cfg, home, seed: cfg.seed + endlessChunk * 97, length: 600, outdoors: 0, from: from - 10, hard: min(1, 0.42 + Float(endlessChunk) * 0.14), last: road.corners.last); road.corners += more.corners; world.road = road
            level.items += more.items; level.length = from + 600; level.coins += more.coins
        }
    }

    // MARK: per frame
    func update(_ rawDt: Float) {
        let real = min(rawDt, 1 / 20); inputLock.lock(); let ins = inputs; inputs = []; let res = pendingResume; pendingResume = false; inputLock.unlock()
        if res, state == .caught { state = .running; stateTime = 0; hud.hearts = 3; safe = 3.5; chase = 3; hero.mood = .run; for (i, m) in chasers.enumerated() { m.mood = .chase; m.root.simdEulerAngles.y = .pi; _ = i } }
        clock += real; stateTime += real
        // slow motion while a lesson is on screen
        var hint: Swipe?
        if state == .running, let l = live.first(where: { $0.item.hint != nil && !$0.done && $0.item.z > z - 0.5 && $0.item.z < z + 8.5 && !cleared($0.item) }) { hint = l.item.hint }
        // corners
        while corner < road.corners.count, z > road.corners[corner].z + 3.6 { if !answered, state == .running { if power != .wings { crash() }; turning = road.corners[corner] }; corner += 1; answered = false; early = false }
        hud.turn = nil
        if corner < road.corners.count, state == .running { let c = road.corners[corner], d = c.z - z; if early, d < 11, !answered { turn(c) }; if d < max(11, speed * 1.3), !answered, power != .wings { hud.turn = c.right ? .right : .left; if cfg.teachTurn || cfg.tutorial, corner == 0, d < 8 { hint = hud.turn } } }
        slow = damp(slow, hint == nil ? 1 : 0.14, 12, real); hud.hint = hint
        let dt = real * slow
        for s in ins { act(s) }; if autopilot { pilot() }

        let base = Self.pace(cfg, z, level.length)
        if cfg.endless, state == .running { let g = 1 + Int(z / 300); if g > hud.gear { hud.gear = g; emit(.sfx("launch")); emit(.toast("Faster! Speed \(g) ⚡️")) } }
        switch state {
        case .intro: hero.mood = .run; speed = damp(speed, base, 1.6, dt); chase = lerp(2.4, 7, ease(stateTime / 3.2)); if stateTime > 1.2 { state = .running; stateTime = 0 }
        case .running: speed = damp(speed, base * (safe > 1.6 && power != .wings ? 0.8 : 1), 2.2, dt); chase = damp(chase, safe > 0.1 && power == nil ? 3.1 : 9, 1.1, dt)
        case .caught: speed = damp(speed, 0, 9, dt); for l in live where !l.node.isHidden && l.item.z > z - 1 && l.item.z < z + 9 { l.node.isHidden = true }; for i in live.indices where live[i].item.z < z + 9 { live[i].done = true }
        case .ending: speed = damp(speed, base * 0.8, 3, dt); if stateTime > 1.5 { state = .done; emit(.finished) }
        case .done: speed = damp(speed, 2, 2, dt)
        }
        z += speed * dt; safe = max(0, safe - dt); slide = max(0, slide - dt)
        if !cfg.endless, state == .running, z > level.length - 6 { state = .ending; stateTime = 0; hero.mood = .run }
        // hero movement
        let tx = Float(lane - 1) * laneW, ox = x; x = damp(x, tx, 13, dt); let vx = dt > 0 ? (x - ox) / dt : 0; hero.lean = damp(hero.lean, -vx * 0.055, 14, dt)
        if power == .wings { let k = powerLeft < 0.7 ? powerLeft / 0.7 : 1; y = damp(y, 3.1 * k + 0.15 * sin(clock * 3), 5, dt); vy = 0 } else if y > 0 || vy > 0 { vy -= (cfg.ride == .skate ? 24 : 27) * dt * (slide > 0 ? 2.6 : 1); y += vy * dt; if y <= 0 { y = 0; vy = 0; play("land", V3(x, 0.1, -z)) } }
        if state == .running { if power == .wings { hero.mood = .fly } else if y > 0.02 && slide <= 0 { hero.mood = .jump } else if slide > 0 { hero.mood = .slide } else if safe > 1.3 && hero.mood == .stumble { } else { hero.mood = .run } }
        if let w = wheels { if state == .caught { w.root.isHidden = true; hero.ride = .foot } else { w.root.isHidden = false; hero.ride = w.kind; hero.duck = damp(hero.duck, slide > 0 ? 1 : 0, 16, dt); w.update(speed, dt, lean: hero.lean, air: y, duck: hero.duck) } }
        if let c = turning, z > c.end - 3 { turning = nil }
        // he throws himself into the corner at the swipe; without one he keeps heading for the wall
        let lost = corner < road.corners.count && !answered && power != .wings ? road.corners[corner] : nil, off = lost.map { -$0.d * clamp01((z - $0.z) / 3.6) * 0.5 } ?? 0
        turnLean = damp(turnLean, (turning?.d ?? 0) * 0.2, 9, dt); turnBody = damp(turnBody, turning.map { $0.d * 0.42 } ?? off, 11, dt); hero.root.simdEulerAngles = V3(0, .pi - turnBody, turnLean)
        hero.speed = speed; hero.root.simdPosition = V3(x, y, -z); hero.update(dt, clock)
        hero.root.opacity = safe > 0 && power == nil && state == .running && slow > 0.5 ? (sin(clock * 24) > 0 ? 1 : 0.55) : 1
        moveCat(dt)
        for (i, m) in chasers.enumerated() {
            m.root.isHidden = chase > 7.5
            if state == .caught { let a = Float(i - 1) * 1.25 + .pi; let t = V3(x + sin(a) * 0.85, 0, -z + cos(a) * -0.75); m.root.simdPosition = damp(m.root.simdPosition, t, 5, dt); m.mood = .hug; m.root.simdEulerAngles.y = atan2(x - t.x, -z - t.z); m.update(dt, clock) } else if !m.root.isHidden { m.root.simdPosition = V3(x * 0.6 + Float(i - 1) * 1.15, 0, -z + chase + abs(Float(i - 1)) * 0.7); m.update(dt, clock) }
        }
        // power-ups
        if let p = power { powerLeft -= dt; if powerLeft <= 0 { power = nil; hero.setWings(false); shield?.removeFromParentNode(); shield = nil; if p == .wings { safe = max(safe, 1.2) } } else { shield?.simdPosition = road.place(V3(x, y + 0.85, -z)); shield?.simdEulerAngles.y = clock * 2 } }
        hud.power = power; hud.powerLeft = power == nil ? 0 : (powerLeft / power!.time * 20).rounded() / 20
        collide(dt); fillWorld(); spawn()
        // the family along the way
        let kd = kianZ - z; kian.root.isHidden = kd > 80 || kd < -8
        if !kian.root.isHidden { kian.update(dt, clock)
            if kianStep == 0, kd < speed * 2.2, state == .running { kianStep = 1; kian.mood = .cheer; emit(.toast("Kian: Go, Noar, go!")); emit(.say("Go, Noar, go!", .kian)) }
            if kianStep == 1, kd < 0.5 { kianStep = 2; hud.coins += 20; emit(.sfx("listen_ok")); play("coin", V3(1.9, 1.5, -kianZ)); emit(.toast("High five, brother! +20")) } }
        if let f = family, z > level.length - 110 { f.update(dt, clock) }
        if home { pyramid.simdPosition.z = -z }
        // light and air
        let inside = ease((z - level.outdoors + 2) / 13); light.set(indoor: inside); light.follow(road.place(V3(x * 0.4, 0, -z)), clock, yaw: road.heading)
        if inside > 0.5, !wasInside { wasInside = true; emit(.inside) }
        if inside > 0 { let near = world.fires.filter { $0.z < -z + 2 && $0.z > -z - 22 }.sorted { abs($0.z + z + 4) < abs($1.z + z + 4) }; for (i, l) in light.torches.enumerated() where i < near.count { l.simdPosition = damp(l.simdPosition, road.place(near[i] + V3(-0.35 * simd_sign(near[i].x), 0.2, 0)), 9, dt) } }
        backdrop.simdPosition = V3(0, 6, -z - 92); backdrop.isHidden = inside < 0.4; dust.simdPosition = V3(0, 3, -z - 9)
        // the path gently winds and rolls
        let k = clamp01((abs(z - level.outdoors) - 20) / 60), w = z * 0.012
        let bend = SIMD2(home ? sin(w) * 0.00105 * k + sin(w * 0.43 + 1) * 0.0005 * k : 0, (sin(w * 0.7 + 2) * 0.0005 - 0.00018) * k)
        // camera
        shake = max(0, shake - dt * 2.4)
        var cp = V3(x * 0.62, 3.55 + y * 0.45, -z + 5.5 - 1.1 * road.bending(z)), cl = V3(x * 0.72, 1.35 + y * 0.42, -z - 6.5)
        if state == .intro || (state == .running && z < 10) { let q = ease(z / 10); cp = lerp(V3(2.6, 1.7, -z - 3.4), cp, q); cl = lerp(V3(0, 1.1, -z), cl, q) }
        if state == .caught { cp = V3(x + sin(clock * 0.4) * 1.0, 1.9, -z - 5.2); cl = V3(x, 0.35, -z) }
        if state == .ending || state == .done { cp = V3(0, 2.6, -z + 4); if home { cl = V3(0.6, 1.5, -level.length - 13) } }
        let f: Float = state == .caught ? 3.5 : 14; camPos = V3(damp(camPos.x, cp.x, state == .caught ? f : 9, dt), damp(camPos.y, cp.y, min(f, 8), dt), state == .caught ? damp(camPos.z, cp.z, f, dt) : cp.z); camLook = V3(damp(camLook.x, cl.x, 9, dt), damp(camLook.y, cl.y, 8, dt), state == .caught ? damp(camLook.z, cl.z, f, dt) : cl.z)
        road.follow(z, x); Mats.setRoad(road.matrix(bend, z))
        camera.simdPosition = camPos + V3(sin(clock * 61), cos(clock * 53), 0) * shake * 0.16; camera.aim(camLook)
        camera.camera!.fieldOfView = CGFloat(lerp(64, 76, clamp01((speed - 9) / 9)))
        hud.progress = (min(1, z / level.length) * 200).rounded() / 200; hud.meters = Int(z); emitHUD()
    }

    private func act(_ s: Swipe) {
        guard state == .running else { return }
        if let c = call, !c.done, c.swipe == s, c.z > z { call!.done = true }
        if let t = hud.turn, t == s, !answered { turn(road.corners[corner]); return }
        if let c = road.corners[safe: corner], c.z - z < 24, s == (c.right ? .right : .left) { early = true } // a little too soon still counts
        switch s {
        case .left: if lane > 0 { lane -= 1; emit(.sfx("swish")) }
        case .right: if lane < 2 { lane += 1; emit(.sfx("swish")) }
        case .up: if y < 0.25, power != .wings { vy = cfg.ride == .skate ? 10.4 : 9.6; y = max(y, 0.01); slide = 0; emit(.sfx("jump")) }
        case .down: if power != .wings { slide = 0.78; if y > 0.1 { vy = min(vy, -4) }; emit(.sfx("slide")); play("land", V3(x, 0.1, -z)) }
        }
    }
    private func turn(_ c: Road.Corner) { answered = true; turning = c; hud.turn = nil; emit(.sfx("slide")); emit(.turned); play("land", V3(x, 0.1, -z)) }
    private func cleared(_ i: Item) -> Bool { switch i.hint { case .left, .right: lane != i.lane; case .up: y > 0.1; case .down: slide > 0; case nil: true } }

    /// Demo player used for testing and the title-screen attract mode
    private var pilotCool: Float = 0
    private func pilot() {
        pilotCool -= 1 / 60; guard pilotCool <= 0, state == .running else { return }
        if !UserDefaults.standard.bool(forKey: "miss"), let t = hud.turn, let c = road.corners[safe: corner], c.z - z < speed * 0.5 { act(t); pilotCool = 0.1; return }
        func block(_ l: Int) -> Live? { live.first { a in guard !a.done, a.item.z > z - 0.3, a.item.z < z + speed * 0.95 else { return false }; switch a.item.kind { case .log, .beam, .block, .statue, .crate, .coffin, .mummy: return a.item.lane == l; default: return false } } }
        guard let b = block(lane), !hits(b.item.kind) else { return }
        let d = b.item.z - z
        switch b.item.kind {
        case .log: if d < speed * 0.3 { act(.up); pilotCool = 0.4 }
        case .beam: if d < speed * 0.32 { act(.down); pilotCool = 0.4 }
        default: let opts = [lane - 1, lane + 1].filter { (0...2).contains($0) }
            if let o = opts.first(where: { block($0) == nil }) ?? opts.first(where: { if case .log = block($0)?.item.kind { true } else if case .beam = block($0)?.item.kind { true } else { false } }) ?? opts.first { act(o < lane ? .left : .right); pilotCool = 0.22 }
        }
    }

    private func collide(_ dt: Float) {
        for i in live.indices {
            let it = live[i].item, n = live[i].node, d = it.z - z
            if let m = live[i].mummy { if d < 45 { live[i].item.z -= 1.5 * dt; n.simdPosition.z = -live[i].item.z; m.update(dt, clock) } }
            switch it.kind {
            case .coin: n.simdEulerAngles.y += dt * 3.2
                if power == .magnet, d < 13, d > -1, !live[i].done { let p = V3(x, y + 0.2, -z); n.simdPosition = damp(n.simdPosition, p, 9, dt); if simd_distance(n.simdPosition, p) < 0.9 { grab(i) }; continue }
            case .scroll, .power, .heart: n.simdPosition.y = 0.15 * sin(clock * 3); n.childNodes[0].simdEulerAngles.y = sin(clock * 2) * 0.6
            case let .listen(s, mum):
                if !live[i].done, d < speed * 2.5, state == .running, call == nil { call = (it.z, s, false); hud.caller = .init(mum: mum, swipe: s, good: nil); emit(.sfx("radio")); emit(.say("Noar! " + s.call, mum ? .mum : .dad)) }
            default: break
            }
            guard !live[i].done, state == .running || state == .ending else { continue }
            let near = abs(live[i].x - x) < 0.98, hit = abs(d) < 0.62 + speed * dt * 0.5
            switch it.kind {
            case .coin: if near, abs(d) < 0.8, abs(it.y + 0.75 - (y + 0.8)) < 1.25 { grab(i) }
            case let .scroll(k): if abs(d) < 0.8, near || abs(live[i].x - x) < 2.5 { live[i].done = true; n.isHidden = true; hud.scrolls += 1; play("power", V3(live[i].x, 1.1, -it.z)); emit(.sfx("scroll")); emit(.scroll(k)) }
            case let .power(p): if near, abs(d) < 0.8 { live[i].done = true; n.isHidden = true; start(p) }
            case .heart: if near, abs(d) < 0.8 { live[i].done = true; n.isHidden = true; hud.hearts = min(3, hud.hearts + 1); emit(.sfx("power")); play("power", V3(x, 1, -it.z)) }
            case .pot: if near, abs(d) < 0.8, y < 0.9, power != .wings { live[i].done = true; n.removeAll(); n.add(Kit.node("pot_broken", yaw: clock)); play("smash", V3(live[i].x, 0.6, -it.z)); emit(.sfx("smash")); hud.coins += 3; for k in 0..<3 { let c = Kit.node("scarab_lo", V3(Float(k - 1) * 0.35, 0.8, 0), scale: 0.8); n.add(c); c.runAction(.group([.moveBy(x: 0, y: 1.5, z: -3, duration: 0.45), .sequence([.wait(duration: 0.25), .fadeOut(duration: 0.2)])])) } }
            case .listen(_, let mum): if d < -0.3 { live[i].done = true; let ok = call?.done == true || laneOK(it); if ok, safe <= 0 { hud.listens += 1; hud.coins += 10; hud.caller?.good = true; emit(.sfx("listen_ok")); emit(.toast("Good listening! ⭐️ +10")); play("power", V3(x, 1.4 + y, -z - 1)) } else { hud.caller?.good = false }; _ = mum; call = nil; DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { [weak self] in self?.hideCaller = true } }
            case .log: if near, hit { if y < 0.45 { bump(i) } else { live[i].done = true } }
            case .beam: if near, hit { if slide <= 0, y < 1.9 { bump(i) } else { live[i].done = true } }
            case .crate where hits(.crate): if near, hit { live[i].done = true; n.runAction(.group([.moveBy(x: CGFloat.random(in: -4...4), y: 4, z: -9, duration: 0.55), .rotateBy(x: 5, y: 3, z: 2, duration: 0.55), .fadeOut(duration: 0.55)])); play("smash", V3(live[i].x, 0.8, -it.z)); emit(.sfx("smash")); hud.coins += 5; shake = 0.4 }
            case .block, .statue, .crate, .coffin, .mummy: if abs(live[i].x - x) < 0.9, hit, y < 2 { bump(i) }
            case .post: break
            }
        }
        if hideCaller { hideCaller = false; hud.caller = nil }
    }
    private var hideCaller = false
    private func laneOK(_ i: Item) -> Bool { if case let .listen(s, _) = i.kind { return s == .left ? lane == 0 : (s == .right ? lane == 2 : false) }; return false }
    /// The bucket car drives straight through crates
    private func hits(_ k: Item.Kind) -> Bool { if case .crate = k { return cfg.ride == .car }; return false }
    /// The cat looks for gold in the other lanes, and brings a present when her bag is full
    private func moveCat(_ dt: Float) {
        let c = cat.root.simdPosition; var tx = lane == 0 ? x + 1.4 : x - 1.4
        if state == .running, let t = live.first(where: { l in guard !l.done, case .coin = l.item.kind, l.item.y < 0.4 else { return false }; let d = l.item.z - z; return d > 0 && d < speed * 1.4 && abs(l.x - x) > 1.2 && l.item.lane != lane }) { tx = t.x }
        let wall = live.contains { l in switch l.item.kind { case .log, .block, .statue, .crate, .coffin, .mummy, .pot: abs(l.x - c.x) < 1 && abs(l.item.z - z - 0.4) < 1.5 && !l.node.isHidden; default: false } }
        catHop = damp(catHop, wall ? 2.1 : 0, wall ? 20 : 9, dt); let up = power != .wings && y > 0.5 ? y * 0.6 : 0
        cat.running = speed > 1; cat.root.simdPosition = V3(damp(c.x, tx, 9, dt), max(catHop, up), -z + 0.5); cat.root.simdEulerAngles = V3(0, .pi + (c.x - tx) * 0.22, 0); cat.update(dt, clock)
        guard state == .running else { return }
        for i in live.indices where !live[i].done { guard case .coin = live[i].item.kind, live[i].item.y < 1.2, abs(live[i].x - c.x) < 0.85, abs(live[i].item.z - z + 0.3) < 0.9 else { continue }; grab(i); catCoins += 1 }
        hud.cat = min(1, Float(catCoins - gift * 20) / 20)
        if catCoins >= (gift + 1) * 20, power == nil { gift += 1; emit(.sfx("meow")); emit(.say("Miu! The cat has a present for you!", .noar)); start(gift % 2 == 1 ? .magnet : .shield); emit(.toast(gift % 2 == 1 ? "🐱 Miu! A magnet for you!" : "🐱 Miu! A shield for you!")) }
    }
    /// Missed the corner: into the wall, and round it anyway
    private func crash() {
        guard safe <= 0 else { return }
        if power == .shield { emit(.sfx("smash")); shake = 0.6; return }
        hurt(); emit(.toast(road.corners[corner].right ? "Swipe right at the corner!" : "Swipe left at the corner!"))
    }
    private func grab(_ i: Int) { live[i].done = true; live[i].node.isHidden = true; hud.coins += 1; play("coin", live[i].node.simdPosition + V3(0, 0.75, 0)); emit(.sfx("coin")) }
    private func start(_ p: Power) {
        hero.setWings(p == .wings); shield?.removeFromParentNode(); shield = nil; power = p; powerLeft = p.time; emit(.sfx("power")); emit(.toast(p.icon + " " + p.say)); play("power", V3(x, 1.2, -z - 1))
        if p == .shield { let n = SCNNode(); for k in 0..<2 { let c = Kit.card(2.5, 2.5, Mats.glow(k == 0 ? "p_ring" : "p_soft", hex(k == 0 ? 0xffe27a : 0x5ac8ff), k == 0 ? 0.9 : 0.35)); c.renderingOrder = 8; n.add(c) }; shield = n; scene.rootNode.add(n) }
        if p == .wings { // a river of coins in the sky
            let a = z + 9; for k in 0..<26 { let l = 1 + Int((sin(Float(k) * 0.33) * 1.4).rounded()); let it = Item(kind: .coin, z: a + Float(k) * 1.9, lane: l, y: 3.1); let n = SCNNode(); let lx = Float(l - 1) * laneW; n.simdPosition = V3(lx, 3.1, -it.z); n.add(Kit.node("scarab_lo", V3(0, 0.75, 0))); scene.rootNode.add(n); live.append(Live(item: it, node: n, mummy: nil, x: lx)) } }
    }
    private func bump(_ i: Int) {
        live[i].done = true
        if power == .wings { return }
        if power == .shield { play("smash", V3(live[i].x, 0.8, -z - 0.6)); emit(.sfx("smash")); let n = live[i].node; n.runAction(.group([.moveBy(x: CGFloat(live[i].x >= 0 ? 5 : -5), y: 3, z: -5, duration: 0.5), .rotateBy(x: 3, y: 4, z: 2, duration: 0.5), .fadeOut(duration: 0.5)])); return }
        if safe > 0 { return }
        hurt()
        if let m = live[i].mummy { m.root.runAction(.sequence([.group([.moveBy(x: live[i].x > 0 ? 2.4 : -2.4, y: 0, z: 0, duration: 0.4), .rotateBy(x: 0, y: 9, z: 0, duration: 0.4)])])) } else { live[i].node.runAction(.sequence([.rotateBy(x: -0.14, y: 0, z: 0, duration: 0.07), .rotateBy(x: 0.14, y: 0, z: 0, duration: 0.2)])) }
    }
    private func hurt() {
        hud.hearts -= 1; shake = 1; emit(.sfx("bump")); play("bump", V3(x, 1.4, -z - 0.4)); hero.mood = .stumble; hero.moodTime = 0; safe = 2.1; speed *= 0.35; chase = min(chase, 6)
        emit(.sfx("groan"))
        if hud.hearts <= 0 { call = nil; hud.caller = nil; state = .caught; stateTime = 0; hero.mood = .hug; y = 0; slide = 0; power = nil; hero.setWings(false); emit(.caught) }
    }
}

extension Array { subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil } }

#if DEBUG
extension RunGame {
    /// Plays a whole level without drawing it, as fast as possible. Used to check that every chapter can be finished.
    static func simulate(_ c: RunConfig, fps: Float = 60, limit: Float = 240) -> String {
        let g = RunGame(c); g.autopilot = true; var h = HUD(), done = false, hugs = 0, bumps = 0, t: Float = 0, called = 0
        g.emit = { e in switch e { case let .hud(x): h = x; case .finished: done = true; case .caught: hugs += 1; case let .sfx(n): if n == "bump" { bumps += 1 }; case .say: called += 1; default: break } }
        while !done, t < limit { autoreleasepool { g.update(1 / fps); if hugs > 0, h.hearts == 0 { g.resume() } }; t += 1 / fps }
        return "chapter \(c.chapter + 1) \(c.ride) corners=\(g.road.corners.count) cat=\(g.catCoins) gear=\(h.gear) endless=\(c.endless) finished=\(done) time=\(Int(t))s metres=\(h.meters) coins=\(h.coins)/\(g.level.coins) scrolls=\(h.scrolls) listened=\(h.listens)/\(called) bumps=\(bumps) hugs=\(hugs)"
    }
    /// Looks for walls where there should be none: between the camera and Noar, or across a lane ahead of him. Walls are taken as they are drawn, bent round the corners.
    static func clear(_ c: RunConfig, limit: Float = 100) -> String {
        let g = RunGame(c); g.autopilot = true; var t: Float = 0, next: Float = 12, bad: [String] = [], steps = 0; g.emit = { _ in }
        struct Wall { var p: [V3], n: String, firm: Bool }
        var known: [ObjectIdentifier: Wall] = [:]
        while t < limit, g.state != .done { autoreleasepool {
            g.update(1 / 60); t += 1 / 60; guard g.z >= next, g.state == .running else { return }; next = g.z + 2; steps += 1
            var tris: [(V3, V3, V3, String)] = []; let road = g.road, him = V3(g.x, 1 + g.y, -g.z)
            g.scene.rootNode.enumerateHierarchy { n, _ in
                guard let q = n.geometry, q.name == nil, q.firstMaterial?.name?.hasPrefix("person") != true, let v = q.sources(for: .vertex).first, v.dataStride == 48, let e = q.elements.first, let mat = q.firstMaterial else { return }
                let w = known[ObjectIdentifier(n)] ?? { let m = n.simdWorldTransform, k = v.data.withUnsafeBytes { b in (0..<v.vectorCount).map { i -> V3 in let r = m * SIMD4(b.loadUnaligned(fromByteOffset: i * 48, as: Float.self), b.loadUnaligned(fromByteOffset: i * 48 + 4, as: Float.self), b.loadUnaligned(fromByteOffset: i * 48 + 8, as: Float.self), 1); return V3(r.x, r.y, r.z) } }
                    let ix = e.data.withUnsafeBytes { b in (0..<e.primitiveCount * 3).map { e.bytesPerIndex == 2 ? Int(b.loadUnaligned(fromByteOffset: $0 * 2, as: UInt16.self)) : Int(b.loadUnaligned(fromByteOffset: $0 * 4, as: UInt32.self)) } }
                    return Wall(p: ix.map { k[$0] }, n: mat.name ?? "?", firm: mat.name?.hasSuffix(" firm") == true) }(); if !g.home { known[ObjectIdentifier(n)] = w }
                for i in stride(from: 0, to: w.p.count, by: 3) where (w.p[i].z < him.z + 14 && w.p[i].z > him.z - 34) || w.p[i + 1].z > him.z - 34 && w.p[i + 1].z < him.z + 14 || abs(w.p[i].z - w.p[i + 2].z) > 13 { tris.append((road.place(w.p[i], firm: w.firm), road.place(w.p[i + 1], firm: w.firm), road.place(w.p[i + 2], firm: w.firm), w.n)) }
            }
            func hit(_ a: V3, _ b: V3) -> String? { let d = b - a
                for q in tris { let e1 = q.1 - q.0, e2 = q.2 - q.0, n = simd_cross(e1, e2); guard simd_dot(n, d) < -1e-6 else { continue } // only faces that are drawn
                    let h = simd_cross(d, e2), det = simd_dot(e1, h); if abs(det) < 1e-9 { continue }; let s = a - q.0, u = simd_dot(s, h) / det; if u < 0 || u > 1 { continue }
                    let k = simd_cross(s, e1), v = simd_dot(d, k) / det; if v < 0 || u + v > 1 { continue }; let l = simd_dot(e2, k) / det; if l > 0, l < 1 { return q.3 } }; return nil }
            if let n = hit(g.camPos, road.place(him)) { bad.append("\(Int(g.z))m view:\(n)") }
            for lane in [Float(-1), 0, 1] { for k in 0..<12 { let a = g.z + Float(k) * 1.5; if let n = hit(road.place(V3(lane * g.laneW, 1.2, -a)), road.place(V3(lane * g.laneW, 1.2, -a - 1.5))) { bad.append("\(Int(g.z))m ahead \(Int(a)):\(n)"); break } } }
        } }
        return "CLEAR \(c.chapter + 1) \(c.endless ? "free" : "story") to \(Int(g.z))m, \(steps) looks, blocked \(bad.count) \(bad.prefix(4))"
    }
}
#endif
