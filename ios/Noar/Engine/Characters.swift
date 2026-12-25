import SceneKit

func joint(_ parent: SCNNode, _ p: V3, _ mesh: String? = nil, mirror: Bool = false) -> SCNNode {
    let n = SCNNode(); n.simdPosition = p
    if let mesh { let g = Kit.node(mesh); if mirror { g.simdScale.x = -1 }; n.addChildNode(g) }
    parent.addChildNode(n); return n
}
/// Eyes that blink and look around
final class Eyes {
    let nodes: [SCNNode]; let size: V3; var next: Float = 2; var lid: Float = 1; var sleepy: Float = 0; var look = SIMD2<Float>(0, 0)
    init(_ head: SCNNode, x: Float, y: Float, z: Float, size: V3, toe: Float = 0.12, mat: SCNMaterial? = nil) {
        self.size = size
        nodes = [-1, 1].map { s in let n = Kit.node("eye", V3(Float(s) * x, y, z), yaw: Float(s) * toe, mat: mat, shadow: false); n.simdScale = size; head.addChildNode(n); return n }
        self.toe = toe
    }
    let toe: Float
    func update(_ dt: Float, _ t: Float) {
        next -= dt; if next < 0 { next = Float.random(in: 1.8...4.5) }
        let blink: Float = next < 0.14 ? 0.08 : 1
        lid = damp(lid, min(blink, 1 - sleepy * 0.45), 40, dt)
        for (i, n) in nodes.enumerated() { n.simdScale = V3(size.x, size.y * lid, size.z); n.simdEulerAngles = V3(-look.y, Float(i * 2 - 1) * toe + look.x, 0) }
    }
}

enum Hat: String, CaseIterable, Codable, Identifiable {
    case none, explorer, pharaoh, falcon, sun
    var id: String { rawValue }
    var model: String? { switch self { case .none: nil; case .explorer: "hat_explorer"; case .pharaoh: "hat_pharaoh"; case .falcon: "hat_falcon"; case .sun: "hat_sun" } }
    var title: String { switch self { case .none: "No hat"; case .explorer: "Explorer"; case .pharaoh: "Pharaoh"; case .falcon: "Horus"; case .sun: "Sun Crown" } }
    var cost: Int { switch self { case .none: 0; case .explorer: 60; case .pharaoh: 200; case .falcon: 400; case .sun: 800 } }
}

final class Noar {
    enum Mood { case idle, wave, run, jump, slide, fly, cheer, stumble, talk, point, hug }
    let root = SCNNode()
    let body: SCNNode, head: SCNNode, armL: SCNNode, armR: SCNNode, foreL: SCNNode, foreR: SCNNode, legL: SCNNode, legR: SCNNode, shinL: SCNNode, shinR: SCNNode, pack: SCNNode
    let eyes: Eyes
    var mood: Mood = .idle
    var speed: Float = 9
    var lean: Float = 0
    var phase: Float = 0
    var moodTime: Float = 0
    private var last: Mood = .idle
    private let hips: Float = 0.6
    private var wings: [SCNNode] = []
    private var hatNode: SCNNode?

    enum Who: String { case noar, kian, mum, dad; var adult: Bool { self == .mum || self == .dad } }
    let who: Who
    init(hat: Hat = .none, who w: Who = .noar) {
        who = w; let w = w.rawValue
        body = joint(root, V3(0, 0.6, 0), w + "_torso")
        head = joint(body, V3(0, 0.485, 0), w + "_head")
        armR = joint(body, V3(-0.205, 0.415, 0), w + "_upperarm"); armL = joint(body, V3(0.205, 0.415, 0), w + "_upperarm")
        foreR = joint(armR, V3(0, -0.175, 0), w + "_forearm", mirror: true); foreL = joint(armL, V3(0, -0.175, 0), w + "_forearm")
        legR = joint(body, V3(-0.088, -0.03, 0), w + "_thigh"); legL = joint(body, V3(0.088, -0.03, 0), w + "_thigh")
        shinR = joint(legR, V3(0, -0.225, 0), w + "_shin", mirror: true); shinL = joint(legL, V3(0, -0.225, 0), w + "_shin")
        pack = joint(body, V3(0, 0.235, -0.145), who.adult ? nil : w + "_pack")
        eyes = Eyes(head, x: 0.093, y: 0.3, z: 0.192, size: V3(0.054, 0.063, 0.052))
        if who.adult { root.simdScale = V3(repeating: 1.4); head.simdScale = V3(repeating: 0.8) }
        if who == .noar { for (i, f) in [("flag_ch", 1.0), ("flag_xk", 1.4), ("flag_al", 1.4)].enumerated() {
            let g = SCNPlane(width: 0.068 * f.1, height: 0.068); g.cornerRadius = 0.006
            g.materials = [Mats.named(f.0) { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = Mats.image(f.0, "png"); m.roughness.contents = NSNumber(value: 0.8); return m }]
            let p = SCNNode(geometry: g); p.simdPosition = V3([-0.095, 0, 0.095][i], -0.09, -0.2); p.simdEulerAngles.y = .pi; if i == 1 { p.simdPosition.y = -0.055 } else { p.simdPosition.y = -0.1 }
            pack.addChildNode(p)
        }; wear(hat) }
    }
    func wear(_ h: Hat) {
        hatNode?.removeFromParentNode(); hatNode = nil
        head.childNodes[0].geometry = Kit.geo(h == .none || h == .sun ? "noar_head" : "noar_head_hat")
        if let m = h.model { hatNode = Kit.node(m); head.addChildNode(hatNode!) }
    }
    func setWings(_ on: Bool) {
        if on, wings.isEmpty {
            for s in [Float(1), -1] { let n = Kit.node("wing", V3(0.06 * s, 0.32, -0.3), mat: { let m = Mats.named("wings") { let k = Mats.sculpt().copy() as! SCNMaterial; k.isDoubleSided = true; return k }; return m }()); n.simdScale = V3(1.35 * s, 1.35, 1.35); body.addChildNode(n); wings.append(n) }
        } else if !on { wings.forEach { $0.removeFromParentNode() }; wings = [] }
    }

    func update(_ dt: Float, _ t: Float) {
        if mood != last { last = mood; moodTime = 0 }
        moodTime += dt
        var aR = V3(0, 0, -0.12), aL = V3(0, 0, 0.12), fR = V3(-0.25, 0, 0), fL = V3(-0.25, 0, 0)
        var lR = V3.zero, lL = V3.zero, sR = V3.zero, sL = V3.zero, b = V3.zero, h = V3.zero, y: Float = 0, rate: Float = 14
        switch mood {
        case .run, .stumble:
            phase += dt * (5.2 + speed * 0.78)
            let s = sin(phase), c = cos(phase)
            lR = V3(-s * 0.95 - 0.12, 0, 0); lL = V3(s * 0.95 - 0.12, 0, 0)
            sR = V3(max(0, c) * 1.55 + 0.12, 0, 0); sL = V3(max(0, -c) * 1.55 + 0.12, 0, 0)
            aR = V3(s * 1.05, 0, -0.16); aL = V3(-s * 1.05, 0, 0.16); fR = V3(-1.55, 0.1, 0); fL = V3(-1.55, -0.1, 0)
            b = V3(0.2, s * 0.13, lean * 0.5); h = V3(-0.12, -s * 0.1, -lean * 0.25); y = abs(c) * 0.075 - 0.035; rate = 30
            if mood == .stumble { let k = max(0, 1 - moodTime * 1.6); b.x += 0.7 * k; aR = lerp(aR, V3(-2.2, 0, -0.9), k); aL = lerp(aL, V3(-2.2, 0, 0.9), k); h.x -= 0.5 * k }
        case .jump:
            lR = V3(-1.25, 0, 0); sR = V3(1.5, 0, 0); lL = V3(0.35, 0, 0); sL = V3(0.9, 0, 0)
            aR = V3(-2.6, 0, -0.5); aL = V3(-1.1, 0, 0.9); fR = V3(-0.4, 0, 0); fL = V3(-0.6, 0, 0); b = V3(0.1, 0, lean * 0.4); h = V3(-0.2, 0, 0)
        case .slide:
            lR = V3(-1.5, 0, -0.12); lL = V3(-1.25, 0, 0.12); sR = V3(0.12, 0, 0); sL = V3(0.7, 0, 0)
            aR = V3(0.9, 0, -0.7); aL = V3(-0.9, 0, 0.8); fR = V3(-0.3, 0, 0); fL = V3(-0.6, 0, 0); b = V3(-0.95, 0, lean * 0.3); h = V3(0.65, 0, 0); y = -0.4; rate = 22
        case .fly:
            b = V3(1.12 + sin(t * 3) * 0.05, 0, lean * 0.8); h = V3(-0.95, 0, 0); aR = V3(-2.7, 0, -0.5); aL = V3(-2.7, 0, 0.5); fR = V3(-0.1, 0, 0); fL = fR
            lR = V3(0.12 + sin(t * 6) * 0.12, 0, 0); lL = V3(0.12 - sin(t * 6) * 0.12, 0, 0); sR = V3(0.3, 0, 0); sL = V3(0.3, 0, 0)
        case .idle, .wave, .talk, .point:
            let br = sin(t * 2.1); b = V3(br * 0.012, sin(t * 0.8) * 0.05, 0); h = V3(sin(t * 1.3) * 0.04, sin(t * 0.63) * 0.16, sin(t * 0.9) * 0.05); y = br * 0.007 - 0.005
            aR = V3(0.05, 0, -0.14 + br * 0.015); aL = V3(0.05, 0, 0.14 - br * 0.015); rate = 9
            if mood == .wave { aR = V3(-0.15, 0, -2.45); fR = V3(-0.25, 0, -0.35 + sin(t * 10) * 0.42); h.z += 0.1 }
            if mood == .talk { aR = V3(-0.55 + sin(t * 3.1) * 0.22, 0, -0.3); fR = V3(-1.15 + sin(t * 4.3) * 0.32, 0, 0); aL = V3(-0.4 + sin(t * 2.4 + 1) * 0.2, 0, 0.3); fL = V3(-1.0 + sin(t * 3.7 + 1) * 0.3, 0, 0); h.x += sin(t * 5) * 0.05 }
            if mood == .point { aR = V3(-1.75, -0.3, -0.35); fR = V3(-0.05, 0, 0); h.y -= 0.25 }
        case .cheer:
            let j = abs(sin(t * 5.5)); y = j * 0.26 - 0.03; aR = V3(0, 0, -2.75 + sin(t * 11) * 0.15); aL = V3(0, 0, 2.75 - sin(t * 11) * 0.15); fR = V3(-0.15, 0, 0); fL = fR
            lR = V3(-0.5 * j, 0, -0.1); lL = V3(-0.2 * j, 0, 0.1); sR = V3(0.8 * j, 0, 0); sL = V3(0.4 * j, 0, 0); h = V3(-0.15, 0, sin(t * 5.5) * 0.1); rate = 20
        case .hug:
            let g = sin(t * 7) * 0.06; aR = V3(-0.6, 0, -0.3); aL = V3(-0.6, 0, 0.3); fR = V3(-1.5, 0, 0); fL = V3(-1.5, 0, 0); b = V3(0, 0, g); h = V3(-0.1, 0, -g * 2); rate = 12
        }
        func set(_ n: SCNNode, _ v: V3) { n.simdEulerAngles = damp(n.simdEulerAngles, v, rate, dt) }
        set(armR, aR); set(armL, aL); set(foreR, fR); set(foreL, fL); set(legR, lR); set(legL, lL); set(shinR, sR); set(shinL, sL); set(body, b); set(head, h)
        body.simdPosition.y = damp(body.simdPosition.y, hips + y, 25, dt)
        pack.simdEulerAngles.x = mood == .run ? sin(phase * 2) * 0.07 : 0
        for (i, w) in wings.enumerated() { let f = sin(t * 9) * 0.45; w.simdEulerAngles = V3(0.1, (i == 0 ? -1 : 1) * (0.25 + f * 0.6), (i == 0 ? 1 : -1) * (0.25 + f)) }
        eyes.look = SIMD2(sin(t * 0.63) * 0.12, 0); eyes.update(dt, t)
    }
}

/// Sleepy mummy. Wobbles, yawns, gives hugs.
final class Mummy {
    enum Mood { case walk, chase, sleep, idle, yawn, hug, dance }
    let root = SCNNode(), body: SCNNode, head: SCNNode, arms: [SCNNode], fores: [SCNNode], legs: [SCNNode], eyes: Eyes
    var mood: Mood = .walk; let seed: Float
    init(lo: Bool = true, seed: Float = 0) {
        self.seed = seed; let x = lo ? "_lo" : ""
        body = joint(root, V3(0, 0.55, 0), "mummy_torso" + x); head = joint(body, V3(0, 0.49, 0), "mummy_head" + x)
        let r = root, b = body
        arms = [-1, 1].map { joint(b, V3(Float($0) * 0.225, 0.42, 0), "mummy_upperarm" + x) }
        fores = [joint(arms[0], V3(0, -0.2, 0), "mummy_forearm" + x, mirror: true), joint(arms[1], V3(0, -0.2, 0), "mummy_forearm" + x)]
        legs = [-1, 1].map { joint(r, V3(Float($0) * 0.1, 0.53, 0), "mummy_leg" + x) }
        eyes = Eyes(head, x: 0.092, y: 0.292, z: 0.185, size: V3(0.062, 0.066, 0.05), mat: Mats.sculpt(hex(0xfff2b0), glow: hex(0x6a5a18)))
        eyes.sleepy = 0.55; root.simdScale = V3(repeating: 1.12)
    }
    func update(_ dt: Float, _ t0: Float) {
        let t = t0 + seed * 1.7; var y: Float = 0
        switch mood {
        case .walk, .chase:
            let f: Float = mood == .chase ? 9 : 4.6, s = sin(t * f)
            legs[0].simdEulerAngles.x = s * 0.55; legs[1].simdEulerAngles.x = -s * 0.55; body.simdEulerAngles = V3(0.08, s * 0.1, cos(t * f) * 0.09); y = abs(cos(t * f)) * 0.04
            for i in 0..<2 { arms[i].simdEulerAngles = V3(-1.42 + sin(t * f + Float(i) * 2) * 0.16, Float(i * 2 - 1) * -0.08, 0); fores[i].simdEulerAngles = V3(-0.15 + sin(t * f * 0.7 + Float(i)) * 0.14, 0, 0) }
            head.simdEulerAngles = V3(0, sin(t * 1.4) * 0.15, sin(t * f * 0.5) * 0.14); eyes.sleepy = 0.4
        case .idle, .yawn:
            let k = mood == .yawn ? max(0, sin(t * 0.9)) : 0
            body.simdEulerAngles = V3(-0.12 * k, 0, sin(t * 1.1) * 0.05); head.simdEulerAngles = V3(-0.35 * k + 0.05, sin(t * 0.7) * 0.2, sin(t * 0.8) * 0.12); eyes.sleepy = 0.7 + k
            arms[0].simdEulerAngles = V3(-0.2 - 2.4 * k, 0, -0.18 - 0.5 * k); arms[1].simdEulerAngles = V3(-0.2 - 1.6 * k, 0, 0.18 + 0.3 * k); fores[0].simdEulerAngles.x = -0.3; fores[1].simdEulerAngles.x = -0.3 - 1.4 * k
            legs.forEach { $0.simdEulerAngles = .zero }
        case .sleep:
            arms[0].simdEulerAngles = V3(-0.9, 0, 0.35); arms[1].simdEulerAngles = V3(-0.9, 0, -0.35); fores[0].simdEulerAngles = V3(-1.7, 0, 0.5); fores[1].simdEulerAngles = V3(-1.7, 0, -0.5)
            head.simdEulerAngles = V3(0.2 + sin(t * 1.2) * 0.05, 0, 0.12); eyes.sleepy = 2.1
        case .hug:
            let g = sin(t * 7) * 0.07; body.simdEulerAngles = V3(0.12, 0, g); eyes.sleepy = 1.4; head.simdEulerAngles = V3(0, 0, 0.25 + g)
            arms[0].simdEulerAngles = V3(-1.3, 0.55, 0); arms[1].simdEulerAngles = V3(-1.3, -0.55, 0); fores[0].simdEulerAngles = V3(-0.5, 0.7, 0); fores[1].simdEulerAngles = V3(-0.5, -0.7, 0)
        case .dance:
            let s = sin(t * 5.5); y = abs(s) * 0.12; body.simdEulerAngles = V3(0, s * 0.3, s * 0.12); head.simdEulerAngles.z = -s * 0.22; eyes.sleepy = 0
            arms[0].simdEulerAngles = V3(-0.5, 0, -1.6 - s * 0.6); arms[1].simdEulerAngles = V3(-0.5, 0, 1.6 - s * 0.6); fores[0].simdEulerAngles.x = -0.7; fores[1].simdEulerAngles.x = -0.7; legs[0].simdEulerAngles.x = s * 0.4; legs[1].simdEulerAngles.x = -s * 0.4
        }
        body.simdPosition.y = 0.55 + y; for l in legs { l.simdPosition.y = 0.53 + y }
        eyes.update(dt, t)
    }
}

final class Cat {
    let root = SCNNode(), body: SCNNode, head: SCNNode, tail: SCNNode, legs: [SCNNode], eyes: Eyes
    var running = false, phase: Float = 0
    init() {
        body = joint(root, V3(0, 0.27, 0), "cat_body"); head = joint(body, V3(0, 0.155, 0.235), "cat_head"); tail = joint(body, V3(0, 0.05, -0.2), "cat_tail")
        legs = [V3(-0.055, -0.045, 0.14), V3(0.055, -0.045, 0.14), V3(-0.055, -0.045, -0.15), V3(0.055, -0.045, -0.15)].map { [body] in joint(body, $0, "cat_leg") }
        eyes = Eyes(head, x: 0.056, y: 0.024, z: 0.092, size: V3(0.03, 0.034, 0.026), toe: 0.25, mat: Mats.sculpt(hex(0xc8f0a0)))
        root.simdScale = V3(repeating: 1.25)
    }
    func update(_ dt: Float, _ t: Float) {
        if running {
            phase += dt * 15; let s = sin(phase)
            for (i, l) in legs.enumerated() { l.simdEulerAngles.x = sin(phase + (i < 2 ? 0 : 2.4) + Float(i % 2) * 0.5) * 0.95 }
            body.simdEulerAngles.x = s * 0.14; body.simdPosition.y = 0.29 + abs(cos(phase)) * 0.07; tail.simdEulerAngles = V3(0.35 + s * 0.2, 0, 0); head.simdEulerAngles.x = -s * 0.1
        } else {
            for l in legs { l.simdEulerAngles.x = 0 }; body.simdEulerAngles.x = 0; body.simdPosition.y = 0.27
            tail.simdEulerAngles = V3(0, sin(t * 1.8) * 0.5, sin(t * 2.3) * 0.18); head.simdEulerAngles = V3(sin(t * 1.1) * 0.08, sin(t * 0.7) * 0.4, sin(t * 0.9) * 0.12)
        }
        eyes.update(dt, t)
    }
}

final class Pharaoh {
    let root = SCNNode(), body: SCNNode, head: SCNNode, arms: [SCNNode], fores: [SCNNode], eyes: Eyes
    var talking = true
    init() {
        body = joint(root, .zero, "pharaoh_body"); head = joint(body, V3(0, 1.03, 0), "pharaoh_head")
        arms = [-1, 1].map { [body] in joint(body, V3(Float($0) * 0.22, 0.925, 0), "pharaoh_arm") }
        fores = arms.enumerated().map { joint($0.element, V3(0, -0.2, 0), "pharaoh_forearm", mirror: $0.offset == 0) }
        eyes = Eyes(head, x: 0.085, y: 0.302, z: 0.172, size: V3(0.047, 0.05, 0.045)); root.simdScale = V3(repeating: 1.18)
    }
    func update(_ dt: Float, _ t: Float) {
        body.simdEulerAngles = V3(0, sin(t * 0.7) * 0.06, sin(t * 0.9) * 0.02); head.simdEulerAngles = V3(sin(t * 1.4) * 0.05, sin(t * 0.6) * 0.18, sin(t * 1.1) * 0.05)
        let k: Float = talking ? 1 : 0
        arms[0].simdEulerAngles = V3(-0.35 - k * (0.5 + sin(t * 2.7) * 0.3), 0, -0.32); fores[0].simdEulerAngles = V3(-0.6 - k * (0.6 + sin(t * 3.6) * 0.3), 0, 0)
        arms[1].simdEulerAngles = V3(-0.3 - k * (0.3 + sin(t * 2.1 + 1) * 0.25), 0, 0.32); fores[1].simdEulerAngles = V3(-0.9, 0, 0); eyes.update(dt, t)
    }
}
