// Noizy and Tayna, the dogs of the play garden. Noizy is tan and black with pointed ears, Tayna cream and brown with hanging ears.
import Foundation
import simd

private struct Coat { let name: String, main: UInt32, light: UInt32, dark: UInt32, collar: UInt32, up: Bool }
private let coats = [Coat(name: "noizy", main: 0xb9773a, light: 0xe6bd84, dark: 0x2b221e, collar: 0xd8332a, up: true), Coat(name: "tayna", main: 0xf3e2c4, light: 0xfff6e6, dark: 0x9a5a2c, collar: 0x2f6fd0, up: false)]
func dogs() -> [() -> Mesh] { coats.flatMap { c in [{ dogBody(c) }, { dogHead(c) }, { dogLeg(c) }, { dogTail(c) }] } }

private func hair(_ s: Sculpt, _ a: Float = 0.1) { s.shade { p, c in c * (1 - a + 2 * a * noise(V3(p.x * 70, p.y * 55, p.z * 26))) } }
private func dogBody(_ c: Coat) -> Mesh {
    let s = Sculpt(c.name + "_body", V3(-0.22, -0.22, -0.4), V3(0.22, 0.36, 0.44), 0.0078)
    s.add({ p in cone(V3(0, 0, -0.19), V3(0, 0.005, 0.15), 0.112, 0.138)(p) + 0.004 * noise(p * 32) }, c.main, rough: 0.92)
    s.add(both(ellipsoid(V3(0.055, -0.01, -0.21), V3(0.075, 0.12, 0.1))), c.main, k: 0.04, rough: 0.92)
    s.add({ p in cone(V3(0, 0.06, 0.18), V3(0, 0.23, 0.305), 0.112, 0.078)(p) + 0.005 * noise(p * 30) }, c.main, k: 0.06, rough: 0.92)
    s.paint(ellipsoid(V3(0, -0.06, 0.25), V3(0.1, 0.2, 0.13)), c.light, soft: 0.03)
    if c.up { s.paint({ p in ellipsoid(V3(0, 0.12, -0.04), V3(0.19, 0.12, 0.27))(p) + 0.02 * noise(p * 26) }, c.dark, soft: 0.03) }
    else { s.paint({ p in min(ellipsoid(V3(0.1, 0.08, -0.12), V3(0.1, 0.1, 0.12))(p), ellipsoid(V3(-0.11, 0.05, 0.08), V3(0.08, 0.1, 0.1))(p)) + 0.012 * noise(p * 24) }, c.dark, soft: 0.012) }
    hair(s)
    s.add(torus(V3(0, 0.165, 0.262), 0.09, 0.017, rot(36, V3(1, 0, 0))), c.collar, rough: 0.45)
    s.add(sphere(V3(0, 0.105, 0.355), 0.024), GOLD, rough: 0.25, metal: 0.9)
    return s.build()
}
private func dogHead(_ c: Coat) -> Mesh {
    let s = Sculpt(c.name + "_head", V3(-0.2, -0.17, -0.15), V3(0.2, 0.28, 0.26), 0.0055)
    s.add(ellipsoid(V3(0, 0.03, 0), V3(0.108, 0.1, 0.108)), c.main, rough: 0.92)
    s.add(cone(V3(0, 0.0, 0.07), V3(0, -0.008, 0.175), 0.062, 0.043), c.up ? c.main : c.light, k: 0.035, rough: 0.92)
    s.add(both(sphere(V3(0.045, -0.02, 0.05), 0.05)), c.light, k: 0.03, rough: 0.92)
    s.add(cone(V3(0, -0.055, 0.05), V3(0, -0.068, 0.145), 0.042, 0.026), c.light, k: 0.012, rough: 0.92) // jaw, open in a smile
    if c.up {
        s.add(both(cone(V3(0.066, 0.1, -0.012), V3(0.092, 0.215, -0.02), 0.046, 0.009)), c.dark, k: 0.02, rough: 0.92)
        s.cut(both(cone(V3(0.068, 0.115, 0.03), V3(0.091, 0.195, 0.004), 0.025, 0.004)), 0xd9a08a, k: 0.008)
        s.paint({ p in cone(V3(0, 0.0, 0.12), V3(0, -0.01, 0.2), 0.05, 0.06)(p) + 0.01 * noise(p * 40) }, c.dark, soft: 0.02)
    } else {
        s.add(both(turned(ellipsoid(V3(0.122, 0.0, -0.005), V3(0.022, 0.095, 0.052)), rot(10, V3(0, 0, 1)), V3(0.1, 0.08, 0))), c.dark, k: 0.012, rough: 0.92)
        s.paint({ p in ellipsoid(V3(0.055, 0.075, 0.07), V3(0.055, 0.06, 0.06))(p) + 0.008 * noise(p * 40) }, c.dark, soft: 0.01)
    }
    hair(s, 0.08)
    s.add(ellipsoid(V3(0, 0.022, 0.212), V3(0.027, 0.02, 0.018)), 0x17120f, rough: 0.3)
    s.add(cone(V3(0, -0.036, 0.12), V3(0, -0.052, 0.183), 0.02, 0.019), 0xe8707a, k: 0.004, rough: 0.45) // tongue
    return s.build()
}
private func dogLeg(_ c: Coat) -> Mesh {
    let s = Sculpt(c.name + "_leg", V3(-0.09, -0.42, -0.1), V3(0.09, 0.09, 0.12), 0.0065)
    s.add(cone(.zero, V3(0, -0.19, -0.008), 0.064, 0.042), c.main, rough: 0.92); s.add(cone(V3(0, -0.19, -0.008), V3(0, -0.35, 0), 0.041, 0.034), c.main, k: 0.01, rough: 0.92)
    s.add(ellipsoid(V3(0, -0.372, 0.02), V3(0.046, 0.028, 0.062)), c.light, k: 0.015, rough: 0.92); s.paint({ p in p.y + 0.24 + 0.03 * noise(p * 40) }, c.light, soft: 0.02)
    hair(s); return s.build()
}
private func dogTail(_ c: Coat) -> Mesh {
    let s = Sculpt(c.name + "_tail", V3(-0.09, -0.08, -0.3), V3(0.09, 0.36, 0.09), 0.0075), pts = [V3(0, 0, 0), V3(0, 0.05, -0.1), V3(0, 0.14, -0.17), V3(0, 0.24, -0.17), V3(0, 0.3, -0.11)], r: [Float] = [0.034, 0.045, 0.052, 0.042, 0.016]
    for i in 0..<4 { s.add({ p in cone(pts[i], pts[i + 1], r[i], r[i + 1])(p) + 0.004 * noise(p * 45) }, i > 1 ? c.light : c.up ? c.dark : c.main, k: 0.025, rough: 0.92) }
    hair(s); return s.build()
}
