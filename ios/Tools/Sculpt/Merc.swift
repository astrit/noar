import Foundation
import simd

/// Babi John's car: a black C-Class saloon with the AMG Line bumpers, 4.69 m long, nose at +z, on y = 0. The wheels, the driver's door and the glass are pieces of their own.
/// The driver's window is open, so that you can see who drives.
func merc(_ out: String) { for m in [mercBody(), mercDoor(), mercGlass(), mercWheel(), mercSteer()] { m.write(out) } }
private let paint: UInt32 = 0x101114, black: UInt32 = 0x0b0b0d, chrome: UInt32 = 0xd6dae0, cloth: UInt32 = 0x2a2c31
let mercAxles: (Float, Float) = (1.47, -1.37)
private func curve(_ q: [(Float, Float)], _ x: Float) -> Float {
    if x <= q[0].0 { return q[0].1 }; for i in 1..<q.count where x <= q[i].0 { let a = q[i - 1], b = q[i], t = (x - a.0) / (b.0 - a.0); return mixf(a.1, b.1, t * t * (3 - 2 * t) * 0.6 + t * 0.4) }; return q.last!.1 }
private func rounded(_ q: V3, _ r: Float) -> Float { let k = q + r; return simd_length(simd_max(k, .zero)) + min(k.max(), 0) - r }
/// Bonnet, sides and boot
private func hull(_ p: V3) -> Float {
    let x = abs(p.x), top = curve([(-2.34, 0.95), (-2.2, 1.0), (-1.6, 1.035), (-0.4, 0.97), (0.9, 0.95), (1.25, 0.93), (1.8, 0.85), (2.15, 0.76), (2.34, 0.66)], p.z) - 0.07 * pow(x / 0.9, 3) + (p.z > 1.0 ? 0.012 * smooth(0.3, 0.42, x) * smooth(0.72, 0.6, x) : 0)
    let plan = curve([(-2.34, 0.7), (-2.1, 0.835), (-1.4, 0.9), (0, 0.892), (1.45, 0.9), (2.0, 0.825), (2.34, 0.62)], p.z)
    let side = plan - 0.05 * pow(abs(p.y - 0.62) / 0.42, 2) - 0.012 * smooth(0.74, 0.7, p.y) * smooth(0.52, 0.6, p.y) * smooth(1.3, 0.9, abs(p.z)) // the crease along the doors
    let nose = 2.345 - 0.05 * pow(max(0, abs(p.y - 0.5)) / 0.25, 2) - 0.16 * pow(x / 0.75, 3), tail = 2.345 - 0.07 * pow(abs(p.y - 0.66) / 0.35, 2) - 0.1 * pow(x / 0.75, 3)
    return rounded(V3(x - side, max(p.y - top, 0.2 - p.y), p.z > 0 ? p.z - nose : -p.z - tail), 0.06) * 0.8
}
/// Windscreen, roof and rear window
private func roof(_ p: V3) -> Float {
    let x = abs(p.x), u = sat((p.y - 0.95) / 0.48), top = curve([(-1.9, 0.98), (-1.05, 1.34), (-0.6, 1.415), (-0.15, 1.44), (0.25, 1.405), (0.42, 1.34), (1.12, 0.9)], p.z) - 0.045 * pow(x / 0.62, 2)
    return rounded(V3(x - (0.83 - 0.19 * u - 0.03 * u * u), max(p.y - top, 0.6 - p.y), max(p.z - 1.15, -1.95 - p.z)), 0.05) * 0.72
}
/// Openings of the windows, following the roof line: negative inside
private func sideWindow(_ p: V3) -> Float { let top = curve([(-1.32, 1.02), (-1.0, 1.27), (-0.5, 1.345), (-0.1, 1.355), (0.2, 1.31), (0.86, 0.985)], p.z); return max(0.985 - p.y, p.y - top, 0.5 - abs(p.x), 0.024 - abs(p.z + 0.27), max(-1.3 - p.z, p.z - 0.84)) }
private func screens(_ p: V3) -> Float { let x = abs(p.x); return p.z > 0 ? max(x - (0.7 - 0.3 * (p.y - 0.95)), 0.965 - p.y, p.y - 1.355, 0.3 - p.z) : max(x - (0.64 - 0.28 * (p.y - 1.0)), 1.05 - p.y, p.y - 1.335, p.z + 0.98) }
private func shell(_ p: V3) -> Float { min(hull(p), roof(p)) }
private func inside(_ p: V3) -> Float { max(roof(p + V3(0, 0, 0)) + 0.035, 0.98 - p.y) }
private func room(_ p: V3) -> Float { min(inside(p), max(abs(p.x) - 0.71, 0.36 - p.y, p.y - 1.1, p.z - 0.98, -1.35 - p.z)) }
private func doorway(_ p: V3) -> Float { let top = curve([(-0.3, 1.385), (-0.1, 1.392), (0.2, 1.345), (0.92, 0.985)], p.z); return max(0.52 - p.x, -0.285 - p.z, p.z - 0.9, 0.3 - p.y, p.y - top) }
private func dress(_ s: Sculpt) {
    s.cut(room, 0x24262b); s.cut(sideWindow, black); s.cut(screens, black)
    s.shade { p, c in
        let x = abs(p.x), skin = shell(p) > -0.02; guard skin else { return c }
        // chrome line round the side windows, black sills, gaps between the panels
        let w = sideWindow(p); if x > 0.55, abs(p.z + 0.27) > 0.03 || p.y > 1.36, w > 0.003, w < 0.02, p.y > 0.955 { return hex(chrome) }
        if x > 0.55, abs(p.z + 0.27) < 0.045, p.y > 0.985, p.y < 1.35 { return hex(black) }
        if p.y < 0.27, abs(p.z) < 1.0 { return hex(0x17181b) }
        if x > 0.6, p.y > 0.3, p.y < 0.96, abs(p.z + 0.285) < 0.006 || abs(p.z - 0.9) < 0.006 || abs(p.z + 1.12) < 0.006 && p.y > 0.6 { return .zero }
        if p.z > 1.08, p.z < 2.12, abs(x - 0.72 + (p.z - 1.0) * 0.08) < 0.006, p.y > 0.7 { return .zero }
        if p.z < -1.72, abs(x - 0.66) < 0.006, p.y > 0.93 { return .zero }
        return c }
}
func mercBody() -> Mesh {
    let s = Sculpt("merc_body", V3(-1.06, 0.1, -2.4), V3(1.06, 1.48, 2.42), 0.0165); s.aoRadius = 0.06; s.aoStrength = 0.5
    s.add(shell, paint, rough: 0.13, metal: 0.35)
    dress(s)
    for z in [mercAxles.0, mercAxles.1] { s.cut({ p in max(simd_length(SIMD2(p.y - 0.33, p.z - z)) - 0.375, 0.58 - abs(p.x)) }, black, k: 0.012) }
    s.cut { p in doorway(p) - 0.004 }
    // the front: diamond grille with one bar and the star, three air intakes, long headlights
    func face(_ a: Float) -> SDF { { p in max(-hull(p) - a, 1.9 - p.z) } } // only the outer skin at the front
    let grille: SDF = { p in max(abs(p.x) - (0.40 + 0.28 * (p.y - 0.45)), abs(p.y - 0.555) - 0.1, 2.0 - p.z) }
    s.cut(isect(grille, { p in -hull(p) - 0.035 }), black, k: 0.01)
    s.shade { p, c in guard p.z > 2.05, grille(p) < 0.006 else { return c }; let u = p.x / 0.036, v = p.y / 0.03, r = v.rounded(), q = u + (Int(r) % 2 == 0 ? 0 : 0.5); return simd_length(SIMD2((q - q.rounded()) * 0.036, (v - r) * 0.03)) < 0.0095 ? hex(0xb9bec6) : c }
    s.add({ p in max(abs(grille(p) - 0.004) - 0.009, -hull(p) - 0.03, hull(p) - 0.007) * 0.9 }, chrome, k: 0.003, rough: 0.16, metal: 0.95)
    s.add(both(cone(V3(0.13, 0.555, 2.322), V3(0.415, 0.555, 2.283), 0.013, 0.011)), chrome, k: 0.003, rough: 0.16, metal: 0.95)
    star(s, V3(0, 0.555, 2.338), 0.098, 1)
    s.cut({ p in max(abs(p.x) - 0.36, abs(p.y - 0.29) - 0.05, 2.1 - p.z, -hull(p) - 0.05) }, black, k: 0.01)
    s.cut(both({ p in max(abs(p.x - 0.6) - 0.155, abs(p.y - 0.335 - (p.x - 0.6) * 0.12) - 0.075, 1.9 - p.z, -hull(p) - 0.05) }), black, k: 0.012)
    for y in [Float(0.315), 0.36] { s.add(both({ p in max(abs(p.x - 0.6) - 0.15, abs(p.y - y - (p.x - 0.6) * 0.12) - 0.007, 1.95 - p.z, hull(p) + 0.004, -hull(p) - 0.03) }), 0x2c2e33, rough: 0.3) }
    s.add({ p in max(abs(p.x) - 0.8, abs(p.y - 0.212) - 0.012, 2.0 - p.z, hull(p) - 0.018, -hull(p) - 0.03) * 0.8 }, chrome, rough: 0.2, metal: 0.9)
    let lamp: SDF = { p in let x = abs(p.x), u = sat((x - 0.45) / 0.4); return max(0.47 - x, x - 0.85, p.y - (0.688 + 0.055 * u), 0.595 + 0.055 * u - p.y, 1.74 - p.z) }
    s.paint(isect(lamp, { p in -hull(p) - 0.05 }), 0x8d98a6, soft: 0.003, rough: 0.05, metal: 0.5)
    s.shade { p, c in guard p.z > 1.74, hull(p) > -0.03, lamp(p) < -0.004 else { return c }; let x = abs(p.x), u = sat((x - 0.45) / 0.4)
        if p.y > 0.672 + 0.055 * u { return hex(0xffffff) } // the light brow
        return min(simd_length(SIMD2(x - 0.58, p.y - 0.645)), simd_length(SIMD2(x - 0.69, p.y - 0.663))) < 0.03 ? hex(0xf4f9ff) : hull(p) > -0.004 && lamp(p) > -0.011 ? hex(0x1a1c20) : c }
    s.shade { p, c in p.z < -2.1 && (abs(p.y - 0.5) < 0.006 || abs(p.y - 0.735) < 0.006 && abs(p.x) < 0.42) ? .zero : c } // edge of the bumper and of the boot lid
    // the back: tail lights, star, plate, diffuser, two exhausts
    let tail: SDF = { p in let x = abs(p.x); return max(0.4 - x, abs(p.y - 0.835 - (x - 0.6) * 0.07) - 0.052 - 0.03 * smooth(0.45, 0.8, x), p.z + 1.95, -hull(p) - 0.05) }
    s.paint(tail, 0xb00d18, soft: 0.003, rough: 0.08, metal: 0.1); s.shade { p, c in tail(p) < -0.012 && abs(p.y - 0.835) < 0.012 ? hex(0xff5a50) : c }
    star(s, V3(0, 0.862, -2.337), 0.052, -1)
    s.cut({ p in max(abs(p.x) - 0.5, abs(p.y - 0.28) - 0.065, p.z + 2.0, -hull(p) - 0.04) }, black, k: 0.01); for x in [Float(-0.3), -0.1, 0.1, 0.3] { s.add({ p in max(abs(p.x - x) - 0.008, abs(p.y - 0.28) - 0.06, p.z + 2.1, hull(p) + 0.006) }, 0x26282d, rough: 0.4) }
    s.add(both({ p in let q = SIMD2(abs(p.x - 0.62) - 0.055, abs(p.y - 0.285) - 0.012), d = simd_length(simd_max(q, .zero)) - 0.022; return max(abs(d) - 0.007, abs(p.z + 2.215) - 0.06) }), chrome, rough: 0.15, metal: 0.95)
    s.paint(both({ p in max(max(abs(p.x - 0.62) - 0.065, abs(p.y - 0.285) - 0.022), p.z + 2.15) }), black, soft: 0.003, rough: 0.8); s.add({ p in max(abs(p.x) - 0.6, abs(p.y - 1.012) - 0.01, abs(p.z + 2.215) - 0.035) }, paint, k: 0.02, rough: 0.13, metal: 0.35)
    // mirrors, handles, aerial, seats, dashboard
    s.add(both(ellipsoid(V3(0.955, 0.995, 0.74), V3(0.095, 0.062, 0.05))), paint, k: 0.012, rough: 0.13, metal: 0.35); s.add(both(cone(V3(0.82, 0.955, 0.75), V3(0.9, 0.975, 0.75), 0.022, 0.024)), black, k: 0.008, rough: 0.4)
    s.paint(both({ p in max(abs(p.x - 0.955) - 0.078, abs(p.y - 0.995) - 0.044, p.z - 0.703) }), 0xaebccb, soft: 0.004, rough: 0.05, metal: 0.95)
    for (x, z) in [(-1, -0.17), (-1, -1.02), (1, -1.02)] as [(Float, Float)] { s.add(cone(V3(x * 0.893, 0.835, z - 0.09), V3(x * 0.893, 0.835, z + 0.09), 0.014, 0.014), chrome, k: 0.004, rough: 0.18, metal: 0.9) }
    s.add(ellipsoid(V3(0, 1.365, -0.98), V3(0.028, 0.055, 0.11)), paint, k: 0.01, rough: 0.2)
    for x in [Float(-0.37), 0.37] { s.add(box(V3(x, 0.5, 0.02), V3(0.245, 0.1, 0.25), 0.06), cloth, k: 0.02, rough: 0.6); s.add(turned(box(V3(x, 0.82, -0.26), V3(0.235, 0.32, 0.06), 0.055), rot(-14, V3(1, 0, 0)), V3(x, 0.5, -0.26)), cloth, k: 0.03, rough: 0.6); s.add(box(V3(x, 1.16, -0.375), V3(0.13, 0.085, 0.045), 0.04), cloth, k: 0.01, rough: 0.6) }
    s.add(box(V3(0, 0.5, -0.92), V3(0.66, 0.1, 0.22), 0.05), cloth, rough: 0.6); s.add(turned(box(V3(0, 0.8, -1.22), V3(0.64, 0.27, 0.06), 0.05), rot(-16, V3(1, 0, 0)), V3(0, 0.55, -1.2)), cloth, rough: 0.6)
    s.add(box(V3(0, 0.82, 0.86), V3(0.7, 0.12, 0.17), 0.06), 0x1c1e22, rough: 0.5); s.add(box(V3(0, 0.6, 0.5), V3(0.1, 0.12, 0.4), 0.04), 0x1c1e22, rough: 0.3); s.add(box(V3(0, 0.99, 0.72), V3(0.13, 0.06, 0.012), 0.008), 0x2f6fb0, rough: 0.1)
    for x in [Float(-0.16), 0, 0.16] { s.add(turned(cylinder(V3(x, 0.875, 0.688), 0.036, 0.012, 0.004), rot(90, V3(1, 0, 0)), V3(x, 0.875, 0.688)), chrome, rough: 0.2, metal: 0.9) }
    return s.build()
}
private func star(_ s: Sculpt, _ c: V3, _ r: Float, _ f: Float) {
    s.add({ p in let q = p - c, l = simd_length(SIMD2(q.x, q.y)); let ring = simd_length(SIMD2(l - r, q.z)) - r * 0.1
        var arm = Float(1); for k in 0..<3 { let a = Float.pi / 2 + Float(k) * 2 * .pi / 3, d = V3(cos(a), sin(a), 0), t = sat(simd_dot(q, d) / r); arm = min(arm, simd_length(q - d * r * t) - r * mixf(0.17, 0.035, t)) }
        return min(ring, arm) }, chrome, rough: 0.12, metal: 0.95) }
func mercDoor() -> Mesh { // the driver's, left; stays in the car's space, its hinge is at (0.86, 0, 0.88)
    let s = Sculpt("merc_door", V3(0.5, 0.26, -0.33), V3(0.96, 1.44, 0.95), 0.0125); s.aoRadius = 0.05; s.aoStrength = 0.4
    s.add(shell, paint, rough: 0.13, metal: 0.35); dress(s); s.cut({ p in -doorway(p) })
    s.add(cone(V3(0.893, 0.835, -0.26), V3(0.893, 0.835, -0.08), 0.014, 0.014), chrome, k: 0.004, rough: 0.18, metal: 0.9); s.add(box(V3(0.7, 0.74, 0.2), V3(0.04, 0.03, 0.3), 0.025), 0x1c1e22, k: 0.01, rough: 0.5)
    return s.build()
}
func mercGlass() -> Mesh {
    let s = Sculpt("merc_glass", V3(-0.95, 0.9, -1.95), V3(0.95, 1.46, 1.2), 0.0165); s.aoStrength = 0
    s.add({ p in max(abs(roof(p) + 0.022) - 0.011, min(sideWindow(p), screens(p)) - 0.014, p.x > 0.5 && p.z > -0.28 && p.z < 0.85 && sideWindow(p) < 0.03 ? 1 : -1, 0.012 - hull(p)) }, 0x1b2228, rough: 0.05, metal: 0.2)
    return s.build()
}
func mercWheel() -> Mesh { // turns about x, its outside at +x
    let s = Sculpt("merc_wheel", V3(-0.13, -0.35, -0.35), V3(0.13, 0.35, 0.35), 0.0075); s.aoRadius = 0.03
    s.add(turned(cylinder(.zero, 0.334, 0.112, 0.035), rot(90, V3(0, 0, 1))), 0x141416, rough: 0.88)
    s.cut({ p in max(simd_length(SIMD2(p.y, p.z)) - 0.238, 0.02 - p.x) }, 0x1a1b1e, k: 0.006); s.cut({ p in max(simd_length(SIMD2(p.y, p.z)) - 0.22, p.x + 0.05) }, 0x1a1b1e)
    s.add({ p in let r = simd_length(SIMD2(p.y, p.z)); return simd_length(SIMD2(r - 0.236, p.x - 0.1)) - 0.011 }, 0xcdd2d9, rough: 0.2, metal: 0.95)
    s.add(turned(cylinder(V3(0.035, 0, 0), 0.17, 0.008, 0.004), rot(90, V3(0, 0, 1)), V3(0.035, 0, 0)), 0x7d828a, rough: 0.35, metal: 0.9) // brake disc
    s.add({ p in let r = simd_length(SIMD2(p.y, p.z)), a = atan2(p.y, p.z) / (2 * .pi) * 5, d = abs(a - a.rounded()) / 5 * 2 * .pi * r, w: Float = 0.021 - 0.018 * smooth(0.1, 0.2, r) // five double spokes
        let two = abs(d - 0.024 * smooth(0.05, 0.22, r) * 1.4) - w * 0.72 - 0.006; return max(two, r - 0.236, abs(p.x - 0.082 + 0.03 * sat(1 - r / 0.2)) - 0.015) * 0.8 }, 0xc4c9d1, k: 0.004, rough: 0.2, metal: 0.95)
    s.add(turned(cylinder(V3(0.066, 0, 0), 0.045, 0.016, 0.008), rot(90, V3(0, 0, 1)), V3(0.066, 0, 0)), 0x1a1b1e, rough: 0.3, metal: 0.5)
    return s.build()
}
func mercSteer() -> Mesh { // flat in xy, middle at zero, seen from -z
    let s = Sculpt("merc_steer", V3(-0.21, -0.21, -0.05), V3(0.21, 0.21, 0.05), 0.006)
    s.add(torus(.zero, 0.18, 0.017, rot(90, V3(1, 0, 0))), 0x18191c, rough: 0.6); for a in [Float(0), .pi, -.pi / 2] { s.add(cone(.zero, V3(cos(a) * 0.17, sin(a) * 0.17, 0), 0.026, 0.017), 0x2a2c31, k: 0.01, rough: 0.4) }
    s.add(ellipsoid(.zero, V3(0.07, 0.062, 0.028)), 0x18191c, k: 0.01, rough: 0.5); s.add(torus(V3(0, 0, -0.024), 0.026, 0.004, rot(90, V3(1, 0, 0))), chrome, rough: 0.2, metal: 0.9)
    return s.build()
}
