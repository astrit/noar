// Noar's wardrobe. Every piece is sculpted almost white and dyed in the game.
// Roughness tags: 0.9 takes the main colour, 0.75 the second colour (soles, frames, straps), anything else keeps its own.
import Foundation
import simd

private let cloth: UInt32 = 0xf4f4f4, dye: Float = 0.9, dye2: Float = 0.75

func wardrobe(_ out: String) {
    var l = everyone[0]; l.topC = cloth; l.trim = 0xd6d6d6; l.pants = cloth; l.shoe = cloth; l.sole = cloth
    lodScale = 0.9
    var h = l; h.top = .hoodie; h.loose = 0.008; personBody(h, .top, name: "fit_hoodie").write(out)
    var t = l; t.top = .tee; t.sleeves = false; t.loose = 0.01; t.print = true; personBody(t, .top, name: "fit_tee").write(out)
    var f = l; f.top = .shirt; f.loose = 0.008; f.plaid = true; personBody(f, .top, name: "fit_shirt").write(out)
    for (n, k) in [("wide", Leg.wide), ("cargo", .cargo), ("shorts", .shorts)] { var p = l; p.leg = k; personBody(p, .pants, name: "fit_" + n).write(out) }
    lodScale = 1; for (n, k) in [("runner", Kicks.runner), ("high", .high)] { var p = l; p.kicks = k; personBody(p, .shoes, name: "fit_" + n).write(out) }
    cap(false).write(out); cap(true).write(out); beanie().write(out); bag().write(out)
    for k in 0..<3 { glasses(k, l.wide).write(out) }
}

/// Wide trousers, cargos and shorts
func baggy(_ s: Sculpt, _ l: Look, _ g: Rig, _ hipJ: V3, _ kn: V3, _ an: V3) {
    let S = g.s, w = g.w, T = g.T, short = l.leg == .shorts, c = l.pants
    s.add(ellipsoid(V3(0, g.hip + 0.02 * T, 0), V3(0.156 * w, 0.115 * T, 0.114 * w)), c, rough: dye)
    let o = V3(0.007, 0, 0), k2 = kn + o, a2 = V3(an.x + 0.006, short ? kn.y : 0.03, an.z + 0.006), hem: Float = short ? kn.y + 0.012 : 0.034
    s.add(both(cone(hipJ + o, k2, 0.096 * w, (short ? 0.097 : 0.084) * w)), c, k: 0.03, rough: dye)
    if !short { s.add(both(cone(k2, a2, 0.084 * w, 0.081 * w)), c, k: 0.03, rough: dye) }
    s.warp { p in // heavy cloth: long folds, and it stacks up on the shoes
        let n = noise(V3(p.x * 14, p.y * 7, p.z * 14) / S), st = short ? 0 : smooth(0.17 * S, 0.05 * S, p.y), x = abs(p.x)
        return -(st * sin((p.y + n * 0.06 + p.z * 0.25) * 115 / S) * 0.0058 + gauss(p.y - kn.y, 0.07 * S) * sin((p.y + p.x * 0.25 + n * 0.06) * 85 / S) * 0.0042 + gauss(p.y - hipJ.y + 0.05 * S, 0.05 * S) * sin((p.y - x * 0.9 + n * 0.05) * 95 / S) * 0.004) * S - (n - 0.5) * 0.011 * S }
    if l.leg == .cargo {
        let c0 = V3(k2.x + 0.079 * w, kn.y + 0.095 * S, 0.004), q = rot(-3, V3(0, 0, 1))
        s.add(both(turned(box(c0, V3(0.014, 0.058 * S, 0.05 * S), 0.008), q, c0)), c, k: 0.003, rough: dye)
        let fl = c0 + V3(0.0045, 0.043 * S, 0); s.add(both(turned(box(fl, V3(0.0145, 0.02 * S, 0.054 * S), 0.006), q, fl)), 0xdcdcdc, k: 0.001, rough: dye)
        s.add(both(sphere(fl + V3(0.0145, -0.008 * S, 0), 0.0055)), 0xe9b443, rough: 0.3, metal: 0.9)
    }
    s.cut({ p in p.y - hem - 0.003 * sin(p.z * 45) }, nil, k: 0.003)
    s.shade { p, col in guard simd_length(col - hex(c)) < 0.12 else { return col }
        let x = abs(p.x), seam = gauss(p.z + 0.004, 0.0032) * smooth(kn.x + 0.02, kn.x + 0.04, x), h = gauss(p.y - hem - 0.018, 0.0022); return col * (0.95 + 0.1 * noise(p * 80)) * (1 - 0.3 * seam) * (1 - 0.3 * h) }
    if short { // legs and socks
        s.add(both(cone(hipJ, kn, 0.06 * w, 0.049 * w)), l.skin, rough: rSkin); s.add(both(cone(kn, an, 0.047 * w, 0.034 * w)), l.skin, k: 0.02, rough: rSkin)
        s.add(both(ellipsoid(kn + V3(0.002, -0.075 * S, -0.012), V3(0.046 * w, 0.075 * S, 0.049 * w))), l.skin, k: 0.03, rough: rSkin)
        s.add(both(cone(an + V3(0, 0.075 * S, 0), an - V3(0, 0.03 * S, 0), 0.0425 * w, 0.04 * w)), 0xf6f6f4, k: 0.002, rough: 0.69)
    }
}

/// Modern sneakers with a thick sole and a small golden pyramid on the side
func sneakers(_ s: Sculpt, _ l: Look, _ S: Float, _ an: V3) {
    let f = 1.15 * S * 0.98, ax = an.x, high = l.kicks == .high; s.aoRadius = 0.02
    func foot(_ heel: Float, _ toe: Float, _ y0: Float, _ y1: Float, _ r: Float) -> SDF { // a rounded slab following the foot
        both({ p in let a = SIMD2(ax, -0.045 * f), b = SIMD2(ax + 0.01, 0.128 * f), q = SIMD2(p.x, p.z), t = sat(simd_dot(q - a, b - a) / simd_length_squared(b - a)), d = SIMD2(simd_length(q - a - (b - a) * t) - mixf(heel, toe, t) * f + r, abs(p.y - (y0 + y1) / 2 * f) - (y1 - y0) / 2 * f + r); return simd_length(simd_max(d, .zero)) + min(max(d.x, d.y), 0) - r }) }
    s.add(both(cone(V3(ax, 0.06 * f, -0.042 * f), V3(ax + 0.004, 0.056 * f, 0.03 * f), 0.04 * f, 0.041 * f)), cloth, rough: dye)
    s.add(both(cone(V3(ax + 0.004, 0.052 * f, 0.03 * f), V3(ax + 0.01, 0.044 * f, 0.126 * f), 0.0415 * f, 0.037 * f)), cloth, k: 0.03 * f, rough: dye)
    let top: Float = high ? 0.165 : 0.112
    s.add(both(cone(V3(ax, 0.07 * f, -0.024 * f), V3(ax, (top - 0.03) * f, -0.026 * f), 0.043 * f, 0.044 * f)), cloth, k: 0.02 * f, rough: dye)
    s.cut(both(ellipsoid(V3(ax, (top + 0.012) * f, -0.026 * f), V3(0.034, 0.03, 0.036) * f)), 0x8c8c8c, k: 0.006)
    s.add(both(turned(box(V3(ax + 0.003, (top - 0.012) * f, 0.022 * f), V3(0.02, 0.034, 0.006) * f, 0.005 * f), rot(high ? -12 : -28, V3(1, 0, 0)), V3(ax, (top - 0.012) * f, 0.022 * f))), 0xdedede, k: 0.006, rough: dye) // tongue
    // overlays: toe guard, heel counter, eyestay
    s.paint(both({ p in max(0.112 * f + 0.9 * abs(p.x - ax - 0.008) - p.z, p.y - 0.07 * f) }), 0xcfcfcf, soft: 0.0015); s.paint(both({ p in max(p.z + 0.05 * f + (p.y - 0.05 * f) * 0.35, p.y - 0.115 * f) }), 0xcfcfcf, soft: 0.0015)
    for i in 0..<(high ? 6 : 4) { // laces
        let t = Float(i), z = (0.082 - t * 0.0155) * f, y0 = i < 4 ? (0.0905 + t * 0.0048) * f : (0.112 + (t - 4) * 0.02) * f, zz = i < 4 ? z : (0.03 - (t - 4) * 0.004) * f
        s.add(both(cone(V3(ax + 0.005 - 0.019 * f, y0 - 0.005 * f, zz), V3(ax + 0.005, y0, zz + 0.002), 0.0036 * f, 0.004 * f)), cloth, k: 0.002, rough: dye2)
        s.add(both(cone(V3(ax + 0.005, y0, zz + 0.002), V3(ax + 0.005 + 0.019 * f, y0 - 0.005 * f, zz), 0.004 * f, 0.0036 * f)), cloth, k: 0.002, rough: dye2)
    }
    // sole: a chunky midsole with a groove and treads
    s.add(foot(high ? 0.0455 : 0.0485, high ? 0.0445 : 0.046, 0, high ? 0.027 : 0.031, 0.007 * f), cloth, k: 0.0015, rough: dye2)
    if !high { s.add(foot(0.0505, 0.0435, 0.0, 0.019, 0.006 * f), cloth, k: 0.003, rough: dye2) }
    s.paint({ p in abs(p.y - 0.02 * f) - 0.0012 }, 0xa8a8a8, soft: 0.001)
    s.cut({ p in p.y + 0.0 }, nil, k: 0)
    s.cut(both({ p in let z = p.z / (0.017 * f); return max(abs(z - z.rounded()) * 0.017 * f - 0.0022 * f, p.y - 0.0055 * f) }), nil, k: 0)
    // the pyramid
    s.paint({ p in let q = SIMD2(p.z - 0.018 * f, p.y - 0.064 * f), e = max(abs(q.x) * 0.95 + q.y * 0.8 - 0.0165 * f, -q.y - 0.0125 * f); return max(max(e, 0.0016 - abs(q.y + 0.001 + q.x * 0.0)), ax + 0.012 - abs(p.x)) }, 0xf0b431, soft: 0.0012, rough: 0.3, metal: 0.85)
}

// MARK: on the head, in the units of the skull
private let rim: (V3) -> Float = { p in 0.1535 + 0.17 * p.z - p.y }
private func dome(_ grow: Float) -> SDF { ellipsoid(V3(0, 0.147, -0.018), V3(0.083 + grow, 0.1 + grow, 0.1035 + grow)) }

func cap(_ back: Bool) -> Mesh {
    let s = Sculpt(back ? "fit_capback" : "fit_cap", V3(-0.11, 0.09, -0.235), V3(0.11, 0.29, 0.21), 0.0019), sg: Float = back ? -1 : 1; s.aoRadius = 0.012; s.aoStrength = 0.7
    // a structured crown: high, straight front panels
    let round = dome(0.0052), tall = ellipsoid(V3(0, 0.153, -0.018), V3(0.0875, 0.112, 0.107)), front = ellipsoid(V3(0, 0.188, -0.018 + 0.026 * sg), V3(0.072, 0.066, 0.083))
    let d: SDF = { p in sun(sun(round(p), tall(p), 0.01), front(p), 0.035) }
    let low: Float = back ? 0 : 0.008 // the front sits down on the brim
    let edge: SDF = { p in rim(p) - low * smooth(-0.02, 0.03, p.z) }
    s.add({ p in max(d(p), edge(p)) }, cloth, rough: dye)
    s.add({ p in max(d(p) - 0.0014, edge(p), p.y - 0.1665 - 0.17 * p.z + low * smooth(-0.02, 0.03, p.z)) }, 0xe0e0e0, k: 0.001, rough: dye)
    let z0: Float = back ? -0.098 : 0.064
    func shape(_ p: V3) -> Float { (simd_length(SIMD2(p.x / 0.0755, max((p.z - z0) * sg, 0) / 0.094)) - 1) * 0.0755 }
    s.add({ p in // the brim: long, and bent down at the sides
        let z = (p.z - z0) * sg, u = max(z, 0), y = 0.155 + 0.17 * z0 + (back ? 0.006 : 0.001) - (3.6 + 26 * u) * p.x * p.x - 0.1 * u - 0.9 * u * u
        return max(shape(p), abs(p.y - y) - 0.0027, -z - 0.06) * 0.62 }, 0xf0f0f0, k: 0.002, rough: dye)
    s.add(sphere(V3(0, 0.2655, -0.017), 0.0068), cloth, k: 0.002, rough: dye)
    s.shade { p, c in
        let q = SIMD2(p.x, p.z + 0.018), a = atan2(q.x, q.y), k = a / (.pi / 3), off = abs(k - k.rounded()) * (.pi / 3) * simd_length(q), z = (p.z - z0) * sg
        if z > 0.012, p.y < 0.175 { let e = shape(p); var m: Float = 1; for r in [Float(-0.004), -0.0095, -0.015, -0.0205] { m -= 0.2 * gauss(e - r, 0.0007) }; return c * m } // rows of stitches
        guard p.y > 0.168 + 0.17 * p.z else { return c }
        return c * (1 - 0.42 * gauss(off, 0.0011)) * (1 - 0.14 * gauss(off - 0.0045, 0.0007)) }
    s.paint({ p in // eyelets
        let q = SIMD2(p.x, p.z + 0.018), a = atan2(q.x, q.y), k = a / (.pi / 3) - 0.5, off = abs(k - k.rounded()) * (.pi / 3) * simd_length(q); return simd_length(SIMD2(off, p.y - 0.236)) - 0.0028 }, 0x6a6a6a, soft: 0.0012)
    if back { // the opening with its strap
        let hole: SDF = { p in max((simd_length(SIMD2(p.x / 0.031, max(p.y - 0.179, 0) / 0.026)) - 1) * 0.026, 0.1755 - p.y, 0.03 - p.z) }
        s.paint(hole, 0x3a2a21, soft: 0.0014, rough: rHair); s.paint({ p in abs(hole(p)) - 0.0016 }, 0xb8b8b8, soft: 0.001)
    } else { s.add({ p in let q = SIMD2(p.x, p.y - 0.2), e = max(abs(q.x) * 1.1 + q.y * 0.75 - 0.0175, -q.y - 0.0135); return max(d(p) - 0.0024, e, min(0.0011 - abs(q.y + 0.002), 0), 0.02 - p.z) }, 0xf0b431, rough: 0.3, metal: 0.85) }
    return s.build()
}
/// The bag, with three patches sewn on. Pivot: centre of the back.
func bag() -> Mesh {
    let s = Sculpt("fit_pack", V3(-0.24, -0.25, -0.25), V3(0.24, 0.3, 0.06), 0.0036), body = box(V3(0, 0, -0.08), V3(0.172, 0.21, 0.085), 0.07), zf: Float = -0.198; s.aoRadius = 0.025
    s.add({ p in body(p) + 0.0035 * noise(p * 14) - 0.001 }, cloth, rough: dye)
    s.add({ p in max(body(p) - 0.0035, abs(abs(p.z + 0.122) - 0.0075) - 0.0022, -0.12 - p.y) }, 0xbdbdbd, k: 0.002, rough: dye) // zip
    s.add(both(box(V3(0.178, -0.095, -0.075), V3(0.026, 0.085, 0.052), 0.024)), 0xe6e6e6, k: 0.006, rough: dye)
    s.add(box(V3(0, -0.085, -0.155), V3(0.152, 0.1, 0.043), 0.022), 0xf0f0f0, k: 0.004, rough: dye)
    s.add(box(V3(0, 0.0, -0.195), V3(0.148, 0.0085, 0.0085), 0.006), 0xc4c4c4, k: 0.002, rough: dye) // flap over the pocket's zip
    s.add(cone(V3(-0.1, -0.012, -0.204), V3(-0.1, -0.04, -0.206), 0.0045, 0.0065), 0xf0b431, rough: 0.3, metal: 0.9)
    s.add({ p in let q = p - V3(0, 0.212, -0.06); return simd_length(SIMD2(simd_length(SIMD2(q.x / 1.5, q.y)) - 0.032, q.z)) - 0.009 }, 0xd2d2d2, k: 0.003, rough: dye) // handle
    for x in [Float(-0.075), 0.075] { s.add(box(V3(x, 0.105, -0.162), V3(0.011, 0.075, 0.007), 0.003), 0xc8c8c8, k: 0.001, rough: dye); s.add(box(V3(x, 0.07, -0.169), V3(0.017, 0.013, 0.006), 0.003), 0x3c3c40, rough: 0.35) }
    for (x, w, c) in [(0.0835, 0.0405, 0x7d0c10), (-0.0115, 0.0405, 0xe8b92c), (-0.095, 0.029, 0xf2efe8)] as [(Float, Float, UInt32)] {
        func e(_ p: V3) -> Float { let q = simd_abs(SIMD2(p.x - x, p.y + 0.098)) - SIMD2(w, 0.029) + 0.005; return simd_length(simd_max(q, .zero)) + min(max(q.x, q.y), 0) - 0.005 }
        s.add({ p in max(e(p), abs(p.z - zf) - 0.0032) }, c, rough: 0.69)
        s.add({ p in simd_length(SIMD2(e(p), p.z - zf + 0.002)) - 0.0038 - 0.0005 * sin((p.x + p.y) * 1100) }, c, rough: 0.69) // overlocked edge
    }
    s.shade { p, c in p.z > -0.19 && p.y < 0.02 && p.y > -0.2 && abs(p.x) < 0.16 ? c : c * (0.97 + 0.06 * noise(p * 90)) }
    return s.build()
}
func beanie() -> Mesh {
    let s = Sculpt("fit_beanie", V3(-0.11, 0.09, -0.15), V3(0.11, 0.285, 0.12), 0.0019); s.aoRadius = 0.012; s.aoStrength = 0.7
    func knit(_ p: V3) -> Float { let a = atan2(p.x, p.z + 0.018); return 0.0012 * abs(sin(a * 26)) }
    let d = ellipsoid(V3(0, 0.152, -0.021), V3(0.0865, 0.1075, 0.106)), b = dome(0.0095)
    s.add({ p in max(d(p) - knit(p), rim(p)) }, cloth, rough: dye)
    s.add({ p in let h = p.y - 0.1535 - 0.17 * p.z; return max(b(p) - knit(p) * 1.4 + 90 * pow(h - 0.019, 2) * 0.1, abs(h - 0.019) - 0.0205) }, 0xe2e2e2, k: 0.002, rough: dye)
    s.shade { p, c in let a = atan2(p.x, p.z + 0.018); return c * (0.78 + 0.22 * abs(sin(a * 26))) }
    return s.build()
}
/// 0 round, 1 square, 2 sunglasses
func glasses(_ k: Int, _ W: Float) -> Mesh {
    let s = Sculpt(["fit_round", "fit_square", "fit_shades"][k], V3(-0.09, 0.085, -0.03), V3(0.09, 0.155, 0.115), 0.0011); s.aoStrength = 0.3
    let c = V3(0.0335 * W, EY - 0.001, 0.0965)
    func shape(_ p: V3) -> Float { let u = SIMD2(abs(p.x) - c.x, p.y - c.y); if k == 0 { return simd_length(u) - 0.0215 }
        let h = SIMD2<Float>(k == 1 ? 0.0225 : 0.0245, k == 1 ? 0.0175 : 0.0165) - SIMD2(max(0, -u.y) * 0.16, 0), r: Float = 0.0075, q = simd_abs(u) - h + r; return simd_length(simd_max(q, .zero)) + min(q.max(), 0) - r }
    func plane(_ p: V3) -> Float { p.z - (c.z + 0.002 - abs(p.x) * 0.1 - p.x * p.x * 1.6) }
    let th: Float = [0.0021, 0.0027, 0.0034][k]
    if k == 2 { s.add({ p in max(shape(p), abs(plane(p)) - 0.0012) }, 0x0c0d12, rough: 0.08) }
    s.add({ p in simd_length(SIMD2(shape(p), plane(p))) - th }, cloth, k: 0.0004, rough: dye2)
    s.add(cone(V3(-0.0125, EY + 0.0045, 0.0975), V3(0.0125, EY + 0.0045, 0.0975), th * 0.9, th * 0.9), cloth, k: 0.002, rough: dye2)
    s.add(both(cone(V3(0.056 * W, EY + 0.006, 0.0855), V3(0.0815 * W, EY + 0.007, 0.0), th * 0.85, th * 0.8)), cloth, k: 0.002, rough: dye2)
    return s.build()
}
