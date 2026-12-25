import Foundation
import simd

/// Things to ride. World units, facing +z, standing on y = 0. Wheels turn about x, round their own middle.
func vehicles(_ out: String) { for m in [skateDeck(), skateWheel(), bikeFrame(), bikeFork(), bikeCrank(), bikeWheel(), bucket(), bucketWheel(), bucketSteer()] { m.write(out) } }
private let sideways = rot(90, V3(0, 0, 1)), black: UInt32 = 0x1b1b20, gold: UInt32 = 0xf0b431, steel: UInt32 = 0xc9ced6, red: UInt32 = 0xc22026
private func disc(_ r: Float, _ h: Float, _ round: Float) -> SDF { turned(cylinder(.zero, r, h, round), sideways) }
private func ring(_ R: Float, _ r: Float, _ x: Float = 0) -> SDF { torus(V3(x, 0, 0), R, r, sideways) }

func skateDeck() -> Mesh {
    let s = Sculpt("skate_deck", V3(-0.18, 0, -0.56), V3(0.18, 0.24, 0.56), 0.0066); s.aoRadius = 0.03
    func up(_ z: Float) -> Float { 0.142 + 1.5 * pow(max(0, abs(z) - 0.33), 2) }
    func edge(_ p: V3, _ g: Float) -> Float { let q = SIMD2(p.x, max(0, abs(p.z) - 0.375)); return simd_length(q) - 0.132 + g }
    s.add({ p in max(edge(p, 0), abs(p.y - up(p.z) - p.x * p.x * 0.5) - 0.0095) * 0.85 }, 0xd9a566, rough: 0.5)
    s.paint({ p in max(up(p.z) + 0.001 - p.y, edge(p, 0.006)) }, 0x1d1d22, soft: 0.003, rough: 0.95) // grip tape
    s.paint({ p in let q = SIMD2(p.z, p.x), e = max(abs(q.x) * 1.0 + q.y * 0.75 - 0.075, -q.y - 0.055); return max(max(min(abs(e) - 0.006, max(e, abs(q.y + 0.012) - 0.004)), up(p.z) + 0.001 - p.y), -1) }, gold, soft: 0.002, rough: 0.4, metal: 0.4)
    s.paint({ p in max(p.y - up(p.z) + 0.002, edge(p, 0.004)) }, red, soft: 0.003, rough: 0.35)
    for z in [Float(-0.31), 0.31] { s.add(box(V3(0, 0.122, z), V3(0.036, 0.012, 0.055), 0.006), steel, rough: 0.3, metal: 0.9); s.add(cone(V3(0, 0.118, z), V3(0, 0.07, z), 0.028, 0.022), steel, k: 0.012, rough: 0.3, metal: 0.9); s.add(cone(V3(-0.125, 0.056, z), V3(0.125, 0.056, z), 0.012, 0.012), steel, k: 0.012, rough: 0.3, metal: 0.9) }
    return s.build()
}
func skateWheel() -> Mesh {
    let s = Sculpt("skate_wheel", V3(-0.05, -0.07, -0.07), V3(0.05, 0.07, 0.07), 0.0034)
    s.add(disc(0.055, 0.027, 0.014), 0xf4efe2, rough: 0.45); s.paint({ p in simd_length(SIMD2(p.y, p.z)) - 0.026 }, gold, soft: 0.002, rough: 0.3, metal: 0.8); s.paint({ p in simd_length(SIMD2(p.y - 0.036, p.z)) - 0.006 }, red, soft: 0.002)
    return s.build()
}
private let hubR = V3(0, 0.27, -0.44), hubF = V3(0, 0.27, 0.54), crank = V3(0, 0.27, 0.02), post = V3(0, 0.6, -0.24), headLo = V3(0, 0.56, 0.36), headHi = V3(0, 0.71, 0.31)
func bikeFrame() -> Mesh {
    let s = Sculpt("bike_frame", V3(-0.14, 0.17, -0.56), V3(0.14, 0.75, 0.45), 0.0062), c: UInt32 = black; s.aoRadius = 0.03
    func tube(_ a: V3, _ b: V3, _ r: Float, _ q: UInt32 = black) { s.add(cone(a, b, r, r), q, k: 0.008, rough: 0.32, metal: 0.25) }
    tube(crank, headLo, 0.024); tube(crank, post, 0.02); tube(V3(0, 0.55, -0.2), headHi - V3(0, 0.02, 0), 0.02); tube(headLo, headHi, 0.03, gold)
    for x in [Float(-0.05), 0.05] { tube(crank + V3(x * 0.7, 0, -0.03), hubR + V3(x, 0, 0), 0.012); tube(V3(x * 0.5, 0.53, -0.22), hubR + V3(x, 0, 0), 0.011) }
    s.add(turned(cylinder(crank, 0.034, 0.045, 0.008), sideways, crank), steel, rough: 0.3, metal: 0.9); s.add(cone(hubR - V3(0.07, 0, 0), hubR + V3(0.07, 0, 0), 0.016, 0.016), steel, rough: 0.3, metal: 0.9); _ = c
    tube(post, V3(0, 0.645, -0.255), 0.014, steel)
    s.add({ p in let q = p - V3(0, 0.665, -0.27), w = mixf(0.09, 0.026, smooth(-0.1, 0.11, q.z)); return (simd_length(SIMD3(q.x / w, q.y / 0.03, q.z / 0.14)) - 1) * 0.026 }, 0x26201c, k: 0.004, rough: 0.6)
    s.paint({ p in let t = (p.y - 0.4) / 0.024; return max(abs(t) - 1, 0.1 - p.z) }, gold, soft: 0.003, rough: 0.3, metal: 0.7) // a gold ring on the frame
    s.add({ p in let q = p - hubR, a = atan2(q.y, -q.z); return max(abs(simd_length(SIMD2(q.y, q.z)) - 0.305) - 0.006, abs(q.x) - 0.035, abs(a - 1.2) - 0.75) }, gold, k: 0.002, rough: 0.3, metal: 0.7) // mudguard
    tube(V3(0, 0.555, -0.3), V3(0, 0.565, -0.2), 0.011)
    return s.build()
}
/// Pivot: the head tube. Turns with the bars.
func bikeFork() -> Mesh {
    let s = Sculpt("bike_fork", V3(-0.34, -0.5, -0.16), V3(0.34, 0.36, 0.3), 0.0066), o = headHi; s.aoRadius = 0.03
    func tube(_ a: V3, _ b: V3, _ r: Float, _ q: UInt32, _ m: Float = 0.9) { s.add(cone(a - o, b - o, r, r), q, k: 0.008, rough: 0.3, metal: m) }
    for x in [Float(-0.055), 0.055] { tube(V3(x, 0.55, 0.37), hubF + V3(x, 0, 0), 0.014, black, 0.25) }; tube(V3(-0.055, 0.555, 0.37), V3(0.055, 0.555, 0.37), 0.02, black, 0.25)
    tube(hubF - V3(0.075, 0, 0), hubF + V3(0.075, 0, 0), 0.015, steel); tube(headLo, V3(0, 0.79, 0.29), 0.017, steel); tube(V3(0, 0.79, 0.29), V3(0, 0.8, 0.34), 0.022, steel)
    for f in [Float(-1), 1] { tube(V3(0, 0.8, 0.34), V3(0.07 * f, 0.81, 0.34), 0.0135, black); tube(V3(0.07 * f, 0.81, 0.34), V3(0.17 * f, 0.985, 0.325), 0.0135, black); tube(V3(0.17 * f, 0.985, 0.325), V3(0.3 * f, 0.99, 0.305), 0.0135, black); s.add(cone(V3(0.2 * f, 0.987, 0.32) - o, V3(0.31 * f, 0.99, 0.303) - o, 0.021, 0.021), red, k: 0.002, rough: 0.8) }
    tube(V3(-0.12, 0.9, 0.332), V3(0.12, 0.9, 0.332), 0.011, black); s.add(ellipsoid(V3(0, 0.86, 0.385) - o, V3(0.045, 0.045, 0.035)), 0xfff2c0, rough: 0.12); s.add(torus(V3(0, 0.86, 0.372) - o, 0.045, 0.01, rot(90, V3(1, 0, 0))), steel, k: 0.002, rough: 0.25, metal: 0.9)
    return s.build()
}
func bikeCrank() -> Mesh {
    let s = Sculpt("bike_crank", V3(-0.18, -0.15, -0.15), V3(0.18, 0.15, 0.15), 0.0048)
    s.add({ p in let r = simd_length(SIMD2(p.y, p.z)), a = atan2(p.y, p.z); return max(abs(p.x - 0.055) - 0.005, r - 0.072 - 0.003 * sin(a * 24), 0.03 - r + 0.012 * cos(a * 5)) * 0.8 }, gold, rough: 0.3, metal: 0.85)
    s.add(cone(V3(-0.07, 0, 0), V3(0.07, 0, 0), 0.013, 0.013), steel, rough: 0.3, metal: 0.9)
    for f in [Float(-1), 1] { s.add(cone(V3(0.07 * f, 0, 0), V3(0.075 * f, 0, 0.105 * f), 0.013, 0.011), steel, k: 0.004, rough: 0.3, metal: 0.9); s.add(box(V3(0.115 * f, 0, 0.105 * f), V3(0.045, 0.011, 0.032), 0.005), black, k: 0.003, rough: 0.8) }
    return s.build()
}
func bikeWheel() -> Mesh {
    let s = Sculpt("bike_wheel", V3(-0.06, -0.29, -0.29), V3(0.06, 0.29, 0.29), 0.0054); s.aoStrength = 0.3
    s.add({ p in let a = atan2(p.y, p.z), r = simd_length(SIMD2(p.y, p.z)); return simd_length(SIMD2(r - 0.24, p.x)) - 0.028 + (r > 0.255 ? 0.003 * abs(sin(a * 34 + p.x * 90)) : 0) }, 0x17171a, rough: 0.9)
    s.add(ring(0.212, 0.0095), gold, k: 0.002, rough: 0.28, metal: 0.85); s.add(disc(0.022, 0.045, 0.006), steel, rough: 0.3, metal: 0.9)
    s.add({ p in let r = simd_length(SIMD2(p.y, p.z)), a = atan2(p.y, p.z) / (2 * .pi) * 12, d = abs(a - a.rounded()) / 12 * 2 * .pi * r; return max(simd_length(SIMD2(d, abs(p.x) - 0.018 * (1 - r / 0.21))) - 0.0044, r - 0.212) * 0.9 }, steel, rough: 0.3, metal: 0.9)
    return s.build()
}
/// A big red bucket on a plank
func bucket() -> Mesh {
    let s = Sculpt("bucket_body", V3(-0.52, 0.08, -0.62), V3(0.52, 0.86, 0.72), 0.013); s.aoRadius = 0.05
    let c = SIMD2<Float>(0, -0.02)
    func wall(_ p: V3) -> Float { let r = 0.325 + 0.115 * (p.y - 0.2) / 0.5; return simd_length(SIMD2(p.x, p.z) - c) - r }
    s.add(box(V3(0, 0.185, 0.02), V3(0.2, 0.022, 0.55), 0.012), 0xc08a4e, rough: 0.75) // plank
    for x in [Float(-0.1), 0.0, 0.1] { s.paint({ p in max(abs(p.x - x) - 0.0035, p.y - 0.215) }, 0x7d5327, soft: 0.003) }
    s.add({ p in max(abs(wall(p) + 0.011) - 0.011, 0.2 - p.y, p.y - 0.7) * 0.95 }, red, k: 0.003, rough: 0.35, metal: 0.15); s.add({ p in max(wall(p), abs(p.y - 0.222) - 0.016) }, red, k: 0.004, rough: 0.35)
    s.add({ p in simd_length(SIMD2(wall(p), p.y - 0.7)) - 0.021 }, gold, k: 0.002, rough: 0.28, metal: 0.85); for y in [Float(0.33), 0.585] { s.add({ p in simd_length(SIMD2(wall(p), p.y - y)) - 0.011 }, red, k: 0.006, rough: 0.3) }
    s.add({ p in let q = p - V3(0, 0.665, -0.02); return simd_length(SIMD2(simd_length(SIMD2(q.x / 1.0, (q.z + 0.0) / 1.0)) - 0.47, q.y - 0.05 - max(0, -q.z) * 0.12)) - 0.0105 + (q.z > 0.03 ? q.z * 0.5 : 0) }, steel, rough: 0.28, metal: 0.9) // the handle, folded back
    s.add(both(turned(cylinder(V3(0.447, 0.655, -0.02), 0.04, 0.018, 0.008), sideways, V3(0.447, 0.655, -0.02))), steel, k: 0.004, rough: 0.28, metal: 0.9)
    for f in [Float(-1), 1] { let p = V3(0.17 * f, 0.44, 0.39); s.add(cone(V3(0.17 * f, 0.44, 0.3), p, 0.045, 0.062), steel, k: 0.004, rough: 0.28, metal: 0.9); s.add(ellipsoid(p + V3(0, 0, 0.035), V3(0.052, 0.052, 0.032)), 0xfff2c0, rough: 0.1) } // headlights
    s.add(cone(V3(0, 0.45, 0.33), V3(0, 0.78, 0.355), 0.0165, 0.0165), steel, rough: 0.3, metal: 0.9)
    for z in [Float(-0.36), 0.42] { s.add(cone(V3(-0.42, 0.16, z), V3(0.42, 0.16, z), 0.02, 0.02), steel, k: 0.004, rough: 0.35, metal: 0.85) }
    s.add(box(V3(0, 0.2, 0.6), V3(0.27, 0.04, 0.032), 0.028), black, rough: 0.7)
    return s.build()
}
func bucketWheel() -> Mesh {
    let s = Sculpt("bucket_wheel", V3(-0.09, -0.19, -0.19), V3(0.09, 0.19, 0.19), 0.0062)
    s.add({ p in let a = atan2(p.y, p.z), r = simd_length(SIMD2(p.y, p.z)); return disc(0.165, 0.062, 0.032)(p) + (r > 0.14 ? 0.006 * smooth(0.2, 0.7, abs(sin(a * 11 + abs(p.x) * 25))) : 0) }, 0x17171a, rough: 0.9)
    s.add(disc(0.098, 0.064, 0.01), gold, rough: 0.3, metal: 0.8); s.cut({ p in max(simd_length(SIMD2(p.y, p.z)) - 0.083, 0.054 - abs(p.x)) }, 0x8a5a10, k: 0.004); s.add(disc(0.03, 0.068, 0.012), steel, rough: 0.28, metal: 0.9)
    for k in 0..<5 { let a = Float(k) * 2 * .pi / 5; s.add({ p in simd_length(SIMD2(p.y - 0.056 * sin(a), p.z - 0.056 * cos(a))) < 0.013 && abs(p.x) < 0.062 ? -0.001 : max(simd_length(SIMD2(p.y - 0.056 * sin(a), p.z - 0.056 * cos(a))) - 0.012, abs(p.x) - 0.06) }, steel, rough: 0.3, metal: 0.9) }
    return s.build()
}
/// The steering wheel, flat in xz, middle at zero
func bucketSteer() -> Mesh {
    let s = Sculpt("bucket_steer", V3(-0.18, -0.04, -0.18), V3(0.18, 0.04, 0.18), 0.0046)
    s.add(torus(.zero, 0.145, 0.015), black, rough: 0.7); for k in 0..<3 { let a = Float(k) * 2 * .pi / 3 + .pi / 2; s.add(cone(.zero, V3(cos(a) * 0.145, 0, sin(a) * 0.145), 0.012, 0.01), steel, k: 0.004, rough: 0.3, metal: 0.9) }
    s.add(cylinder(.zero, 0.036, 0.018, 0.01), gold, k: 0.004, rough: 0.28, metal: 0.85); return s.build()
}
