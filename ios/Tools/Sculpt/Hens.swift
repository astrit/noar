// The chickens of the play garden: brown and white hens, one rooster, and chicks. The middle of the body is the origin; the legs hang from it.
import Foundation
import simd

private struct Plume { let name: String, main: UInt32, neck: UInt32, wing: UInt32, tail: UInt32, cock: Bool }
private let plumes = [Plume(name: "hen", main: 0xb8703a, neck: 0xd08d4c, wing: 0x8f4f26, tail: 0x5a3018, cock: false),
                      Plume(name: "henw", main: 0xf6efe2, neck: 0xfffaf0, wing: 0xe2d6c2, tail: 0xd8ccb8, cock: false),
                      Plume(name: "cock", main: 0x9c3f1c, neck: 0xeba032, wing: 0x6e2614, tail: 0x174a45, cock: true)]
private let red: UInt32 = 0xd8281f, beak: UInt32 = 0xf0a22a
func hens() -> [() -> Mesh] { plumes.flatMap { c in [{ henBody(c) }, { henHead(c) }] } + [henLeg, chick] }

/// Rows of feathers, laid like roof tiles
private func feathers(_ s: Sculpt, _ a: Float) { s.shade { p, c in let r = p.z * 34 + p.y * 14, w = sin(p.x * 60 + (Int(floor(r)) % 2 == 0 ? 0 : 1.57)); return c * (1 - a + 1.6 * a * (r - floor(r)) + 0.35 * a * w * w) } }
private func henBody(_ c: Plume) -> Mesh {
    let s = Sculpt(c.name + "_body", V3(-0.2, -0.17, -0.4), V3(0.2, 0.42, 0.24), 0.0068)
    s.add(ellipsoid(V3(0, 0, 0), V3(0.125, 0.122, 0.17)), c.main, rough: 0.9)
    s.add(ellipsoid(V3(0, -0.005, 0.08), V3(0.105, 0.108, 0.105)), c.main, k: 0.04, rough: 0.9)
    s.add(cone(V3(0, 0.05, 0.09), V3(0, 0.21, 0.145), 0.088, 0.047), c.neck, k: 0.045, rough: 0.9)
    s.add(both(turned(ellipsoid(V3(0.118, 0.015, -0.025), V3(0.028, 0.075, 0.125)), rot(-10, V3(1, 0, 0)), V3(0.118, 0.015, -0.025))), c.wing, k: 0.012, rough: 0.88)
    if c.cock { // long bent feathers
        for (x, h, d) in [(0.0, 0.0, 0.0), (0.03, -0.025, 0.012), (-0.03, -0.025, 0.012), (0.052, -0.07, 0.02), (-0.052, -0.07, 0.02)] as [(Float, Float, Float)] {
            let q = [V3(x * 0.4, 0.05, -0.12), V3(x * 0.8, 0.2 + h, -0.19), V3(x, 0.3 + h, -0.27 + d), V3(x * 1.2, 0.27 + h, -0.345 + d), V3(x * 1.3, 0.17 + h, -0.365 + d)], r: [Float] = [0.045, 0.034, 0.03, 0.024, 0.01]
            for i in 0..<4 { s.add(cone(q[i], q[i + 1], r[i], r[i + 1]), c.tail, k: 0.012, rough: 0.45) } }
    } else { for (x, y) in [(0.0, 0.2), (0.035, 0.175), (-0.035, 0.175)] as [(Float, Float)] { s.add(cone(V3(x * 0.5, 0.03, -0.12), V3(x, y, -0.245), 0.062, 0.022), c.tail, k: 0.02, rough: 0.9) } }
    feathers(s, 0.13); return s.build()
}
/// Its origin is where the neck ends
private func henHead(_ c: Plume) -> Mesh {
    let s = Sculpt(c.name + "_head", V3(-0.08, -0.13, -0.1), V3(0.08, 0.17, 0.15), 0.0042), g: Float = c.cock ? 1.35 : 0.9
    s.add(cone(V3(0, -0.03, -0.012), V3(0, 0.03, 0.008), 0.05, 0.046), c.neck, rough: 0.9); s.add(sphere(V3(0, 0.035, 0.012), 0.05), c.neck, k: 0.01, rough: 0.9)
    s.shade { p, q in q * (0.92 + 0.16 * noise(p * 60)) }
    s.paint(both(ellipsoid(V3(0.047, 0.035, 0.03), V3(0.02, 0.026, 0.026))), red, soft: 0.006)
    s.add(cone(V3(0, 0.027, 0.05), V3(0, 0.014, 0.112), 0.021, 0.004), beak, k: 0.002, rough: 0.4)
    for (z, y, r) in [(0.042, 0.088, 0.016), (0.018, 0.104, 0.02), (-0.008, 0.103, 0.02), (-0.032, 0.088, 0.017)] as [(Float, Float, Float)] { s.add(ellipsoid(V3(0, 0.035 + (y - 0.035) * (0.55 + g * 0.45), z), V3(0.011, r * g, r)), red, k: 0.008, rough: 0.55) }
    s.add(both(ellipsoid(V3(0.013, -0.014 - 0.012 * g, 0.053), V3(0.01, 0.024 * g, 0.014))), red, k: 0.004, rough: 0.55)
    s.add(both(sphere(V3(0.045, 0.042, 0.033), 0.0125)), 0x15100c, rough: 0.15); s.paint(both(sphere(V3(0.0565, 0.047, 0.038), 0.0052)), 0xffffff, soft: 0.001)
    return s.build()
}
private func henLeg() -> Mesh {
    let s = Sculpt("hen_leg", V3(-0.06, -0.23, -0.07), V3(0.06, 0.05, 0.1), 0.0042)
    s.add(cone(V3(0, 0.01, 0), V3(0, -0.05, 0), 0.036, 0.016), beak, rough: 0.6); s.add(cone(V3(0, -0.04, 0), V3(0, -0.195, 0.004), 0.0125, 0.0115), beak, k: 0.01, rough: 0.6)
    for (x, z) in [(0, 0.075), (0.042, 0.055), (-0.042, 0.055), (0, -0.04)] as [(Float, Float)] { s.add(cone(V3(0, -0.197, 0.004), V3(x, -0.207, z), 0.0125, 0.008), beak, k: 0.006, rough: 0.6) }
    return s.build()
}
/// All in one piece; it hops along. The ground is its origin.
private func chick() -> Mesh {
    let s = Sculpt("chick", V3(-0.09, -0.02, -0.1), V3(0.09, 0.23, 0.12), 0.0042), y: UInt32 = 0xffd23c
    s.add({ p in ellipsoid(V3(0, 0.08, -0.008), V3(0.056, 0.052, 0.066))(p) + 0.0025 * noise(p * 70) }, y, rough: 0.95)
    s.add({ p in sphere(V3(0, 0.152, 0.024), 0.043)(p) + 0.002 * noise(p * 70) }, y, k: 0.018, rough: 0.95)
    s.add(both(ellipsoid(V3(0.054, 0.085, -0.01), V3(0.012, 0.026, 0.038))), 0xf2b82a, k: 0.006, rough: 0.95)
    s.add(cone(V3(0, 0.148, 0.06), V3(0, 0.143, 0.092), 0.012, 0.003), 0xf08a1c, k: 0.002, rough: 0.4); s.add(both(sphere(V3(0.033, 0.164, 0.05), 0.0095)), 0x15100c, rough: 0.15)
    for x in [Float(0.022), -0.022] { s.add(cone(V3(x, 0.04, 0), V3(x, 0.006, 0.004), 0.007, 0.007), beak, rough: 0.6); s.add(cone(V3(x, 0.005, -0.005), V3(x, 0.005, 0.03), 0.007, 0.006), beak, k: 0.004, rough: 0.6) }
    return s.build()
}
