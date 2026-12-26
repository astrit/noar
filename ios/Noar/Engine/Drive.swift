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
    /// Out of the yard and on the road
    var out: Bool { pos.z > 16 || pos.x < -300 }
    var ahead: V3 { V3(sin(yaw), 0, cos(yaw)) }
    /// A point of the car in the world
    func at(_ p: V3) -> V3 { pos + V3(p.x * cos(yaw) + p.z * sin(yaw), p.y, p.z * cos(yaw) - p.x * sin(yaw)) }
    func distance(_ p: V3) -> Float { let f = ahead, d = p - pos, s = min(max(simd_dot(d, f), -2.2), 2.2), q = d - f * s; return simd_length(SIMD2(q.x, q.z)) }
    /// How he drives: `steer` -1 left ... 1 right, gas and brake 0...1, and the hand brake to slide
    struct Pedals { var steer: Float = 0, gas: Float = 0, brake: Float = 0, slide = false }
    static let top: Float = 28
    private(set) var vel = V3.zero, slip: Float = 0, rev: Float = 0; var grass = false
    private var grip: Float = 9, tilt = SIMD2<Float>.zero, heave: Float = 0
    /// Moves the car for a moment and returns how hard it hit something. `lane` is the way the road goes, so that it does not have to be steered all the time.
    func drive(_ c: Pedals, _ dt: Float, lane: V3?, _ keep: (V3) -> V3, _ ground: (V3) -> Float) -> Float {
        let old = speed, hold: Float = grass ? 0.6 : 1; var f = ahead, vf = simd_dot(vel, f)
        // engine, brakes, and what slows a car down by itself
        if c.gas > 0 { vf += c.gas * (vf < 0 ? 11 : 6.8 * hold * max(0, 1 - pow(max(vf, 0) / Self.top, 1.6))) * dt }
        if c.brake > 0 { if vf > 0.4 { vf = max(0, vf - 13 * hold * c.brake * dt) } else { vf = max(-6.5, vf - 4.5 * c.brake * dt) } }
        if c.slide { vf -= vf * 0.55 * dt }; if c.gas == 0, c.brake == 0 { let d = (1.3 + abs(vf) * 0.07) * dt; vf = abs(vf) < d ? 0 : vf - (vf < 0 ? -d : d) }
        if grass, abs(vf) > 9 { vf -= (vf - (vf < 0 ? -9 : 9)) * 1.1 * dt }
        // steering: a lot when slow, little when fast, never more than the tyres can hold
        let v = abs(vf), most = lerp(0.6, 0.075, ease(v / 25)); steer = damp(steer, -c.steer * most, abs(c.steer) > 0.02 ? 7 : 11, dt)
        var turn = vf / 2.84 * tan(steer); let limit = (c.slide ? 15 : 9.5) * hold / max(v, 3); if c.slide, v > 5 { turn *= 2.1 }; turn = min(max(turn, -limit), limit)
        if let l = lane, abs(c.steer) < 0.12, v > 3, !c.slide { let d = simd_dot(l, f) < 0 ? -l : l, a = remainder(atan2(d.x, d.z) - yaw, 2 * .pi); if abs(a) < 0.6 { turn += a * 2.2 * (vf > 0 ? 1 : 0) } }
        yaw += turn * dt; f = ahead
        // the tyres pull the car round; with the hand brake on it keeps sliding the way it was going
        let side = V3(f.z, 0, -f.x), was = V3(sin(yaw - turn * dt), 0, cos(yaw - turn * dt)); var w = was * vf + (vel - was * simd_dot(vel, was)); let all = simd_length(w)
        grip = c.slide && v > 5 ? 1.3 : min(9 * hold, grip + 7 * dt); var vl = simd_dot(w, side); vl *= exp(-grip * dt); var go = simd_dot(w, f); let n = (go * go + vl * vl).squareRoot(); if n > 0.5, !c.slide { go *= lerp(1, all / n, 0.8) }
        w = f * go + side * vl; vel = w; slip = abs(vl); pos += vel * dt
        // both ends of the car stay out of walls: whatever pushes one end back also turns the car
        let a = at(V3(0, 0, 1.3)), b = at(V3(0, 0, -1.3)), a1 = keep(a), b1 = keep(b); var push = (a1 + b1 - a - b) / 2; push.y = 0; var hit: Float = 0
        if simd_length(a1 - a) + simd_length(b1 - b) > 0.0001 { let d = a1 - b1; pos.x += push.x; pos.z += push.z; yaw = atan2(d.x, d.z); let l = simd_length(push); if l > 0.00001 { let q = push / l, k = simd_dot(vel, q); if k < 0 { hit = -k; vel -= q * k * 1.3; vel *= 0.97 } } }
        speed = simd_dot(vel, ahead); sit(dt, ground, (speed - old) / max(dt, 0.001))
        // four gears, for the sound
        let g: [Float] = [0, 7, 13, 20, 31], i = min(3, g.lastIndex { $0 <= abs(speed) } ?? 0), r = (abs(speed) - g[i]) / (g[i + 1] - g[i]); rev = damp(rev, min(1, (i == 0 ? r : 0.35 + r * 0.65) + c.gas * 0.12), 9, dt)
        return hit
    }
    /// Somebody else pushes it
    func shove(_ p: V3, _ v: V3) { pos += p; vel += v; speed = simd_dot(vel, ahead) }
    /// Puts it somewhere, standing still
    func put(_ p: V3, _ a: Float) { pos = p; yaw = a; vel = .zero; speed = 0; steer = 0; slip = 0; place() }
    /// Follows a line by itself, for parking
    func follow(_ p: V3, _ dt: Float, _ v: Float, _ ground: (V3) -> Float) {
        let d = V3(p.x - pos.x, 0, p.z - pos.z), old = speed, was = yaw; if simd_length(d) > 0.001 { yaw += remainder(atan2(d.x, d.z) - yaw, 2 * .pi) * (1 - exp(-7 * dt)) }
        pos.x = p.x; pos.z = p.z; vel = ahead * v; speed = v; slip = 0; steer = damp(steer, min(max((yaw - was) / max(dt, 0.001) * 2.84 / max(v, 2), -0.5), 0.5), 8, dt); rev = damp(rev, 0.15 + v * 0.03, 5, dt); sit(dt, ground, (v - old) / max(dt, 0.001))
    }
    func stop(_ dt: Float, _ ground: (V3) -> Float) { vel *= exp(-5 * dt); if simd_length(vel) < 0.05 { vel = .zero }; let old = speed; speed = simd_dot(vel, ahead); steer = damp(steer, 0, 6, dt); slip = 0; pos += vel * dt; sit(dt, ground, (speed - old) / max(dt, 0.001)) }
    /// The body leans, dips and follows the ground under the four wheels
    private func sit(_ dt: Float, _ ground: (V3) -> Float, _ push: Float) {
        let a = ground(at(V3(0.75, 0, 1.4))), b = ground(at(V3(-0.75, 0, 1.4))), c = ground(at(V3(0.75, 0, -1.4))), d = ground(at(V3(-0.75, 0, -1.4))), y = (a + b + c + d) / 4; heave = pos.y; pos.y = abs(y - pos.y) > 1 ? y : damp(pos.y, y, 16, dt)
        tilt = SIMD2(damp(tilt.x, -atan2((a + b - c - d) / 2, 2.8), 12, dt), damp(tilt.y, atan2((a + c - b - d) / 2, 1.5), 12, dt))
        dive = damp(dive, min(max(push, -13), 8) * -0.0042, 6, dt); roll = damp(roll, min(max(steer * speed * abs(speed) * 0.0021 + (slip > 2 ? steer * 0.2 : 0), -0.075), 0.075), 6, dt); spin += speed * dt / 0.334; if abs(spin) > 1000 { spin = spin.truncatingRemainder(dividingBy: 2 * .pi) }; place()
    }
    /// Where somebody in the car is, and how they lean with it
    func seat(_ p: V3) -> (V3, simd_quatf) { (body.simdConvertPosition(p, to: nil), body.simdWorldOrientation) }
    private func place() {
        root.simdPosition = pos; root.simdOrientation = simd_quatf(angle: yaw, axis: V3(0, 1, 0)) * simd_quatf(angle: tilt.x, axis: V3(1, 0, 0)) * simd_quatf(angle: tilt.y, axis: V3(0, 0, 1)); body.simdEulerAngles = V3(dive, 0, roll); door.simdEulerAngles.y = -open * 0.95
        for (i, w) in wheels.enumerated() { w.simdEulerAngles.x = i % 2 == 0 ? spin.truncatingRemainder(dividingBy: 2 * .pi) : -spin.truncatingRemainder(dividingBy: 2 * .pi) }
        for (i, k) in front.enumerated() { k.simdEulerAngles.y = (i == 1 ? .pi : 0) + steer }; wheel.childNodes[0].simdEulerAngles.z = -steer * 2.6
    }
    /// Where the driver's hands are, in the space of somebody who sits at `seat`
    func hands(_ seat: V3) -> (V3, V3) { let c = V3(0.37, 0.93, 0.5) - seat, a = -steer * 2.6
        func h(_ s: Float) -> V3 { let u = s * 0.17; return c + V3(u * cos(a), u * sin(a) * 0.92 + 0.02, u * sin(a) * 0.4 - 0.02) }; return (h(-1), h(1)) }
}
