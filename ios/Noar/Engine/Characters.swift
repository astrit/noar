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
    case none, straw, explorer, pharaoh, falcon, sun
    static let prize = Hat.straw // cannot be bought: Babi John gives it to a good gardener
    var id: String { rawValue }
    var model: String? { switch self { case .none: nil; case .straw: "hat_straw"; case .explorer: "hat_explorer"; case .pharaoh: "hat_pharaoh"; case .falcon: "hat_falcon"; case .sun: "hat_sun" } }
    var title: String { switch self { case .none: "No hat"; case .straw: "Gardener"; case .explorer: "Explorer"; case .pharaoh: "Pharaoh"; case .falcon: "Horus"; case .sun: "Sun Crown" } }
    var cost: Int { switch self { case .none, .straw: 0; case .explorer: 60; case .pharaoh: 200; case .falcon: 400; case .sun: 800 } }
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

/// Noizy or Tayna, with the name above
final class Dog {
    let root = SCNNode(), tag: SCNNode; private let body: SCNNode, head: SCNNode, tail: SCNNode, legs: [SCNNode], eyes: Eyes
    var speed: Float = 0, happy: Float = 0; private var phase: Float = 0, still: Float = 0, sit: Float = 1
    init(_ name: String) {
        let n = name.lowercased(); body = joint(root, V3(0, 0.46, 0), n + "_body"); head = joint(body, V3(0, 0.285, 0.325), n + "_head"); tail = joint(body, V3(0, 0.06, -0.27), n + "_tail")
        legs = [V3(-0.075, -0.06, 0.16), V3(0.075, -0.06, 0.16), V3(-0.08, -0.06, -0.2), V3(0.08, -0.06, -0.2)].map { [body] in joint(body, $0, n + "_leg") }
        eyes = Eyes(head, x: 0.045, y: 0.058, z: 0.088, size: V3(0.021, 0.024, 0.018), toe: 0.2, mat: Mats.sculpt(hex(0xa8703c)))
        tag = Kit.card(0.78, 0.24, Mats.tag(name), V3(0, 1.12, 0)); tag.renderingOrder = 5; root.addChildNode(tag)
    }
    func update(_ dt: Float, _ t: Float) {
        happy = max(0, happy - dt); let run = speed > 0.5; still = run || happy > 0 ? 0 : still + dt; sit = damp(sit, still > 0.8 ? 1 : 0, 7, dt)
        let wag = sin(t * (happy > 0 ? 22 : 11)) * (happy > 0 ? 0.75 : 0.45)
        if run {
            phase += dt * (7 + speed * 1.5); let s = sin(phase); for (i, l) in legs.enumerated() { l.simdEulerAngles.x = sin(phase + (i < 2 ? 0 : 2.5) + Float(i % 2) * 0.5) * min(0.9, 0.35 + speed * 0.1) }
            body.simdEulerAngles.x = s * 0.1; body.simdPosition.y = 0.47 + abs(cos(phase)) * 0.06; head.simdEulerAngles = V3(-s * 0.08, 0, 0); tail.simdEulerAngles = V3(0.25, wag * 0.6, 0)
        } else { // sits down after a moment: the back goes low, the front legs stay straight
            let hop = happy > 0 ? abs(sin(happy * 9)) * 0.2 : 0
            body.simdEulerAngles.x = -0.45 * sit; body.simdPosition.y = lerp(0.46, 0.365, sit) + hop
            for (i, l) in legs.enumerated() { l.simdEulerAngles.x = (i < 2 ? 0.45 : -0.65) * sit }
            head.simdEulerAngles = V3(0.4 * sit + sin(t * 1.1) * 0.06, sin(t * 0.8) * 0.3, sin(t * 0.6) * 0.16); tail.simdEulerAngles = V3(-0.5 * sit, wag, 0)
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
