import SceneKit

/// Tug of war on the lawn of the Malsija house, seen from the side. Familja Malsija always wins: tapping only decides how fast.
final class TugOfWar {
    enum Phase { case ready, pull, won, crowning }
    static let at = V3(17.4, 0, 4.4), gap: Float = 0.6
    /// From the middle of the rope outwards. Noar leads, little Kian holds the end.
    static let malsija: [Voice] = [.noar, .dad, .astrit, .agron, .bekim, .ndreca, .sokol, .zef, .kian], bibaj: [Voice] = [.beni, .burim, .besnik, .kastriot, .blerim, .anton, .teodor, .ferdinand, .uka]
    static let fans: [Voice] = [.lona, .marta, .gona, .mum, .lulja], inked: [Voice] = [.dad, .astrit, .agron, .bekim, .ndreca]
    let root = SCNNode()
    var phase = Phase.ready, crowned = false, tattoos = false
    /// While the teams are presented: who is in front of the camera, or a whole team
    var star: Voice?, team: Bool?, presenting = false
    /// -1 is the Bibaj side, 1 is a Malsija win. It never gets below `floor`, so there is no way to lose.
    private(set) var rope: Float = 0
    private let floor: Float = -0.4
    private let line = SCNNode(), knot = SCNNode(), podium = SCNNode(), rays = SCNNode(), marks: SCNNode; private var paper: [SCNNode] = [], links: [SCNNode] = [], clods: [SCNNode] = []
    private var time: Float = 0, wonFor: Float = 0, effort: Float = 0, slide: Float = 0, pace: Float = 0, heave: Float = 0, crownFor: Float = 0, inkFor: Float = 0

    init() {
        let tan = Mats.solid(hex(0xd8b071), rough: 0.95), dark = Mats.solid(hex(0xa67c42), rough: 0.95), red = Mats.solid(hex(0xd8203a), rough: 0.7), white = Mats.solid(hex(0xf6f1e2), rough: 0.9)
        let core = SCNCylinder(radius: 0.036, height: 0.2), twist = SCNTorus(ringRadius: 0.027, pipeRadius: 0.015); core.materials = [tan]; core.radialSegmentCount = 10; twist.materials = [dark]; twist.ringSegmentCount = 12; twist.pipeSegmentCount = 6
        for _ in 0..<78 { let n = SCNNode(geometry: core); for k in 0..<2 { let r = SCNNode(geometry: twist); r.simdPosition.y = Float(k) * 0.1 - 0.05; r.simdEulerAngles.z = 0.5; r.castsShadow = false; n.addChildNode(r) }; links.append(n); line.addChildNode(n) }
        let band = SCNCylinder(radius: 0.062, height: 0.13); band.materials = [red]; let bn = SCNNode(geometry: band); bn.simdEulerAngles.z = .pi / 2
        let f = SCNPlane(width: 0.3, height: 0.44), cloth = red.copy() as! SCNMaterial; cloth.isDoubleSided = true; f.materials = [cloth]; let fn = SCNNode(geometry: f); fn.simdPosition = V3(0, -0.26, 0.02); knot.add(bn, fn)
        let b = Build(); for (x, m) in [(-1.0, white), (0, red), (1.0, white)] as [(Float, SCNMaterial)] { b.quad(m, V3(x - 0.05, 0.03, 1.3), V3(x + 0.05, 0.03, 1.3), V3(x + 0.05, 0.03, -1.3), V3(x - 0.05, 0.03, -1.3)) }
        marks = b.node(); marks.castsShadow = false
        let st = Build(), stone = Mats.tex("wall_lime"); st.box(stone, V3(-0.42, 0, -0.4), V3(0.42, 0.42, 0.4), uv: 2); st.box(stone, V3(-2.75, 0, -2.4), V3(2.75, 0.45, -1.35), uv: 2); st.box(stone, V3(-2.75, 0, -3.4), V3(2.75, 0.95, -2.4), uv: 2); podium.addChildNode(st.node(shadow: true)); podium.isHidden = true
        rays.addChildNode(Kit.card(7, 7, Mats.glow("rays", hex(0xffd36a), 0.55), .zero)); rays.isHidden = true
        let colours = [0xffc21f, 0xd8203a, 0x27b7ab, 0x2f6fd0, 0xf6f1e2] as [UInt32]
        paper = (0..<90).map { i in let g = SCNPlane(width: 0.09, height: 0.06), m = Mats.solid(hex(colours[i % 5]), rough: 0.6).copy() as! SCNMaterial; m.isDoubleSided = true; g.materials = [m]; let n = SCNNode(geometry: g); n.castsShadow = false; n.isHidden = true; return n }
        clods = (0..<36).map { i in let g = SCNBox(width: 0.05, height: 0.035, length: 0.05, chamferRadius: 0.01); g.materials = [Mats.solid(hex(i % 3 == 0 ? 0x5fae2c : 0x6b4526), rough: 1)]; let n = SCNNode(geometry: g); n.castsShadow = false; n.isHidden = true; return n }
        root.simdPosition = Self.at; root.add(line, knot, marks, podium, rays); (paper + clods).forEach { root.addChildNode($0) }
    }

    func tap() { guard phase == .pull else { return }; rope += 0.034; effort = min(1, effort + 0.4) }

    /// Height of the rope: held at the hip, lower for little Kian, and lying on the grass at both ends
    private func height(_ x: Float, _ t: Float) -> Float {
        let a = abs(x), tense: Float = phase == .pull ? 1 : 0.2; var h: Float = 0.95
        if x > 0 { h = lerp(h, 0.58, ease((x - 4.9) / 0.75)); h = lerp(h, 0.04, ease((x - 6.1) / 0.7)) } else { h = lerp(h, 0.04, ease((a - 6.1) / 0.8)) }
        if phase == .won { h = lerp(h, 0.05, ease(wonFor * 3)) }
        return h + sin(x * 2.6 + t * 19) * 0.012 * tense * (a < 6 ? 1 : 0) - 0.05 * max(0, 1 - a) * (1 - effort)
    }

    func update(_ dt: Float, _ t: Float) {
        effort = max(0, effort - dt * 1.6); let before = slide
        if phase == .pull {
            time += dt
            let push = max(0, sin(time * 1.5 - 0.4)) * 0.11, tired = min(max(time - 6, 0) * 0.03, 0.24) // Bibaj get tired, so waiting wins too
            rope = max(floor, rope + (0.035 - push + tired) * dt); if rope >= 1 { rope = 1; phase = .won }
        } else if phase == .won { wonFor += dt } else if phase == .crowning { crownFor += dt; if tattoos { inkFor += dt } }
        heave = pow(max(0, sin(time * 3.4)), 2)
        slide = damp(slide, phase == .won ? 1.9 : rope * 1.35 + (phase == .pull ? heave * 0.1 : 0), 6, dt); pace = damp(pace, abs(slide - before) / max(dt, 0.001), 8, dt)
        let play = phase == .pull || phase == .won || (phase == .ready && !presenting); line.isHidden = !play; knot.isHidden = !play; marks.isHidden = !play
        if play {
            func p(_ x: Float) -> V3 { V3(x + slide, height(x, t), sin(x * 1.7 + t * 13) * 0.01) }
            for (i, n) in links.enumerated() { let x = (Float(i) - 39) * 0.187, a = p(x), b = p(x + 0.187), d = b - a; n.simdPosition = (a + b) / 2; n.simdOrientation = simd_quatf(from: V3(0, 1, 0), to: simd_normalize(d)) }
            knot.simdPosition = p(0); knot.childNodes[1].simdEulerAngles = V3(sin(t * 7) * 0.12, 0, sin(t * 5) * 0.1 - (slide - before) / max(dt, 0.001) * 0.35)
        }
        podium.isHidden = phase != .crowning; rays.isHidden = !crowned; rays.simdPosition = V3(0, 2.4, -3.7); rays.childNodes[0].simdScale = V3(repeating: 1 + sin(t * 2.5) * 0.07)
        for (i, n) in paper.enumerated() { let k = Float(i); n.isHidden = !(phase == .won || crowned)
            let y = 5 - (t * (0.9 + sin(k) * 0.25) + k * 0.61).truncatingRemainder(dividingBy: 5)
            n.simdPosition = V3(sin(k * 12.9) * (phase == .won ? 5 : 2.6) + sin(t * 2 + k) * 0.2, y, sin(k * 7.7) * 1.8); n.simdEulerAngles = V3(t * 3 + k, t * 2 + k, 0) }
        for (i, n) in clods.enumerated() { let k = Float(i), u = (t * 1.5 + k * 0.377).truncatingRemainder(dividingBy: 1), side: Float = i % 2 == 0 ? 1 : -1; n.isHidden = phase != .pull || (effort + heave < 0.35 && pace < 0.2)
            n.simdPosition = V3(side * (0.7 + (k * 0.71).truncatingRemainder(dividingBy: 5)) + slide - side * u * 0.35, 0.02 + 1.5 * u * (1 - u), sin(k * 5.1) * 0.4 + u * sin(k * 3) * 0.4); n.simdEulerAngles = V3(t * 9 + k, t * 7, 0) }
    }

    /// Everybody's place for this moment
    func place(_ who: [Voice: Noar], _ cat: Cat, _ t: Float) {
        func put(_ v: Voice, _ x: Float, _ y: Float, _ z: Float, _ yaw: Float) { guard let n = who[v] else { return }; n.root.simdPosition = Self.at + V3(x, y, z); n.root.simdEulerAngles = V3(0, yaw, 0); n.grip = nil; n.gaze = nil }
        if phase == .crowning {
            put(.noar, 0, 0.42, 0, 0); put(.kian, 0.85, 0, 0.35, -0.2)
            for (i, v) in [Voice.agron, .astrit, .dad, .bekim, .ndreca].enumerated() { put(v, Float(i) * 0.98 - 1.96, 0.45, -1.85, Float(2 - i) * 0.06) }
            for (i, v) in [Voice.zef, .lona, .marta, .sokol, .gona, .mum, .lulja].enumerated() { put(v, Float(i) * 0.76 - 2.28, 0.95, -2.9, 0) }
            for (i, v) in Self.bibaj.enumerated() { let s: Float = i % 2 == 0 ? -1 : 1, k = Float(i / 2); put(v, s * (1.75 + k * 0.62), 0, 0.15 - k * 0.55, -s * -0.45) }
            cat.root.simdPosition = Self.at + V3(-0.75, 0, 0.75); cat.root.simdEulerAngles.y = 0.2; return
        }
        if presenting { // one long line in front of the house
            for (v, x) in Self.spots { put(v, x, 0, 0, 0); if star != nil, star != v, let sx = Self.spots.first(where: { $0.0 == star })?.1 { who[v]?.gaze = SIMD2(abs(x - sx) < 3 ? (x < sx ? 0.35 : -0.35) : 0, 0) } }
        } else {
            for (list, s) in [(Self.malsija, Float(1)), (Self.bibaj, -1)] { for (i, v) in list.enumerated() {
                guard let n = who[v] else { continue }; let k = Float(i), off: Float = (i % 2 == 0 ? 0.2 : -0.2) * (v == .kian ? 0.6 : 1), x = s * (1.12 + k * Self.gap), size = n.bones.neck / 1.5
                let fallen = phase == .won && s < 0
                put(v, x + slide + (fallen ? 0.12 * sin(k * 4) : 0), 0, off * (fallen ? 1.7 : 1), -s * .pi / 2 + (fallen ? 0.5 + 0.5 * sin(k * 3) : 0))
                n.strain = min(1, s > 0 ? 0.25 + effort * 0.65 + heave * 0.25 : 0.4 + pow(max(0, sin(time * 3.4 + 2.4)), 2) * 0.5 + max(0, rope) * 0.2); n.pace = pace
                if phase != .won { func hand(_ d: Float) -> V3 { let gx = x - s * d * size; return V3(-s * off, height(gx, t), d * size) }; n.grip = (hand(0.16), hand(0.4)) }
            } }
        }
        for (i, v) in Self.fans.enumerated() { put(v, Float(i) * 1.05 - (presenting ? 2.1 : 1.6), 0, presenting ? -2.4 : -2.1 - Float(i % 2) * 0.35, 0) }
        cat.root.simdPosition = Self.at + V3(0.4 + slide * 0.7, 0, presenting ? 1.0 : 1.35); cat.root.simdEulerAngles.y = 0.3
    }
    /// The order in which the players are presented, and where they stand
    static let line: [Voice] = [.burim, .beni, .besnik, .blerim, .teodor, .ferdinand, .anton, .kastriot, .uka, .zef, .sokol, .ndreca, .agron, .bekim, .dad, .astrit, .kian, .noar]
    private static let spots: [(Voice, Float)] = line.enumerated().map { ($1, Float($0) * 0.94 - 8.2 + ($0 > 8 ? 0.6 : 0)) }

    func mood(_ v: Voice) -> Noar.Mood {
        let away = Self.bibaj.contains(v), fan = Self.fans.contains(v)
        if phase == .crowning {
            if tattoos { return Self.inked.contains(v) || v == .noar ? .flex : v == .kian ? .cheer : away ? .clap : .clap }
            return v == .noar ? (crowned ? .wave : .idle) : crowned ? (away || [.zef, .sokol, .marta, .lona].contains(v) ? .clap : .cheer) : .idle
        }
        if presenting {
            if v == star { return Self.inked.contains(v) ? .flex : v == .noar || v == .kian ? .cheer : v == .sokol || v == .uka || v == .teodor || v == .zef ? .proud : v == .beni || v == .ferdinand || v == .blerim ? .wave : v == .anton || v == .kastriot ? .flex : .proud }
            if let team, star == nil { return away != team ? .cheer : .idle }; return fan ? .clap : .idle
        }
        if fan { return phase == .ready ? .idle : phase == .won || v == .gona || v == .lulja || v == .mum ? .cheer : .clap }
        return phase == .won ? (away ? .sit : Self.inked.contains(v) && wonFor > 1.2 ? .flex : .cheer) : .pull
    }

    /// The camera always stays on the garden side of the rope, so we see both teams from the side
    func view(_ t: Float, _ aspect: Float) -> (V3, V3, Float) {
        let c = Self.at, wide = max(1, 0.62 / max(aspect, 0.3)) // portrait screens stand further back
        if phase == .crowning {
            if tattoos { let u = ease(inkFor / 2.2); return (c + lerp(V3(0, 2.3, 7.4), V3(sin(inkFor * 0.5) * 0.5, 1.95, 5.3), u), c + lerp(V3(0, 0.5, -0.6), V3(0, 0.85, -1.2), u), 3) }
            let u = ease(crownFor / 3); return (c + V3(sin(t * 0.3) * 0.35, 2.7 - u * 0.2, 9.4 - u * 1.2), c + V3(0, 0.35, -0.6), 5)
        }
        if presenting {
            if let s = star, let x = Self.spots.first(where: { $0.0 == s })?.1 { let small: Float = s == .kian ? 0.62 : s == .noar ? 0.8 : 1; return (c + V3(x + 0.55, 1.35 * small + 0.12, 3.5 * (0.35 + 0.65 * small)), c + V3(x - 0.02, 0.62 * small, 0), 4.2) }
            let x: Float = team == true ? 4.7 : -4.5; return (c + V3(x + sin(t * 0.5) * 0.7, 1.9, 9.2), c + V3(x, 0.45, 0), 3)
        }
        if phase == .won { return (c + V3(slide * 0.5 + 0.4 + sin(wonFor * 0.9) * 1.2, 1.7 + wonFor * 0.25, 7.6 * wide - wonFor * 0.5), c + V3(slide * 0.5 + 0.4, 0.4, 0), 3.5) }
        if phase == .ready { return (c + V3(sin(t * 0.35) * 1.6, 2.0, 8.6 * wide), c + V3(0, 0.35, 0), 3) }
        // the match: from the knot, along one team, close to Noar, along the other team, and back
        let shots: [(Float, V3, V3)] = [
            (2.4, V3(slide * 0.7, 1.9, 8.0 * wide), V3(slide * 0.7, 0.3, 0)),
            (2.0, V3(1.5 + slide, 1.15, 3.9), V3(0.95 + slide, 0.55, 0)),
            (2.6, V3(5.2 + slide, 1.5, 5.4), V3(3.7 + slide, 0.35, 0)),
            (2.2, V3(slide * 0.7, 1.4, 7.0 * wide), V3(slide * 0.7, 0.3, 0)),
            (2.4, V3(-5.0 + slide, 1.5, 5.4), V3(-3.5 + slide, 0.35, 0))]
        var u = time.truncatingRemainder(dividingBy: shots.reduce(0) { $0 + $1.0 }), k = 0; while u > shots[k].0, k < shots.count - 1 { u -= shots[k].0; k += 1 }
        let close = rope > 0.8 ? shots[0] : shots[k], q = effort * 0.035 + heave * 0.02
        return (c + close.1 + V3(sin(t * 31) * q, sin(t * 37) * q, -heave * 0.12), c + close.2 + V3(0, cos(t * 29) * q * 0.6, 0), 3.6)
    }
}
