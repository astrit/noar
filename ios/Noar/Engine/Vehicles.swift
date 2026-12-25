import SceneKit

enum Ride: String, Codable, CaseIterable, Identifiable {
    case foot, skate, bike, car
    var id: String { rawValue }
    var title: String { switch self { case .foot: "On foot"; case .skate: "Skateboard"; case .bike: "Bike"; case .car: "Bucket car" } }
    var perk: String { switch self { case .foot: "Quick feet"; case .skate: "Jumps higher"; case .bike: "The fastest"; case .car: "Smashes crates" } }
    var cost: Int { switch self { case .foot: 0; case .skate: 100; case .bike: 250; case .car: 400 } }
    var speed: Float { switch self { case .foot: 1; case .skate: 1.06; case .bike: 1.15; case .car: 1.04 } }
}

/// The board, bike or bucket under Noar
final class Wheels {
    let root = SCNNode(), kind: Ride
    private var spin: [(SCNNode, Float)] = [], steer: [SCNNode] = [], crank: SCNNode?, body = SCNNode(), turn: Float = 0
    init(_ k: Ride) {
        kind = k; root.add(body)
        func wheel(_ m: String, _ p: V3, _ r: Float, _ on: SCNNode) { let n = Kit.node(m, p); on.add(n); spin.append((n, r)) }
        switch k {
        case .foot: break
        case .skate: body.add(Kit.node("skate_deck")); for z in [Float(-0.31), 0.31] { for x in [Float(-0.115), 0.115] { wheel("skate_wheel", V3(x, 0.056, z), 0.055, body) } }
        case .bike:
            let f = Kit.node("bike_fork", V3(0, 0.71, 0.31)); steer = [f]; let c = Kit.node("bike_crank", V3(0, 0.27, 0.02)); crank = c; body.add(Kit.node("bike_frame"), f, c)
            wheel("bike_wheel", V3(0, 0.27, -0.44), 0.268, body); wheel("bike_wheel", V3(0, -0.44, 0.23), 0.268, f)
        case .car:
            let tilt = SCNNode(), s = Kit.node("bucket_steer"); tilt.simdPosition = V3(0, 0.79, 0.35); tilt.simdEulerAngles.x = 0.95; tilt.add(s); steer = [s]; body.add(Kit.node("bucket_body"), tilt)
            for z in [Float(-0.36), 0.42] { for x in [Float(-0.45), 0.45] { wheel("bucket_wheel", V3(x, 0.165, z), 0.165, root) } }
            let g = SCNPlane(width: 0.42, height: 0.14); g.cornerRadius = 0.02; g.materials = [Self.plate(Logo.text)]; let p = SCNNode(geometry: g); p.simdPosition = V3(0, 0.46, -0.43); p.simdEulerAngles = V3(-0.2, .pi, 0); body.add(p)
        }
    }
    func update(_ speed: Float, _ dt: Float, lean: Float, air: Float, duck: Float) {
        for (n, r) in spin { n.simdEulerAngles.x = (n.simdEulerAngles.x + speed * dt / r).truncatingRemainder(dividingBy: 2 * .pi) }
        if let c = crank { c.simdEulerAngles.x = (c.simdEulerAngles.x + speed * dt * 0.72).truncatingRemainder(dividingBy: 2 * .pi) }
        turn = damp(turn, -lean, 12, dt); let k = min(air, 1)
        switch kind {
        case .foot: break
        case .skate: body.simdEulerAngles = damp(body.simdEulerAngles, V3(-0.3 * k, 0, lean * 0.4), 14, dt)
        case .bike: steer[0].simdEulerAngles.y = turn * 0.8; root.simdEulerAngles = damp(root.simdEulerAngles, V3(0, 0, lean * 0.5), 14, dt)
        case .car: steer[0].simdEulerAngles.y = turn * 2.2; body.simdEulerAngles.z = damp(body.simdEulerAngles.z, -lean * 0.2, 8, dt); body.simdPosition.y = 0.03 * k
        }
    }
    /// A name plate for the back of the bucket and for the Mercedes: the same words as on his shirt
    static func plate(_ t: String) -> SCNMaterial {
        Mats.named("plate " + t) {
            let z = CGSize(width: 512, height: 170), f = UIGraphicsImageRendererFormat(); f.scale = 1
            let img = UIGraphicsImageRenderer(size: z, format: f).image { c in
                UIColor(red: 0.97, green: 0.95, blue: 0.9, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: z)); UIColor(red: 0.11, green: 0.11, blue: 0.13, alpha: 1).setStroke(); let p = UIBezierPath(roundedRect: CGRect(origin: .zero, size: z).insetBy(dx: 9, dy: 9), cornerRadius: 20); p.lineWidth = 9; p.stroke()
                Logo.set(t, in: CGRect(origin: .zero, size: z).insetBy(dx: 34, dy: 24), UIColor(red: 0.11, green: 0.11, blue: 0.13, alpha: 1)) }
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = img; m.roughness.contents = NSNumber(value: 0.4); return m }
    }
}
