// Every character and prop in the game, sculpted in code.
import Foundation
import simd

let SKIN: UInt32 = 0xf4c3a0, GOLD: UInt32 = 0xf2b531
// Clothes and hair change per person: see family()
enum Style { case crew, curly, long, beard }
var WHO = "noar", STYLE = Style.crew, HAIR: UInt32 = 0x9c6f42, FADE: UInt32 = 0xc99a72, BROW: UInt32 = 0x7d5530
var HOODIE: UInt32 = 0x26262d, TRIM: UInt32 = 0x32323b, STRAP: UInt32 = 0xb91c1f, PANTS: UInt32 = 0x5b6675, RED: UInt32 = 0xe4282a, PACK: UInt32 = 0xc81f22
/// Noar's brother Kian, mum Dina and dad John share Noar's body parts, with their own hair and colours
func family(_ out: String) {
    lodScale = 1.35
    for (who, st, hair, fade, brow, top, trim, strap, pants, shoe) in [("kian", .curly, 0x5a3820, 0x6d4729, 0x4a2c18, 0x2f8a4c, 0x226b39, 0x1d58c9, 0x3d4f7a, 0x1d58c9), ("mum", .long, 0x6e4124, 0x6e4124, 0x5a3520, 0x17958c, 0x0f736c, 0x17958c, 0xe9dcc0, 0xd9962a), ("dad", .beard, 0x4a3222, 0x5a3e2b, 0x3d2818, 0x2556a8, 0x1b4183, 0x2556a8, 0x8a6d49, 0x6b4526)] as [(String, Style, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32)] {
        WHO = who; STYLE = st; HAIR = hair; FADE = fade; BROW = brow; HOODIE = top; TRIM = trim; STRAP = strap; PANTS = pants; RED = shoe; PACK = shoe
        for f in [noarHead, noarTorso, noarUpperArm, noarForearm, noarThigh, noarShin] { f().write(out) }
        if who == "kian" { noarPack().write(out) }
    }
}
let WRAP: UInt32 = 0xe9d9b4, STONE: UInt32 = 0xe6bd7c, STATUE: UInt32 = 0x2f3138, LAPIS: UInt32 = 0x1f4fb5, TURQ: UInt32 = 0x27b7ab

func allModels() -> [() -> Mesh] {
    [noarHead, noarHeadHat, blockWhite, noarTorso, noarUpperArm, noarForearm, noarThigh, noarShin, noarPack, eye,
     mummyHead, mummyTorso, mummyUpperArm, mummyForearm, mummyLeg,
     catBody, catHead, catLeg, catTail,
     pharaohHead, pharaohBody, pharaohArm, pharaohForearm,
     anubis, sphinx, scarab, ankh, scroll, eyeOfHorus, wing, heart,
     palm, reeds, flowers, bush, pot, potBroken, brazier, column, columnBroken, lintel, blockA, blockB, blockC, blockLow, boulder, sarcophagus, coffinLid, statueKing, camel, boat, tent, cart, crate, capstone, obelisk, lion,
     pine, hay, sheep, plane, timber, cloud, hatExplorer, hatPharaoh, hatFalcon, hatSun, amulet, pedestal, sandRock, chest, gateArch]
}

// MARK: Noar — matches the website: crew cut, black hoodie, gold emblem, red backpack
/// Short hair only, so hats sit properly
func noarHeadHat() -> Mesh { noarHead(hair: false) }
func noarHead() -> Mesh { noarHead(hair: true) }
func noarHead(hair: Bool) -> Mesh {
    let s = Sculpt(hair ? WHO + "_head" : "noar_head_hat", STYLE == .long ? V3(-0.4, -0.2, -0.44) : V3(-0.36, -0.08, -0.38), V3(0.4, 0.72, 0.4), 0.0056)
    let c = V3(0, 0.28, 0)
    s.add(cone(V3(0, -0.04, -0.01), V3(0, 0.1, 0), 0.075, 0.08), 0xe8b18c, k: 0)
    s.add(ellipsoid(c + V3(0, 0.03, -0.01), V3(0.262, 0.25, 0.25)), SKIN, k: 0.04, rough: 0.55)
    s.add(both(sphere(c + V3(0.095, -0.085, 0.1), 0.125)), SKIN, k: 0.1, rough: 0.55)
    s.add(ellipsoid(c + V3(0, -0.15, 0.12), V3(0.095, 0.07, 0.085)), SKIN, k: 0.09, rough: 0.55)
    // ears
    s.add(both(ellipsoid(c + V3(0.262, -0.01, -0.015), V3(0.038, 0.068, 0.05))), SKIN, k: 0.02, rough: 0.55)
    s.cut(both(ellipsoid(c + V3(0.294, -0.005, 0.0), V3(0.016, 0.04, 0.027))), nil, k: 0.02)
    // eye sockets, nose
    s.cut(both(ellipsoid(c + V3(0.095, 0.02, 0.272), V3(0.062, 0.066, 0.045))), nil, k: 0.045)
    s.add(ellipsoid(c + V3(0, -0.045, 0.25), V3(0.032, 0.028, 0.036)), 0xf0b592, k: 0.03, rough: 0.5)
    // open smile with teeth
    let mouth: SDF = { p in
        let q = p - c, y = q.y + 0.112 + q.x * q.x * -2.6
        let upper = y, body = ellipsoid(V3(0, -0.105, 0.23), V3(0.08, 0.062, 0.1))(q)
        return max(body, upper)
    }
    s.cut({ p in max(mouth(p), 0.205 - p.z) }, 0x7a2424, k: 0.012)
    s.paint({ p in max(mouth(p) - 0.004, 0.21 - p.z) }, 0x8c2a2c)
    s.add({ p in let q = p - c; return max(max(box(V3(0, -0.105, 0.2), V3(0.052, 0.02, 0.018), 0.012)(q), mouth(p) + 0.001), -1) }, 0xffffff, rough: 0.25)
    s.add(ellipsoid(c + V3(0, -0.158, 0.19), V3(0.04, 0.016, 0.03)), 0xe8707a, rough: 0.4)
    // rosy cheeks
    s.paint(both(sphere(c + V3(0.165, -0.075, 0.2), 0.03)), 0xf0938a, soft: 0.045)
    // crew cut: short sides, fuller top, small quiff
    let shell = ellipsoid(c + V3(0, 0.035, -0.012), V3(0.274, 0.264, 0.263))
    let hairline: SDF = { p in
        let q = p - c
        let front = 0.172 + 0.012 * cos(q.x * 26) * smooth(0.0, 0.2, q.z)
        let side: Float = -0.05 - 0.05 * smooth(0, -0.2, q.z)
        let t = smooth(-0.02, 0.14, q.z)
        return mixf(side, front, t) - q.y
    }
    s.add({ p in max(shell(p), hairline(p)) }, FADE, k: 0.004, rough: 0.95)
    let top = ellipsoid(c + V3(0, 0.12, 0.005), V3(0.242, 0.205, 0.252))
    if hair, STYLE != .long { s.add({ p in
        let q = p - c
        let strands = (noise(V3(q.x * 42, q.y * 14, q.z * 11)) - 0.5) * 0.026 + (noise(V3(q.x * 90, q.y * 30, q.z * 22)) - 0.5) * 0.01
        return max(top(p) + strands, 0.168 + 0.01 * cos(q.x * 40) - q.y - smooth(0.12, -0.12, q.z) * 0.1)
    }, HAIR, k: 0.025, rough: 0.9) }
    for (x, r) in [(-0.12, 0.05), (-0.055, 0.06), (0.015, 0.064), (0.085, 0.056), (0.145, 0.045)] as [(Float, Float)] where hair && STYLE != .long && STYLE != .curly {
        s.add(cone(c + V3(x, 0.235, 0.15), c + V3(x + 0.035, 0.305, 0.2 - abs(x) * 0.35), r, 0.018), HAIR, k: 0.03, rough: 0.9)
    }
    s.shade { p, col in
        let q = p - c
        guard q.y > 0.1 || q.z < 0.1, col.x < 0.85 else { return col }
        return col * (0.82 + 0.36 * noise(V3(q.x * 70, q.y * 20, q.z * 16)))
    }
    switch STYLE {
    case .crew: break
    case .curly: // a mop of curls
        for i in 0..<34 { let a = Float(i) * 2.4, h = 0.1 + 0.19 * Float(i) / 34, r = 0.25 * (1 - pow(max(0, h - 0.1) / 0.24, 2)).squareRoot(), z = r * cos(a); if z > 0.1, h < 0.19 { continue }; s.add(sphere(c + V3(r * sin(a), h, z - 0.005), 0.058), HAIR, k: 0.012, rough: 0.9) }
    case .long: // parted, falls behind the shoulders
        s.add({ p in let q = p - c; return max(ellipsoid(V3(0, 0.06, -0.005), V3(0.285, 0.262, 0.272))(q), 0.15 - 0.1 * abs(abs(q.x) - 0.02) * 4 * smooth(0, 0.1, q.z) - q.y + 0.02 * smooth(0.05, 0, abs(q.x - 0.05)) - smooth(0.1, -0.1, q.z) * 0.12) + (noise(V3(q.x * 44, q.y * 9, q.z * 20)) - 0.5) * 0.013 }, HAIR, k: 0.02, rough: 0.85)
        s.add({ p in let q = p - c; return max(ellipsoid(V3(0, 0.02, -0.06), V3(0.305, 0.285, 0.255))(q), q.z - 0.05 - 0.09 * smooth(0.05, 0.24, q.y)) + (noise(V3(q.x * 40, q.y * 9, q.z * 40)) - 0.5) * 0.014 }, HAIR, k: 0.02, rough: 0.85)
        s.add({ p in let q = p - c; return ellipsoid(V3(0, -0.17, -0.18), V3(0.235, 0.26, 0.12))(q) + (noise(V3(q.x * 40, q.y * 9, q.z * 40)) - 0.5) * 0.014 }, HAIR, k: 0.06, rough: 0.85)
        s.add(both(sphere(c + V3(0.285, -0.1, 0.02), 0.022)), GOLD, rough: 0.3, metal: 0.9)
    case .beard: // short and tidy, all along the jaw
        s.paint({ p in let q = p - c; return max(q.y + 0.055 - 0.09 * smooth(0.13, 0.24, abs(q.x)), -ellipsoid(V3(0, -0.112, 0.24), V3(0.09, 0.05, 0.2))(q), -q.z - 0.03, -q.y - 0.23) }, HAIR, soft: 0.012)
        s.warp { p in let q = p - c; return q.y < -0.06 && q.z > 0 && abs(q.y + 0.112) + abs(q.x) * 0.5 > 0.07 ? (noise(q * 60) - 0.5) * 0.008 : 0 }
    }
    // brows
    s.add(both(cone(c + V3(0.056, 0.112, 0.238), c + V3(0.104, 0.124, 0.226), 0.011, 0.012)), BROW, k: 0.006, rough: 0.9)
    s.add(both(cone(c + V3(0.104, 0.124, 0.226), c + V3(0.152, 0.106, 0.198), 0.012, 0.008)), BROW, k: 0.006, rough: 0.9)
    return s.build()
}

func smin2(_ a: Float, _ b: Float) -> Float { let h = max(0.04 - abs(a - b), 0) / 0.04; return min(a, b) - h * h * 0.01 }
func eye() -> Mesh {   // faces +z, radius ~1 (scaled in game)
    let s = Sculpt("eye", V3(repeating: -1.15), V3(repeating: 1.15), 0.05)
    s.add(sphere(.zero, 1), 0xffffff, rough: 0.12)
    func disc(_ r: Float, _ c: UInt32) { s.paint({ p in p.z < 0 ? 1 : simd_length(SIMD2(p.x, p.y)) - r }, c, soft: 0.05) }
    disc(0.66, 0x3a1f10); disc(0.58, 0x8a5128); disc(0.33, 0x0b0706)
    s.paint(sphere(V3(-0.25, 0.32, 0.9), 0.2), 0xffffff, soft: 0.04)
    s.paint(sphere(V3(0.24, -0.26, 0.92), 0.09), 0xe8d2c0, soft: 0.05)
    s.aoStrength = 0
    return s.build()
}

func noarTorso() -> Mesh {  // pivot: hips
    let s = Sculpt(WHO + "_torso", V3(-0.32, -0.12, -0.3), V3(0.32, 0.62, 0.3), 0.0062)
    s.add(ellipsoid(V3(0, 0.0, 0), V3(0.165, 0.11, 0.135)), PANTS, rough: 0.9)
    s.add(cone(V3(0, 0.1, 0), V3(0, 0.37, 0), 0.178, 0.145), HOODIE, rough: 0.92)
    s.add(both(sphere(V3(0.13, 0.4, 0), 0.085)), HOODIE, k: 0.08, rough: 0.92)
    s.add(torus(V3(0, 0.035, 0), 0.145, 0.028), TRIM, k: 0.012, rough: 0.95)
    // hood gathered behind the neck
    s.add(torus(V3(0, 0.475, -0.03), 0.118, 0.05, rot(18, V3(1, 0, 0))), HOODIE, k: 0.03, rough: 0.92)
    s.add(ellipsoid(V3(0, 0.45, -0.15), V3(0.13, 0.085, 0.07)), HOODIE, k: 0.05, rough: 0.92)
    // pocket
    s.add({ p in max(cone(V3(0, 0.1, 0), V3(0, 0.37, 0), 0.187, 0.154)(p), box(V3(0, 0.115, 0.2), V3(0.1 - 0.25 * max(0, p.y - 0.1), 0.05, 0.12), 0.012)(p)) }, 0x2f2f38, k: 0.004, rough: 0.92)
    s.warp { p in p.y > 0.05 && p.y < 0.42 ? (noise(V3(p.x * 9, p.y * 22, p.z * 9)) - 0.5) * 0.011 : 0 }
    // emblem: a little golden pyramid sun
    s.add(turned(cylinder(V3(0, 0.29, 0), 0.056, 0.17, 0.008), rot(0, V3(1, 0, 0))), HOODIE, k: 0)
    s.add({ p in let q = p - V3(0, 0.29, 0.158); return max(simd_length(SIMD2(q.x, q.y)) - 0.062, abs(q.z) - 0.013) }, GOLD, rough: 0.28, metal: 0.9)
    s.paint({ p in let q = p - V3(0, 0.28, 0.15); return max(abs(q.x) * 1.35 + q.y * 0.9 - 0.034, max(-q.y - 0.018, 0.012 - q.z)) }, 0x9a5b08, soft: 0.003)
    // straps + draw strings
    s.add(both({ p in let t = torus(V3(0.105, 0.25, -0.02), 0.19, 0.024, rot(90, V3(0, 0, 1)))(p); return max(t, -p.z - 0.05) }), STRAP, k: 0.004, rough: 0.8)
    for x in [-0.04, 0.04] as [Float] { s.add(cone(V3(x, 0.44, 0.115), V3(x * 1.2, 0.36, 0.162), 0.008, 0.009), 0xf4f1ea, rough: 0.8) }
    return s.build()
}
func noarUpperArm() -> Mesh {
    let s = Sculpt(WHO + "_upperarm", V3(-0.12, -0.27, -0.12), V3(0.12, 0.12, 0.12), 0.0075)
    s.add(cone(V3(0, 0, 0), V3(0, -0.17, 0), 0.078, 0.066), HOODIE, rough: 0.92)
    s.warp { p in (noise(p * V3(12, 26, 12)) - 0.5) * 0.012 }
    return s.build()
}
func noarForearm() -> Mesh {
    let s = Sculpt(WHO + "_forearm", V3(-0.13, -0.34, -0.13), V3(0.13, 0.1, 0.15), 0.0066)
    s.add(cone(V3(0, 0, 0), V3(0, -0.14, 0), 0.067, 0.06), HOODIE, rough: 0.92)
    s.warp { p in (noise(p * V3(12, 26, 12)) - 0.5) * 0.01 }
    s.add(torus(V3(0, -0.165, 0), 0.05, 0.02), TRIM, k: 0.008, rough: 0.95)
    s.add(ellipsoid(V3(0, -0.235, 0.004), V3(0.052, 0.062, 0.064)), SKIN, k: 0.015, rough: 0.55)
    for i in 0..<4 { let z = Float(i) * 0.028 - 0.042; s.add(cone(V3(0.012, -0.265, z), V3(-0.026, -0.283, z), 0.02, 0.018), SKIN, k: 0.008, rough: 0.55) }
    s.add(cone(V3(-0.02, -0.215, 0.05), V3(-0.045, -0.25, 0.052), 0.02, 0.018), SKIN, k: 0.01, rough: 0.55)
    return s.build()
}
func noarThigh() -> Mesh {
    let s = Sculpt(WHO + "_thigh", V3(-0.13, -0.33, -0.13), V3(0.13, 0.13, 0.13), 0.008)
    s.add(cone(V3(0, 0, 0), V3(0, -0.23, 0), 0.092, 0.074), PANTS, rough: 0.9)
    s.warp { p in (noise(p * V3(11, 22, 11)) - 0.5) * 0.012 }
    return s.build()
}
func noarShin() -> Mesh {
    let s = Sculpt(WHO + "_shin", V3(-0.13, -0.38, -0.15), V3(0.13, 0.11, 0.24), 0.007)
    s.add(cone(V3(0, 0, 0), V3(0, -0.18, 0), 0.075, 0.06), PANTS, rough: 0.9)
    s.warp { p in (noise(p * V3(11, 22, 11)) - 0.5) * 0.01 }
    s.add(torus(V3(0, -0.2, 0), 0.046, 0.02), 0x4b5563, k: 0.01, rough: 0.95)
    s.add(cone(V3(0, -0.24, 0), V3(0, -0.285, 0.0), 0.05, 0.062), 0xffffff, k: 0, rough: 0.45)
    s.add(cone(V3(0, -0.285, -0.02), V3(0, -0.3, 0.11), 0.068, 0.062), 0xffffff, k: 0.03, rough: 0.45)
    s.add({ p in max(cone(V3(0, -0.3, -0.03), V3(0, -0.3, 0.12), 0.08, 0.075)(p), abs(p.y + 0.335) - 0.02) }, RED, k: 0.004, rough: 0.7)
    for z in [0.045, 0.075, 0.105] as [Float] { s.add(cone(V3(-0.03, -0.232 - (z - 0.045) * 0.25, z), V3(0.03, -0.232 - (z - 0.045) * 0.25, z), 0.008, 0.008), RED, rough: 0.8) }
    return s.build()
}
func noarPack() -> Mesh { // pivot: centre of the back
    let s = Sculpt(WHO + "_pack", V3(-0.24, -0.26, -0.26), V3(0.24, 0.27, 0.06), 0.0062)
    s.add(box(V3(0, 0, -0.08), V3(0.165, 0.195, 0.085), 0.07), RED, rough: 0.72)
    s.add(box(V3(0, 0.13, -0.09), V3(0.172, 0.075, 0.095), 0.06), PACK, k: 0.004, rough: 0.72)
    s.add(both(box(V3(0.175, -0.07, -0.07), V3(0.035, 0.075, 0.055), 0.03)), PACK, k: 0.008, rough: 0.72)
    s.add(box(V3(0, -0.09, -0.16), V3(0.115, 0.075, 0.035), 0.03), PACK, k: 0.006, rough: 0.72)
    s.add(both(box(V3(0.09, 0.05, -0.182), V3(0.014, 0.045, 0.012), 0.004)), 0x7a4a22, rough: 0.6)
    s.add(both(box(V3(0.09, 0.035, -0.192), V3(0.02, 0.014, 0.008), 0.004)), GOLD, rough: 0.3, metal: 0.9)
    s.add(turned(cone(V3(-0.14, 0.23, -0.07), V3(0.14, 0.23, -0.07), 0.038, 0.038), rot(0, V3(0, 1, 0))), 0xd9b77a, k: 0.004, rough: 0.9)
    s.warp { p in (noise(p * 16) - 0.5) * 0.007 }
    return s.build()
}

// MARK: Mummies — sleepy, wobbly, never nasty
func wraps(_ s: Sculpt, _ f: Float = 1, tilt: Float = 0.35) {
    func band(_ p: V3) -> Float {
        let a = atan2(p.x, p.z)
        return (p.y + 0.028 * sin(a * 2 + p.y * 5) * tilt * 3 + p.x * tilt * 0.35) * 19 * f
    }
    s.warp { p in let b = band(p), t = b - b.rounded(.down); return -0.011 * smooth(0, 0.22, t) * (1 - 0.55 * t) + (noise(p * 40) - 0.5) * 0.003 }
    s.shade { p, c in
        guard c.x > 0.7, c.z > 0.4 else { return c }
        let b = band(p), i = b.rounded(.down), t = b - i
        let v = 0.86 + 0.2 * hash3(Int32(i), 7, 3)
        return c * v * mixf(0.62, 1, smooth(0, 0.2, t)) * (0.93 + 0.14 * noise(p * V3(30, 90, 30)))
    }
}
func mummyHead() -> Mesh {
    let s = Sculpt("mummy_head", V3(-0.38, -0.08, -0.36), V3(0.38, 0.62, 0.38), 0.0068)
    let c = V3(0, 0.26, 0)
    s.add(ellipsoid(c, V3(0.27, 0.27, 0.25)), WRAP, rough: 0.95)
    s.add(cone(V3(0, -0.03, 0), V3(0, 0.1, 0), 0.09, 0.1), WRAP, k: 0.05, rough: 0.95)
    s.add(ellipsoid(c + V3(0, -0.12, 0.09), V3(0.17, 0.12, 0.15)), WRAP, k: 0.08, rough: 0.95)
    s.cut({ p in let q = p - c; return max(ellipsoid(V3(0, 0.035, 0.26), V3(0.215, 0.085, 0.12))(q), -q.z) }, 0x2a1c16, k: 0.02)
    s.cut(ellipsoid(c + V3(0.01, -0.13, 0.27), V3(0.07, 0.03, 0.07)), 0x2a1c16, k: 0.012)
    wraps(s)
    // loose end on top
    s.add(cone(c + V3(0.05, 0.25, 0), c + V3(0.15, 0.32, -0.03), 0.028, 0.016), WRAP, k: 0.02, rough: 0.95)
    return s.build()
}
func mummyTorso() -> Mesh {
    let s = Sculpt("mummy_torso", V3(-0.34, -0.14, -0.26), V3(0.34, 0.62, 0.26), 0.0075)
    s.add(ellipsoid(V3(0, 0.02, 0), V3(0.19, 0.13, 0.155)), WRAP, rough: 0.95)
    s.add(cone(V3(0, 0.12, 0), V3(0, 0.38, 0), 0.19, 0.17), WRAP, k: 0.08, rough: 0.95)
    s.add(both(sphere(V3(0.17, 0.42, 0), 0.095)), WRAP, k: 0.09, rough: 0.95)
    wraps(s, 0.9)
    // broad jewelled collar
    let col: SDF = { p in max(abs(simd_length(SIMD2(p.x, p.z * 1.15)) - 0.14) - 0.1, abs(p.y - 0.485 + 0.35 * (simd_length(SIMD2(p.x, p.z * 1.15)) - 0.05)) - 0.014) }
    s.add(col, GOLD, k: 0.004, rough: 0.3, metal: 0.85)
    s.shade { p, c in
        guard p.y > 0.38, c.z < 0.4 else { return c }
        let r = simd_length(SIMD2(p.x, p.z * 1.15))
        let ring = Int((r * 32).rounded(.down)) % 3
        return ring == 0 ? hex(LAPIS) : (ring == 1 ? c : hex(TURQ))
    }
    return s.build()
}
func mummyUpperArm() -> Mesh {
    let s = Sculpt("mummy_upperarm", V3(-0.14, -0.3, -0.14), V3(0.14, 0.14, 0.14), 0.0085)
    s.add(cone(.zero, V3(0, -0.2, 0), 0.082, 0.07), WRAP, rough: 0.95); wraps(s, 1.1); return s.build()
}
func mummyForearm() -> Mesh {
    let s = Sculpt("mummy_forearm", V3(-0.15, -0.5, -0.15), V3(0.15, 0.12, 0.17), 0.0078)
    s.add(cone(.zero, V3(0, -0.18, 0), 0.072, 0.062), WRAP, rough: 0.95)
    s.add(ellipsoid(V3(0, -0.255, 0), V3(0.05, 0.065, 0.068)), WRAP, k: 0.03, rough: 0.95)
    for i in 0..<3 { let z = Float(i) * 0.042 - 0.042; s.add(cone(V3(0, -0.29, z), V3(-0.015, -0.345, z * 1.15), 0.023, 0.019), WRAP, k: 0.012, rough: 0.95) }
    s.add(cone(V3(0, -0.23, 0.06), V3(-0.01, -0.27, 0.1), 0.022, 0.018), WRAP, k: 0.012, rough: 0.95)
    wraps(s, 1.1)
    s.add({ p in let w = 0.02 * sin(p.y * 40); return box(V3(0.045 + w, -0.33, -0.03), V3(0.005, 0.13, 0.026), 0.004)(p) }, 0xdcc99f, rough: 0.95)
    return s.build()
}
func mummyLeg() -> Mesh {
    let s = Sculpt("mummy_leg", V3(-0.15, -0.56, -0.15), V3(0.15, 0.14, 0.24), 0.0085)
    s.add(cone(.zero, V3(0, -0.4, 0), 0.098, 0.078), WRAP, rough: 0.95)
    s.add(ellipsoid(V3(0, -0.48, 0.05), V3(0.08, 0.055, 0.135)), WRAP, k: 0.05, rough: 0.95)
    s.cut(box(V3(0, -0.62, 0), V3(0.5, 0.1, 0.5)))
    wraps(s); return s.build()
}

// MARK: Miu the cat
let CAT: UInt32 = 0xe9a04a
func fur(_ s: Sculpt) {
    s.shade { p, c in
        guard c.x > 0.7, c.z < 0.5, c.y < 0.75 else { return c }
        let st = sin(p.z * 55 + noise(p * 14) * 5) * 0.5 + 0.5
        return c * mixf(0.72, 1.05, smooth(0.25, 0.6, st + (p.y < 0 ? 0.5 : 0)))
    }
}
func catBody() -> Mesh {
    let s = Sculpt("cat_body", V3(-0.15, -0.17, -0.28), V3(0.15, 0.2, 0.28), 0.0065)
    s.add(cone(V3(0, 0, -0.14), V3(0, 0.015, 0.13), 0.102, 0.09), CAT, rough: 0.9)
    s.add(sphere(V3(0, 0.06, 0.17), 0.066), CAT, k: 0.06, rough: 0.9)
    s.paint(ellipsoid(V3(0, -0.07, 0.12), V3(0.06, 0.09, 0.15)), 0xfff0d8, soft: 0.02)
    fur(s)
    s.add(torus(V3(0, 0.075, 0.19), 0.064, 0.016, rot(38, V3(1, 0, 0))), LAPIS, rough: 0.4)
    s.add(sphere(V3(0, 0.03, 0.245), 0.02), GOLD, rough: 0.25, metal: 0.9)
    return s.build()
}
func catHead() -> Mesh {
    let s = Sculpt("cat_head", V3(-0.19, -0.14, -0.16), V3(0.19, 0.27, 0.19), 0.005)
    s.add(ellipsoid(.zero, V3(0.138, 0.118, 0.115)), CAT, rough: 0.9)
    s.add(both(sphere(V3(0.034, -0.035, 0.092), 0.04)), 0xfff0d8, k: 0.02, rough: 0.9)
    s.add(both(cone(V3(0.082, 0.07, -0.005), V3(0.112, 0.19, -0.015), 0.054, 0.008)), CAT, k: 0.02, rough: 0.9)
    s.cut(both(cone(V3(0.086, 0.08, 0.043), V3(0.112, 0.17, 0.022), 0.03, 0.004)), 0xf3a79a, k: 0.01)
    fur(s)
    s.add(ellipsoid(V3(0, -0.008, 0.13), V3(0.017, 0.011, 0.012)), 0xe06a72, rough: 0.4)
    s.paint(both({ p in max(abs(p.y + 0.047 - abs(p.x - 0.022) * 0.35) - 0.004, max(abs(p.x - 0.022) - 0.022, 0.1 - p.z)) }), 0x5a2c1c, soft: 0.002)
    s.add(both(cone(V3(0.09, 0.0, 0.085), V3(0.128, 0.018, 0.04), 0.004, 0.003)), 0x3a2216)
    s.add({ p in torus(V3(0.128, 0.12, -0.008), 0.018, 0.005, rot(90, V3(1, 0, 0)))(p) }, GOLD, rough: 0.25, metal: 0.9)
    return s.build()
}
func catLeg() -> Mesh {
    let s = Sculpt("cat_leg", V3(-0.06, -0.21, -0.07), V3(0.06, 0.06, 0.09), 0.006)
    s.add(cone(.zero, V3(0, -0.15, 0), 0.044, 0.028), CAT, rough: 0.9)
    s.add(ellipsoid(V3(0, -0.175, 0.014), V3(0.036, 0.025, 0.046)), 0xfff0d8, k: 0.015, rough: 0.9)
    return s.build()
}
func catTail() -> Mesh {
    let s = Sculpt("cat_tail", V3(-0.06, -0.05, -0.34), V3(0.06, 0.32, 0.05), 0.007)
    let pts = [V3(0, 0, 0), V3(0, 0.02, -0.09), V3(0, 0.08, -0.18), V3(0, 0.17, -0.22), V3(0, 0.25, -0.2)]
    for i in 0..<4 { s.add(cone(pts[i], pts[i + 1], 0.03 - Float(i) * 0.002, 0.028 - Float(i) * 0.002), CAT, k: 0.02, rough: 0.9) }
    s.shade { p, c in p.y > 0.2 ? hex(0xfff0d8) : (sin(p.y * 60 - p.z * 40) > 0.3 ? c * 0.72 : c) }
    return s.build()
}

// MARK: The Pharaoh — story-teller
let PSKIN: UInt32 = 0xb8743f
func nemes(_ s: Sculpt, _ c: V3, _ k: Float, stone: UInt32? = nil) {
    let cloth: SDF = { p in
        let q = (p - c) / k
        let dome = ellipsoid(V3(0, 0.055, -0.03), V3(0.3, 0.275, 0.285))(q)
        let flare = both(cone(V3(0.17, 0.03, -0.07), V3(0.285, -0.17, -0.05), 0.13, 0.08))(q)
        let lap = both(box(V3(0.185, -0.29, 0.1), V3(0.062, 0.15, 0.03), 0.02))(q)
        var d = min(dome, flare); let h = max(0.08 - abs(dome - flare), 0) / 0.08; d -= h * h * 0.02
        let h2 = max(0.07 - abs(d - lap), 0) / 0.07; d = min(d, lap) - h2 * h2 * 0.0175
        let face = ellipsoid(V3(0, -0.06, 0.21), V3(0.2, 0.225, 0.2))(q)
        return max(d, -face) * k
    }
    s.add({ p in let q = (p - c) / k, a = atan2(q.x, q.y + 0.35); return cloth(p) + 0.004 * k * cos(a * 44) }, stone ?? GOLD, k: 0, rough: stone == nil ? 0.38 : 0.85, metal: stone == nil ? 0.55 : 0)
    if stone == nil {
        s.shade { p, col in
            guard cloth(p) < 0.012 * k, col.z < 0.45, col.x > 0.8 else { return col }
            let q = (p - c) / k
            let st = q.y < -0.13 && q.z > 0.04 ? sin(q.y * 130) : sin(atan2(q.x, q.y + 0.35) * 22 + (abs(q.x) < 0.3 && q.z < -0.1 ? q.y * 6 : 0))
            return st > 0.1 ? hex(LAPIS) : col
        }
    }
    s.add({ p in let q = (p - c) / k; return max(ellipsoid(V3(0, 0.05, -0.02), V3(0.305, 0.28, 0.3))(q), abs(q.y - 0.17 + q.z * 0.12) - 0.026) * k }, stone ?? GOLD, k: 0.004, rough: stone == nil ? 0.25 : 0.85, metal: stone == nil ? 0.9 : 0)
    // cobra
    s.add(cone(c + V3(0, 0.17, 0.27) * k, c + V3(0, 0.29, 0.31) * k, 0.024 * k, 0.034 * k), stone ?? GOLD, k: 0.01, rough: 0.3, metal: stone == nil ? 0.9 : 0)
    s.add(cone(c + V3(0, 0.29, 0.31) * k, c + V3(0, 0.3, 0.35) * k, 0.026 * k, 0.016 * k), stone ?? GOLD, k: 0.01, rough: 0.3, metal: stone == nil ? 0.9 : 0)
}
func pharaohHead() -> Mesh {
    let s = Sculpt("pharaoh_head", V3(-0.42, -0.24, -0.38), V3(0.42, 0.7, 0.42), 0.0064)
    let c = V3(0, 0.28, 0)
    s.add(cone(V3(0, -0.06, 0), V3(0, 0.1, 0), 0.09, 0.09), PSKIN, rough: 0.55)
    s.add(ellipsoid(c, V3(0.225, 0.25, 0.225)), PSKIN, k: 0.03, rough: 0.55)
    s.add(ellipsoid(c + V3(0, -0.14, 0.09), V3(0.13, 0.1, 0.12)), PSKIN, k: 0.08, rough: 0.55)
    s.cut(both(ellipsoid(c + V3(0.085, 0.025, 0.25), V3(0.06, 0.055, 0.045))), nil, k: 0.04)
    s.add(cone(c + V3(0, 0.02, 0.215), c + V3(0, -0.045, 0.25), 0.02, 0.036), PSKIN, k: 0.03, rough: 0.55)
    let mouth: SDF = { p in let q = p - c; return max(max(ellipsoid(V3(0, -0.105, 0.21), V3(0.085, 0.055, 0.1))(q), q.y + 0.108 - q.x * q.x * 3), 0.17 - q.z) }
    s.cut(mouth, 0x6b1f1c, k: 0.01)
    s.add({ p in max(box(c + V3(0, -0.115, 0.18), V3(0.06, 0.016, 0.018), 0.01)(p), mouth(p)) }, 0xffffff, rough: 0.3)
    // kohl + brows + beard
    s.paint(both({ p in max(cone(c + V3(0.085, 0.022, 0.215), c + V3(0.17, 0.005, 0.15), 0.055, 0.008)(p), 0.1 - p.z) }), 0x141a3a, soft: 0.005)
    s.add(both(cone(c + V3(0.04, 0.108, 0.215), c + V3(0.14, 0.105, 0.18), 0.013, 0.009)), 0x17141c, k: 0.004)
    s.add(cone(c + V3(0, -0.22, 0.17), c + V3(0, -0.4, 0.2), 0.026, 0.036), LAPIS, k: 0.004, rough: 0.4)
    for i in 0..<5 { s.add(torus(c + V3(0, -0.24 - Float(i) * 0.034, 0.173 + Float(i) * 0.0055), 0.026 + Float(i) * 0.002, 0.007), GOLD, rough: 0.3, metal: 0.9) }
    nemes(s, c, 1)
    return s.build()
}
func pharaohBody() -> Mesh { // stands on y=0, shoulders ~0.95
    let s = Sculpt("pharaoh_body", V3(-0.42, -0.02, -0.34), V3(0.42, 1.12, 0.34), 0.0105)
    s.add(both(cone(V3(0.09, 0.08, 0), V3(0.09, 0.4, 0), 0.055, 0.07)), PSKIN, rough: 0.6)
    s.add(both(cone(V3(0.09, 0.045, -0.02), V3(0.1, 0.04, 0.12), 0.05, 0.045)), GOLD, k: 0.01, rough: 0.35, metal: 0.6)
    s.add({ p in cone(V3(0, 0.28, 0), V3(0, 0.62, 0), 0.215, 0.155)(p) + 0.006 * cos(atan2(p.x, p.z) * 26) }, 0xfbf4e4, k: 0, rough: 0.85)
    s.cut(box(V3(0, 0.02, 0), V3(0.5, 0.13, 0.5)), nil, k: 0.02)
    s.add(both(cone(V3(0.09, 0.08, 0), V3(0.09, 0.3, 0), 0.05, 0.06)), PSKIN, rough: 0.6)
    s.add(both(cone(V3(0.09, 0.042, -0.02), V3(0.1, 0.036, 0.13), 0.045, 0.04)), GOLD, k: 0.004, rough: 0.35, metal: 0.6)
    s.add(cone(V3(0, 0.62, 0), V3(0, 0.88, 0), 0.155, 0.17), LAPIS, k: 0.01, rough: 0.7)
    s.add(both(sphere(V3(0.17, 0.92, 0), 0.085)), LAPIS, k: 0.07, rough: 0.7)
    s.add(torus(V3(0, 0.58, 0), 0.155, 0.026), GOLD, rough: 0.25, metal: 0.9)
    s.add(box(V3(0, 0.38, 0.2), V3(0.055, 0.18, 0.03), 0.015), GOLD, rough: 0.3, metal: 0.8)
    s.shade { p, c in p.z > 0.2 && abs(p.x) < 0.045 && p.y < 0.55 && p.y > 0.21 ? (sin(p.y * 90) > 0.2 ? hex(LAPIS) : (sin(p.y * 45) > 0 ? hex(RED) : c)) : c }
    let r: (V3) -> Float = { simd_length(SIMD2($0.x, $0.z * 1.2)) }
    s.add({ p in max(abs(r(p) - 0.15) - 0.11, abs(p.y - 1.0 + 0.42 * (r(p) - 0.04)) - 0.016) }, GOLD, k: 0.003, rough: 0.28, metal: 0.85)
    s.shade { p, c in
        guard p.y > 0.86, c.z < 0.4, c.x > 0.8 else { return c }
        return [hex(TURQ), c, hex(LAPIS), c, hex(RED), c][Int(r(p) * 46) % 6]
    }
    return s.build()
}
func pharaohArm() -> Mesh {
    let s = Sculpt("pharaoh_arm", V3(-0.11, -0.3, -0.11), V3(0.11, 0.11, 0.11), 0.009)
    s.add(cone(.zero, V3(0, -0.2, 0), 0.066, 0.052), PSKIN, rough: 0.55)
    s.add({ p in max(cone(.zero, V3(0, -0.2, 0), 0.084, 0.07)(p), p.y * -1 - 0.06) }, LAPIS, rough: 0.7)
    s.add(torus(V3(0, -0.13, 0), 0.056, 0.014), GOLD, rough: 0.25, metal: 0.9); return s.build()
}
func pharaohForearm() -> Mesh {
    let s = Sculpt("pharaoh_forearm", V3(-0.12, -0.36, -0.12), V3(0.12, 0.09, 0.13), 0.0075)
    s.add(cone(.zero, V3(0, -0.18, 0), 0.052, 0.042), PSKIN, rough: 0.55)
    s.add({ p in max(cone(.zero, V3(0, -0.18, 0), 0.062, 0.054)(p), abs(p.y + 0.14) - 0.035) }, GOLD, rough: 0.25, metal: 0.9)
    s.add(ellipsoid(V3(0, -0.245, 0), V3(0.035, 0.05, 0.05)), PSKIN, k: 0.02, rough: 0.55)
    for i in 0..<4 { let z = Float(i) * 0.024 - 0.036; s.add(cone(V3(0, -0.27, z), V3(0, -0.325, z * 1.3), 0.015, 0.012), PSKIN, k: 0.006, rough: 0.55) }
    s.add(cone(V3(0, -0.23, 0.04), V3(0, -0.265, 0.08), 0.016, 0.013), PSKIN, k: 0.006, rough: 0.55)
    return s.build()
}

// MARK: Statues
func carve(_ s: Sculpt, _ amp: Float = 0.02, _ f: Float = 5) { s.warp { p in fbm(p * f) * amp } ; s.shade { p, c in c * (0.86 + 0.28 * noise(p * f * 2.3)) } }
func anubis() -> Mesh { // recumbent jackal on a shrine, ~1.7 tall
    let s = Sculpt("anubis", V3(-0.6, -0.02, -1.0), V3(0.6, 2.1, 1.15), 0.0175)
    s.add(box(V3(0, 0.38, 0), V3(0.5, 0.38, 0.88), 0.03), STONE, rough: 0.9)
    s.add(box(V3(0, 0.72, 0), V3(0.56, 0.06, 0.95), 0.03), GOLD, rough: 0.35, metal: 0.8)
    s.shade { p, c in p.y < 0.6 && p.y > 0.12 && sin(p.x * 24) * sin(p.z * 24) > 0.35 ? c * V3(0.75, 0.7, 0.65) : c }
    let b: Float = 0.78
    s.add(cone(V3(0, b + 0.2, -0.5), V3(0, b + 0.27, 0.35), 0.2, 0.19), STATUE, rough: 0.35)
    s.add(both(ellipsoid(V3(0.18, b + 0.16, -0.5), V3(0.11, 0.17, 0.26))), STATUE, k: 0.06, rough: 0.35)
    s.add(both(cone(V3(0.13, b + 0.08, 0.3), V3(0.13, b + 0.07, 0.88), 0.075, 0.06)), STATUE, k: 0.04, rough: 0.35)
    s.add(cone(V3(0, b + 0.3, 0.35), V3(0, b + 0.72, 0.5), 0.15, 0.1), STATUE, k: 0.1, rough: 0.35)
    s.add(ellipsoid(V3(0, b + 0.78, 0.54), V3(0.12, 0.115, 0.15)), STATUE, k: 0.05, rough: 0.35)
    s.add(cone(V3(0, b + 0.76, 0.6), V3(0, b + 0.7, 0.87), 0.075, 0.042), STATUE, k: 0.05, rough: 0.35)
    s.add(both(cone(V3(0.07, b + 0.85, 0.48), V3(0.11, b + 1.2, 0.46), 0.058, 0.016)), STATUE, k: 0.03, rough: 0.35)
    s.cut(both(cone(V3(0.075, b + 0.9, 0.535), V3(0.108, b + 1.12, 0.49), 0.024, 0.008)), GOLD, k: 0.01)
    s.add(both(ellipsoid(V3(0.075, b + 0.81, 0.655), V3(0.022, 0.026, 0.03))), GOLD, rough: 0.25, metal: 0.9)
    s.add(torus(V3(0, b + 0.52, 0.42), 0.125, 0.035, rot(-20, V3(-1, 0, 0))), GOLD, rough: 0.3, metal: 0.85)
    s.add(cone(V3(0, b + 0.2, -0.68), V3(0.1, 0.35, -0.96), 0.045, 0.05), STATUE, k: 0.03, rough: 0.35)
    return s.build()
}
func sphinx() -> Mesh { // ~2.4 tall, 4.6 long
    let s = Sculpt("sphinx", V3(-1.0, -0.05, -2.4), V3(1.0, 2.75, 2.4), 0.032)
    s.add(cone(V3(0, 0.7, -1.4), V3(0, 0.85, 0.7), 0.62, 0.55), STONE, rough: 0.9)
    s.add(both(ellipsoid(V3(0.55, 0.5, -1.35), V3(0.32, 0.5, 0.7))), STONE, k: 0.15, rough: 0.9)
    s.add(both(cone(V3(0.42, 0.24, 0.5), V3(0.42, 0.22, 2.0), 0.23, 0.2)), STONE, k: 0.12, rough: 0.9)
    s.add(both(box(V3(0.42, 0.16, 2.1), V3(0.21, 0.16, 0.2), 0.12)), STONE, k: 0.08, rough: 0.9)
    s.add(cone(V3(0, 0.95, 0.6), V3(0, 1.5, 0.8), 0.45, 0.28), STONE, k: 0.2, rough: 0.9)
    s.add(cone(V3(0.5, 0.35, -1.9), V3(0.75, 0.25, -0.8), 0.09, 0.08), STONE, k: 0.05, rough: 0.9)
    let c = V3(0, 1.85, 0.95), k: Float = 1.55
    s.add(ellipsoid(c, V3(0.225, 0.25, 0.225) * k), STONE, k: 0.03, rough: 0.9)
    s.add(both(ellipsoid(c + V3(0.085, 0.02, 0.215) * k, V3(0.045, 0.028, 0.02) * k)), 0x8a5f33, k: 0.01, rough: 0.9)
    s.add(cone(c + V3(0, 0.02, 0.215) * k, c + V3(0, -0.055, 0.235) * k, 0.02 * k, 0.034 * k), STONE, k: 0.04, rough: 0.9)
    s.cut({ p in let q = (p - c) / k; return ellipsoid(V3(0, -0.115 + q.x * q.x * 4, 0.225), V3(0.09, 0.009, 0.05))(q) * k }, 0x8a5f33, k: 0.02)
    nemes(s, c, k, stone: 0xdfae66)
    s.warp { p in 0.014 * sin(p.y * 16 + noise(p * 2) * 4) + fbm(p * 6) * 0.012 }
    s.shade { p, col in col * (0.84 + 0.3 * noise(V3(p.x * 2, p.y * 9, p.z * 2))) }
    return s.build()
}
func statueKing() -> Mesh { // seated-style standing colossus with crossed arms, 3.2 tall
    let s = Sculpt("statue_king", V3(-0.85, -0.02, -0.6), V3(0.85, 3.6, 0.8), 0.026)
    s.add(box(V3(0, 0.18, 0.05), V3(0.75, 0.18, 0.6), 0.03), STONE, rough: 0.9)
    s.add(both(cone(V3(0.18, 0.4, 0.05), V3(0.18, 1.2, 0), 0.17, 0.2)), STONE, k: 0.06, rough: 0.9)
    s.add(cone(V3(0, 1.1, 0), V3(0, 1.45, 0), 0.36, 0.28), STONE, k: 0.05, rough: 0.9)
    s.add(cone(V3(0, 1.45, 0), V3(0, 2.05, 0), 0.28, 0.33), STONE, k: 0.06, rough: 0.9)
    s.add(both(sphere(V3(0.4, 2.1, 0), 0.2)), STONE, k: 0.14, rough: 0.9)
    s.add(both(cone(V3(0.5, 2.05, 0), V3(0.48, 1.6, 0.12), 0.14, 0.12)), STONE, k: 0.05, rough: 0.9)
    s.add(both(cone(V3(0.48, 1.6, 0.12), V3(-0.12, 1.85, 0.34), 0.12, 0.1)), STONE, k: 0.05, rough: 0.9)
    s.add(cone(V3(0.12, 1.75, 0.42), V3(0.34, 2.3, 0.36), 0.045, 0.045), GOLD, rough: 0.35, metal: 0.8)
    s.add(cone(V3(-0.12, 1.75, 0.42), V3(-0.34, 2.3, 0.36), 0.045, 0.045), LAPIS, rough: 0.4)
    let c = V3(0, 2.68, 0.02), k: Float = 1.28
    s.add(ellipsoid(c, V3(0.225, 0.25, 0.225) * k), STONE, k: 0.03, rough: 0.9)
    s.add(both(ellipsoid(c + V3(0.085, 0.02, 0.21) * k, V3(0.045, 0.024, 0.02) * k)), 0x6d4a28, k: 0.01, rough: 0.9)
    s.add(cone(c + V3(0, 0.02, 0.21) * k, c + V3(0, -0.055, 0.235) * k, 0.018 * k, 0.034 * k), STONE, k: 0.04, rough: 0.9)
    s.add(ellipsoid(c + V3(0, -0.12, 0.21) * k, V3(0.07, 0.018, 0.03) * k), 0xc99550, k: 0.02, rough: 0.9)
    s.add(cone(c + V3(0, -0.22, 0.17) * k, c + V3(0, -0.4, 0.2) * k, 0.03 * k, 0.04 * k), STONE, k: 0.02, rough: 0.9)
    nemes(s, c, k, stone: 0xe2b169)
    carve(s, 0.012, 6)
    return s.build()
}
func lion() -> Mesh { // Meroë guardian, seated
    let s = Sculpt("lion", V3(-0.6, -0.02, -0.8), V3(0.6, 1.95, 0.85), 0.018)
    let L: UInt32 = 0xc9764a
    s.add(box(V3(0, 0.12, 0), V3(0.5, 0.12, 0.72), 0.03), 0xa85c3a, rough: 0.9)
    s.add(cone(V3(0, 0.55, -0.35), V3(0, 1.0, 0.12), 0.3, 0.25), L, rough: 0.85)
    s.add(both(ellipsoid(V3(0.25, 0.42, -0.3), V3(0.15, 0.24, 0.3))), L, k: 0.08, rough: 0.85)
    s.add(both(cone(V3(0.16, 0.95, 0.2), V3(0.17, 0.32, 0.38), 0.12, 0.09)), L, k: 0.06, rough: 0.85)
    s.add(both(ellipsoid(V3(0.17, 0.3, 0.46), V3(0.1, 0.07, 0.15))), L, k: 0.04, rough: 0.85)
    s.add({ p in ellipsoid(V3(0, 1.36, 0.14), V3(0.4, 0.42, 0.27))(p) + 0.02 * sin(atan2(p.x, p.y - 1.36) * 18) }, 0x9b4a2c, k: 0.06, rough: 0.9)
    s.add(ellipsoid(V3(0, 1.36, 0.32), V3(0.24, 0.25, 0.2)), L, k: 0.03, rough: 0.85)
    s.add(both(sphere(V3(0.065, 1.27, 0.49), 0.085)), 0xe0a070, k: 0.05, rough: 0.85)
    s.add(ellipsoid(V3(0, 1.335, 0.555), V3(0.045, 0.03, 0.03)), 0x3a1c14, k: 0.01, rough: 0.4)
    s.add(both(ellipsoid(V3(0.1, 1.43, 0.48), V3(0.035, 0.035, 0.025))), GOLD, k: 0.008, rough: 0.3, metal: 0.8)
    s.add(both(ellipsoid(V3(0.22, 1.63, 0.2), V3(0.08, 0.09, 0.05))), L, k: 0.03, rough: 0.85)
    s.add(torus(V3(0, 1.02, 0.18), 0.26, 0.04, rot(24, V3(1, 0, 0))), GOLD, rough: 0.35, metal: 0.8)
    carve(s, 0.014, 6)
    return s.build()
}

// MARK: Pick-ups
func scarab() -> Mesh { // coin: golden disc with raised beetle, faces +z, r≈0.3
    let s = Sculpt("scarab", V3(-0.34, -0.34, -0.12), V3(0.34, 0.34, 0.14), 0.011)
    let disc: (Float, Float) -> SDF = { r, h in { p in let d = SIMD2(simd_length(SIMD2(p.x, p.y)) - r + 0.015, abs(p.z) - h + 0.015); return min(d.max(), 0) + simd_length(simd_max(d, .zero)) - 0.015 } }
    s.add(disc(0.3, 0.04), 0xffc53a, rough: 0.25, metal: 0.95)
    s.cut({ p in max(disc(0.245, 0.2)(p), 0.024 - abs(p.z)) }, 0xe89b1c, k: 0.01)
    for f in [Float(1), -1] {
        s.add(ellipsoid(V3(0, -0.03, 0.035 * f), V3(0.1, 0.13, 0.05)), 0xffc53a, k: 0.01, rough: 0.2, metal: 0.95)
        s.add(ellipsoid(V3(0, 0.115, 0.033 * f), V3(0.06, 0.045, 0.036)), 0xffc53a, k: 0.01, rough: 0.2, metal: 0.95)
        for (y, e) in [(0.05, 0.1), (-0.03, -0.02), (-0.09, -0.14)] as [(Float, Float)] { s.add(both(cone(V3(0.08, y, 0.03 * f), V3(0.17, e + 0.03, 0.03 * f), 0.018, 0.013)), 0xffc53a, k: 0.01, rough: 0.2, metal: 0.95) }
        s.cut({ p in max(abs(p.x) - 0.007, max(p.y - 0.05, 0.03 - p.z * f)) }, 0xb86f08, k: 0.004)
    }
    return s.build()
}
func ankh() -> Mesh {
    let s = Sculpt("ankh", V3(-0.36, -0.5, -0.1), V3(0.36, 0.52, 0.1), 0.0115)
    s.add({ p in let q = SIMD2(p.x * (1 + max(0, 0.3 - p.y) * 0.9), (p.y - 0.24) * 0.82); return simd_length(SIMD2(abs(simd_length(q) - 0.14) - 0.02, p.z)) - 0.042 }, GOLD, rough: 0.2, metal: 0.95)
    s.add(box(V3(0, -0.21, 0), V3(0.05, 0.23, 0.045), 0.03), GOLD, k: 0.03, rough: 0.2, metal: 0.95)
    s.add(box(V3(0, 0.03, 0), V3(0.24, 0.05, 0.045), 0.03), GOLD, k: 0.03, rough: 0.2, metal: 0.95)
    s.add(sphere(V3(0, 0.03, 0.03), 0.055), TURQ, rough: 0.15)
    return s.build()
}
func heart() -> Mesh {
    let s = Sculpt("heart", V3(-0.4, -0.42, -0.22), V3(0.4, 0.38, 0.22), 0.015)
    s.add(both(cone(V3(0.13, 0.1, 0), V3(0.0, -0.2, 0), 0.17, 0.06)), 0xff3b4e, k: 0.05, rough: 0.2); return s.build()
}
func scroll() -> Mesh {
    let s = Sculpt("scroll", V3(-0.42, -0.3, -0.12), V3(0.42, 0.3, 0.12), 0.012)
    s.add(box(.zero, V3(0.27, 0.2, 0.012), 0.008), 0xf6e2b0, rough: 0.9)
    s.shade { p, c in abs(p.x) < 0.22 && abs(p.y) < 0.16 && noise(V3(p.x * 34, (p.y * 18).rounded() * 7, 1)) > 0.52 && abs((p.y * 18) - (p.y * 18).rounded()) < 0.3 ? hex(0x8a5a2b) : c }
    for y in [0.2, -0.2] as [Float] {
        s.add(cone(V3(-0.27, y, 0.02), V3(0.27, y, 0.02), 0.048, 0.048), 0xeed193, rough: 0.9)
        s.add(both(cone(V3(0.3, y, 0.02), V3(0.36, y, 0.02), 0.03, 0.045)), GOLD, rough: 0.25, metal: 0.9)
    }
    return s.build()
}
func eyeOfHorus() -> Mesh { // magnet
    let s = Sculpt("eye_horus", V3(-0.46, -0.4, -0.1), V3(0.46, 0.34, 0.12), 0.0115)
    func bar(_ a: V3, _ b: V3, _ r: Float = 0.034) { s.add({ p in max(cone(a, b, r, r * 0.7)(p), abs(p.z) - 0.045) }, 0x1b9ad6, k: 0.012, rough: 0.2, metal: 0.3) }
    s.add({ p in max(max(simd_length(p * V3(1, 1, 0) - V3(0, -0.22, 0)) - 0.37, simd_length(p * V3(1, 1, 0) - V3(0, 0.24, 0)) - 0.37), abs(p.z) - 0.05) }, 0x1b9ad6, rough: 0.2, metal: 0.3)
    s.add({ p in max(max(simd_length(p * V3(1, 1, 0) - V3(0, -0.22, 0)) - 0.33, simd_length(p * V3(1, 1, 0) - V3(0, 0.24, 0)) - 0.33), abs(p.z) - 0.058) }, 0xffffff, rough: 0.3)
    s.add(ellipsoid(V3(0, 0.01, 0), V3(0.09, 0.09, 0.08)), 0x101522, rough: 0.1)
    bar(V3(-0.36, 0.17, 0), V3(-0.05, 0.27, 0)); bar(V3(-0.05, 0.27, 0), V3(0.33, 0.14, 0))
    bar(V3(-0.02, -0.12, 0), V3(-0.04, -0.33, 0)); bar(V3(0.1, -0.1, 0), V3(0.26, -0.28, 0)); bar(V3(0.26, -0.28, 0), V3(0.35, -0.2, 0)); bar(V3(0.24, 0.0, 0), V3(0.4, -0.02, 0))
    return s.build()
}
func wing() -> Mesh { // right falcon wing, pivot at shoulder, extends +x
    var m = Mesh(name: "wing")
    let cols = [hex(GOLD), hex(LAPIS), hex(TURQ), hex(RED)]
    for (row, n) in [(0, 11), (1, 9), (2, 7)] {
        for i in 0..<n {
            let t = Float(i) / Float(n - 1), len = (1.0 - 0.27 * Float(row)) * (0.42 + 0.62 * sin(t * 1.9 + 0.35)), w: Float = 0.062
            let base = V3(0.05 + t * 0.62, 0.05 + 0.2 * sin(t * 2.4), Float(row) * 0.016)
            let ang = mixf(-1.45, 0.18, t), dir = V3(cos(ang), sin(ang), 0), side = V3(-dir.y, dir.x, 0)
            var a: [V3] = [], b: [V3] = []
            for k in 0...6 { let u = Float(k) / 6, hw = w * (0.6 + 0.5 * u) * (u > 0.8 ? sqrt(max(0, 1 - pow((u - 0.8) / 0.2, 2))) + 0.02 : 1); let c = base + dir * len * u + V3(0, 0, -0.06 * u * u); a.append(c + side * hw); b.append(c - side * hw) }
            let c0 = cols[(row * 2 + 1) % 4], c1 = cols[row == 0 ? 0 : (row == 1 ? 2 : 0)]
            m.ribbon(a, b, { $0 > 0.72 ? c1 : c0 }, rough: 0.35)
        }
    }
    let s = Sculpt("arm", V3(-0.1, -0.1, -0.1), V3(0.85, 0.4, 0.12), 0.016)
    s.add(cone(V3(0, 0.03, 0.03), V3(0.33, 0.24, 0.04), 0.06, 0.05), GOLD, rough: 0.25, metal: 0.8)
    s.add(cone(V3(0.33, 0.24, 0.04), V3(0.7, 0.24, 0.02), 0.05, 0.025), GOLD, k: 0.02, rough: 0.25, metal: 0.8)
    m.append(s.build())
    return m
}

// MARK: Plants
func palm() -> Mesh { // ~5 m
    let s = Sculpt("palm", V3(-0.6, -0.1, -0.6), V3(1.1, 5.0, 0.6), 0.045)
    var prev = V3.zero
    for i in 1...12 { let t = Float(i) / 12, p = V3(0.55 * t * t, 4.4 * t, 0.1 * sin(t * 3)); s.add(cone(prev, p, mixf(0.24, 0.13, t) * 0.92, mixf(0.24, 0.13, t) * 1.12), 0xa9733f, k: 0.01, rough: 0.95); prev = p }
    s.shade { p, c in c * (0.75 + 0.4 * noise(V3(p.x * 14, p.y * 5, p.z * 14))) }
    let top = V3(0.55, 4.45, 0.01)
    for (x, z) in [(0.12, 0.08), (-0.13, 0.06), (0.02, -0.14)] as [(Float, Float)] { s.add(ellipsoid(top + V3(x, -0.16, z), V3(0.1, 0.13, 0.1)), 0xc9702a, rough: 0.7) }
    var m = s.build()
    for ring in 0..<2 {
        for i in 0..<9 {
            let a = Float(i) / 9 * 2 * .pi + Float(ring) * 0.35, len: Float = ring == 0 ? 2.1 : 1.6, up: Float = ring == 0 ? 0.55 : 1.25
            let d = V3(cos(a), 0, sin(a)), side = V3(-d.z, 0, d.x)
            var mid: [V3] = []
            for k in 0...9 { let u = Float(k) / 9; mid.append(top + d * len * u * (1 - 0.12 * u) + V3(0, up * u - (ring == 0 ? 1.95 : 1.9) * u * u, 0)) }
            for sgn in [Float(1), -1] {
                // serrated leaflets
                for k in 1..<18 {
                    let u = Float(k) / 18, f = u * 9, i0 = Int(f), c = mid[i0] + (mid[min(i0 + 1, 9)] - mid[i0]) * (f - Float(i0))
                    let tan = simd_normalize(mid[min(i0 + 1, 9)] - mid[i0]), l = 0.62 * sin(Float.pi * min(1, u * 0.86 + 0.14)) + 0.08
                    let tip = c + (side * sgn * 0.8 + tan * 0.75) * l + V3(0, -0.22 * l, 0)
                    let half = tan * 0.062, m0 = (c + tip) / 2 + V3(0, 0.05, 0)
                    m.ribbon([c - half, m0 - half * 1.15, tip], [c + half, m0 + half * 1.15, tip + tan * 0.004], { t in mix3(hex(ring == 0 ? 0x3f8a2e : 0x5aa838), hex(0x93cc4e), t * 0.8) }, rough: 0.6)
                }
            }
            m.ribbon(mid.map { $0 - side * 0.02 + V3(0, 0.012, 0) }, mid.map { $0 + side * 0.02 + V3(0, 0.012, 0) }, { _ in hex(0x9dbb52) })
        }
    }
    m.name = "palm"; return m
}
func mix3(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
func reeds() -> Mesh {
    var m = Mesh(name: "reeds")
    for i in 0..<26 {
        let a = hash3(Int32(i), 1, 0) * 6.28, r = hash3(Int32(i), 2, 0) * 0.5, h = 0.7 + hash3(Int32(i), 3, 0) * 0.9, b = V3(cos(a) * r, 0, sin(a) * r)
        let lean = V3(cos(a), 0, sin(a)) * 0.35 * h, s = V3(-sin(a), 0, cos(a)) * 0.022
        var l: [V3] = [], q: [V3] = []
        for k in 0...5 { let u = Float(k) / 5, c = b + V3(0, h * u, 0) + lean * u * u, w = s * (1.15 - u); l.append(c - w); q.append(c + w) }
        m.ribbon(l, q, { mix3(hex(0x3d7a35), hex(0xa2c65a), $0) })
        if i % 3 == 0 { // papyrus umbrella
            let t = b + V3(0, h, 0) + lean
            for k in 0..<10 { let e = Float(k) / 10 * 6.28, d = V3(cos(e), 0.75, sin(e)) * 0.17, o = V3(-sin(e), 0, cos(e)) * 0.012; m.ribbon([t - o * 0.3, t + d - o], [t + o * 0.3, t + d + o], { mix3(hex(0x6fae45), hex(0xdbe07a), $0) }) }
        }
    }
    return m
}
func flowers() -> Mesh { // lotus cluster
    var m = Mesh(name: "flowers")
    for f in 0..<4 {
        let b = V3([0, 0.32, -0.28, 0.08][f], 0, [0, 0.14, 0.18, -0.3][f]), h: Float = [0.42, 0.3, 0.34, 0.26][f], t = b + V3(0.02, h, 0.02)
        m.ribbon([b - V3(0.012, 0, 0), t - V3(0.012, 0, 0)], [b + V3(0.012, 0, 0), t + V3(0.012, 0, 0)], { _ in hex(0x4d8d3a) })
        for r in 0..<2 { for k in 0..<8 {
            let e = (Float(k) + Float(r) * 0.5) / 8 * 6.28, d = V3(cos(e), 0, sin(e)), s = V3(-d.z, 0, d.x), o: Float = r == 0 ? 0.15 : 0.08
            let mid = t + d * o * 0.7 + V3(0, 0.07, 0), tip = t + d * o * 1.1 + V3(0, r == 0 ? 0.13 : 0.17, 0)
            m.ribbon([t, mid - s * 0.035, tip], [t + s * 0.004, mid + s * 0.035, tip + s * 0.002], { mix3(hex(f % 2 == 0 ? 0xffe7f0 : 0xe6ecff), hex(f % 2 == 0 ? 0xff77a8 : 0x5d8bff), $0) }, rough: 0.5)
        } }
        for k in 0..<4 { let e = Float(k) * 1.6 + Float(f), d = V3(cos(e), 0, sin(e)), s = V3(-d.z, 0, d.x) * 0.045; m.ribbon([b, b + d * 0.14 + V3(0, 0.12, 0) - s, b + d * 0.3 + V3(0, 0.1, 0)], [b + s * 0.1, b + d * 0.14 + V3(0, 0.12, 0) + s, b + d * 0.3 + V3(0, 0.1, 0) + s * 0.1], { mix3(hex(0x3d7a35), hex(0x86bd4c), $0) }) }
    }
    return m
}
func bush() -> Mesh {
    var m = Mesh(name: "bush")
    for i in 0..<46 {
        let a = hash3(Int32(i), 5, 0) * 6.28, e = 0.25 + hash3(Int32(i), 6, 0) * 1.2, l = 0.35 + hash3(Int32(i), 7, 0) * 0.35
        let d = V3(cos(a) * cos(e), sin(e), sin(a) * cos(e)), s = V3(-sin(a), 0, cos(a)) * 0.05
        m.ribbon([V3.zero, d * l * 0.5 - s, d * l], [s * 0.1, d * l * 0.5 + s, d * l + s * 0.06], { mix3(hex(0x3f6f2f), hex(0x9cc152), $0) })
    }
    return m
}

// MARK: Props
func lathe(_ prof: [(Float, Float)]) -> SDF { // smooth radius profile over height
    { p in
        let r = simd_length(SIMD2(p.x, p.z)), y = p.y
        var rad = prof[0].1
        for i in 1..<prof.count where y >= prof[i - 1].0 { rad = mixf(prof[i - 1].1, prof[i].1, smooth(prof[i - 1].0, prof[i].0, y)) }
        return max(r - rad, max(prof[0].0 - y, y - prof.last!.0)) * 0.7
    }
}
func pot() -> Mesh {
    let s = Sculpt("pot", V3(-0.42, -0.02, -0.42), V3(0.42, 1.02, 0.42), 0.0155)
    s.add(lathe([(0, 0.15), (0.15, 0.27), (0.45, 0.35), (0.7, 0.22), (0.82, 0.15), (0.95, 0.21)]), 0xc8683a, rough: 0.55)
    s.cut(sphere(V3(0, 1.02, 0), 0.15), 0x4a2014)
    s.shade { p, c in
        if p.y > 0.4 && p.y < 0.56 { return abs(abs((atan2(p.x, p.z) * 14 / 6.2832 - (atan2(p.x, p.z) * 14 / 6.2832).rounded())) * 2 - (p.y - 0.4) / 0.16) < 0.28 ? hex(0xf8e6bd) : hex(LAPIS) }
        if (p.y > 0.36 && p.y < 0.4) || (p.y > 0.56 && p.y < 0.6) || p.y > 0.88 { return hex(GOLD) }
        return c * (0.9 + 0.2 * noise(p * V3(4, 30, 4)))
    }
    return s.build()
}
func potBroken() -> Mesh {
    let s = Sculpt("pot_broken", V3(-0.42, -0.02, -0.42), V3(0.42, 0.7, 0.42), 0.017)
    s.add({ p in let o = lathe([(0, 0.15), (0.15, 0.27), (0.45, 0.35), (0.7, 0.22)])(p); return max(max(o, -(o + 0.045)), p.y - 0.38 - 0.13 * sin(atan2(p.x, p.z) * 5)) }, 0xc8683a, rough: 0.6); return s.build()
}
func brazier() -> Mesh { // standing fire bowl, bowl rim at y≈1.35
    let s = Sculpt("brazier", V3(-0.46, -0.02, -0.46), V3(0.46, 1.5, 0.46), 0.0185)
    s.add(lathe([(0, 0.3), (0.08, 0.28), (0.16, 0.1), (0.95, 0.075), (1.05, 0.14), (1.2, 0.34), (1.38, 0.41)]), 0x9a6a2c, rough: 0.35, metal: 0.8)
    s.cut(ellipsoid(V3(0, 1.4, 0), V3(0.35, 0.16, 0.35)), 0x3a160a)
    for y in [0.3, 0.55, 0.8] as [Float] { s.add(torus(V3(0, y, 0), 0.085, 0.024), GOLD, rough: 0.25, metal: 0.9) }
    s.add(torus(V3(0, 1.38, 0), 0.39, 0.03), GOLD, rough: 0.25, metal: 0.9)
    for i in 0..<9 { let a = Float(i) * 2.4; s.add(sphere(V3(cos(a) * 0.19, 1.31, sin(a) * 0.19), 0.09), i % 2 == 0 ? 0xff7a1e : 0x40180c, rough: 0.9) }
    return s.build()
}
func column() -> Mesh { // painted papyrus column, 6 m
    let s = Sculpt("column", V3(-0.95, -0.03, -0.95), V3(0.95, 6.1, 0.95), 0.042)
    s.add(cylinder(V3(0, 0.15, 0), 0.8, 0.17, 0.05), STONE, rough: 0.9)
    s.add({ p in
        let r = simd_length(SIMD2(p.x, p.z)), y = p.y
        var rad = mixf(0.46, 0.55, smooth(0.3, 1.0, y)); rad = mixf(rad, 0.46, smooth(1.5, 4.4, y)); rad = mixf(rad, 0.8, pow(smooth(4.7, 5.55, y), 1.5))
        return max(r - rad - 0.024 * abs(cos(atan2(p.x, p.z) * 4)), max(0.3 - y, y - 5.6)) * 0.75
    }, STONE, rough: 0.88)
    s.add(box(V3(0, 5.8, 0), V3(0.72, 0.24, 0.72), 0.04), STONE, rough: 0.9)
    s.shade { p, c in
        let y = p.y, a = atan2(p.x, p.z), n = 0.85 + 0.28 * noise(p * 6)
        if y > 4.72 && y < 5.55 { let t = (y - 4.72) / 0.83, l = abs(sin(a * 4)); return (l > t ? hex(0x2f9e7a) : (l > t - 0.22 ? hex(0xf3dc9a) : hex(0xc9452f))) * n }
        if y > 4.35 && y <= 4.72 { return [hex(LAPIS), hex(GOLD), hex(0xc9452f), hex(0xf3dc9a)][Int((y - 4.35) * 11) % 4] * n }
        if y > 0.35 && y < 1.15 { let t = (y - 0.35) / 0.8, l = abs(sin(a * 4)); return (l > t ? hex(0x2f9e7a) * 0.95 : c) * n }
        if y > 2.2 && y < 3.3 { let u = a * 2.6, q = noise(V3((u * 3).rounded(), (y * 9).rounded(), 5)); return (q > 0.6 ? hex(0xa35b34) : c) * n }
        return c * n
    }
    s.warp { p in fbm(p * 4) * 0.025 }
    return s.build()
}
func columnBroken() -> Mesh { // fallen drum lying across the path: jump it. Along x, 2.0 long
    let s = Sculpt("column_fallen", V3(-1.12, -0.02, -0.5), V3(1.12, 0.92, 0.5), 0.022)
    s.add({ p in let q = V3(p.y - 0.42, p.x, p.z), r = simd_length(SIMD2(q.x, q.z)); return max(r - 0.38 - 0.03 * abs(cos(atan2(q.x, q.z) * 4)), abs(q.y) - 1.0 - 0.07 * sin(q.x * 11 + q.z * 9)) * 0.8 }, STONE, rough: 0.9)
    s.shade { p, c in let n = 0.85 + 0.28 * noise(p * 7); return (abs(abs(p.x) - 0.7) < 0.07 ? hex(0xc9452f) : (abs(abs(p.x) - 0.55) < 0.07 ? hex(LAPIS) : c)) * n }
    s.warp { p in fbm(p * 5) * 0.05 }
    return s.build()
}
func lintel() -> Mesh { // hanging beam, slide under. x 2.1 wide, bottom at y=0
    let s = Sculpt("lintel", V3(-1.12, -0.12, -0.36), V3(1.12, 0.9, 0.36), 0.019)
    s.add(box(V3(0, 0.45, 0), V3(1.05, 0.34, 0.27), 0.06), 0x9a6233, rough: 0.8)
    s.warp { p in (noise(V3(p.x * 3, p.y * 26, p.z * 20)) - 0.5) * 0.035 }
    s.shade { p, c in c * (0.7 + 0.5 * noise(V3(p.x * 4, p.y * 34, p.z * 30))) }
    s.add(both(box(V3(0.8, 0.45, 0), V3(0.09, 0.38, 0.31), 0.03)), GOLD, rough: 0.3, metal: 0.85)
    s.add({ p in let q = p - V3(0, 0.45, 0.26); return max(simd_length(SIMD2(q.x, q.y)) - 0.24, abs(q.z) - 0.05) }, TURQ, rough: 0.3)
    s.add({ p in let q = p - V3(0, 0.45, 0.28); return max(abs(simd_length(SIMD2(q.x, q.y)) - 0.24) - 0.03, abs(q.z) - 0.05) }, GOLD, rough: 0.25, metal: 0.9)
    return s.build()
}
func stoneBlock(_ name: String, _ h: V3, _ seed: Float) -> Mesh {
    let s = Sculpt(name, -h - 0.06 + V3(0, h.y, 0), h + 0.06 + V3(0, h.y, 0), h.max() / 22)
    s.add(box(V3(0, h.y, 0), h, 0.09), STONE, rough: 0.9)
    s.warp { p in fbm(p * 3.2 + seed) * 0.09 + (noise(p * 11 + seed) - 0.5) * 0.014 }
    s.shade { p, c in c * (0.84 + 0.3 * noise(p * V3(3, 9, 3) + seed)) }
    return s.build()
}
func blockA() -> Mesh { stoneBlock("block_a", V3(0.5, 0.5, 0.5), 1) }
func blockB() -> Mesh { stoneBlock("block_b", V3(0.95, 0.34, 0.42), 9) }   // low: jump
func blockC() -> Mesh { stoneBlock("block_c", V3(0.8, 1.05, 0.55), 17) }  // tall: dodge
/// Neutral block for the builder, tinted in the game
func blockWhite() -> Mesh {
    let s = Sculpt("block_white", V3(-0.56, -0.06, -0.56), V3(0.56, 1.06, 0.56), 0.055)
    s.add(box(V3(0, 0.5, 0), V3(0.46, 0.485, 0.46), 0.075), 0xffffff, rough: 0.85); s.warp { p in fbm(p * 3 + 4) * 0.045 }
    s.shade { p, c in c * (0.82 + 0.26 * noise(p * V3(3, 9, 3))) }; return s.build()
}
func blockLow() -> Mesh { let k = lodScale; lodScale = 2.6; defer { lodScale = k }; return stoneBlock("block_low", V3(0.5, 0.5, 0.5), 1) }
func sandRock() -> Mesh {
    let s = Sculpt("rock", V3(-1.1, -0.3, -1.1), V3(1.1, 1.2, 1.1), 0.06)
    s.add(ellipsoid(V3(0, 0.2, 0), V3(0.95, 0.65, 0.8)), 0xd99a55, rough: 0.95); s.warp { p in fbm(p * 1.6) * 0.7 + 0.03 * sin(p.y * 22) }; return s.build()
}
func boulder() -> Mesh {
    let s = Sculpt("boulder", V3(repeating: -1.15), V3(repeating: 1.15), 0.045)
    s.add(sphere(.zero, 1), 0xcf9a5c, rough: 0.9); s.warp { p in fbm(p * 2.2) * 0.22 }
    s.shade { p, c in c * (0.75 + 0.5 * noise(p * 4)) }; return s.build()
}
func coffin(_ s: Sculpt, lid: Bool) {
    // Mummiform coffin standing up, y 0...2.2
    let shape: SDF = { p in
        let y = p.y; var w = mixf(0.3, 0.47, smooth(0.1, 1.45, y)); w = mixf(w, 0.27, smooth(1.5, 1.8, y)); w = mixf(w, 0.05, smooth(1.95, 2.3, y))
        let e = simd_length(SIMD2(p.x / w, (p.z) / 0.34)) - 1
        return max(e * 0.27, max(0.02 - y, y - 2.2)) * 0.8
    }
    if lid {
        s.add({ p in max(shape(p), -p.z) }, GOLD, rough: 0.32, metal: 0.65)
        let c = V3(0, 1.82, 0.14)
        s.add(ellipsoid(c, V3(0.155, 0.19, 0.2)), GOLD, k: 0.03, rough: 0.25, metal: 0.75)
        s.add(both(ellipsoid(c + V3(0.06, 0.02, 0.18), V3(0.034, 0.018, 0.02))), 0x10131f, rough: 0.2)
        s.add(cone(c + V3(0, 0.02, 0.19), c + V3(0, -0.04, 0.21), 0.014, 0.024), GOLD, k: 0.02, rough: 0.25, metal: 0.75)
        s.add(cone(c + V3(0, -0.16, 0.18), c + V3(0, -0.33, 0.21), 0.024, 0.03), LAPIS, rough: 0.3)
        s.add(both(cone(V3(0.33, 1.3, 0.22), V3(-0.08, 1.42, 0.35), 0.075, 0.06)), GOLD, k: 0.03, rough: 0.25, metal: 0.75)
        s.shade { p, col in
            if p.z < 0.06 { return col }
            if p.y > 1.55 { let q = p - c; if ellipsoid(V3(0, -0.01, 0.1), V3(0.12, 0.17, 0.2))(q) < 0 { return col }; return sin(atan2(q.x, q.y + 0.3) * 24) > 0 ? hex(LAPIS) : col }
            if p.y < 1.2 { let b = Int(p.y * 9); if abs(p.x) < 0.045 { return hex(0xf8e6bd) }; return [hex(LAPIS), col, hex(TURQ), col, hex(RED), col][b % 6] }
            return col
        }
    } else {
        s.add({ p in max(shape(p), p.z) }, 0x7a4a22, rough: 0.6)
        s.cut({ p in shape(p) + 0.05 }, 0x2a160c)
        s.add({ p in max(max(shape(p) - 0.012, -(shape(p) + 0.05)), abs(p.z + 0.02) - 0.03) }, GOLD, rough: 0.3, metal: 0.8)
    }
}
func sarcophagus() -> Mesh { let s = Sculpt("coffin_base", V3(-0.6, -0.02, -0.45), V3(0.6, 2.3, 0.1), 0.022); coffin(s, lid: false); return s.build() }
func coffinLid() -> Mesh { let s = Sculpt("coffin_lid", V3(-0.6, -0.02, -0.06), V3(0.6, 2.3, 0.5), 0.0155); coffin(s, lid: true); return s.build() }
func camel() -> Mesh {
    let s = Sculpt("camel", V3(-0.5, -0.03, -1.3), V3(0.5, 2.45, 1.75), 0.027)
    let C: UInt32 = 0xd9a05b
    s.add(cone(V3(0, 1.25, -0.6), V3(0, 1.28, 0.5), 0.36, 0.33), C, rough: 0.9)
    s.add(ellipsoid(V3(0, 1.62, -0.05), V3(0.26, 0.42, 0.42)), C, k: 0.18, rough: 0.9)
    for z in [-0.68, 0.55] as [Float] { s.add(both(cone(V3(0.2, 1.1, z), V3(0.2, 0.55, z + 0.05), 0.15, 0.085)), C, k: 0.08, rough: 0.9); s.add(both(cone(V3(0.2, 0.55, z + 0.05), V3(0.2, 0.09, z), 0.085, 0.06)), C, k: 0.03, rough: 0.9); s.add(both(ellipsoid(V3(0.2, 0.06, z + 0.04), V3(0.1, 0.06, 0.13))), 0x9b6a38, k: 0.03, rough: 0.9) }
    s.add(cone(V3(0, 1.25, 0.7), V3(0, 1.35, 1.1), 0.2, 0.15), C, k: 0.1, rough: 0.9)
    s.add(cone(V3(0, 1.35, 1.1), V3(0, 2.05, 1.22), 0.15, 0.12), C, k: 0.1, rough: 0.9)
    s.add(ellipsoid(V3(0, 2.13, 1.3), V3(0.15, 0.15, 0.2)), C, k: 0.05, rough: 0.9)
    s.add(cone(V3(0, 2.1, 1.38), V3(0, 2.03, 1.58), 0.105, 0.095), 0xe9bd80, k: 0.05, rough: 0.9)
    s.add(both(cone(V3(0.1, 2.24, 1.2), V3(0.18, 2.34, 1.14), 0.045, 0.02)), C, k: 0.02, rough: 0.9)
    s.add(both(sphere(V3(0.115, 2.18, 1.4), 0.042)), 0x140d08, rough: 0.1)
    s.add(both({ p in max(sphere(V3(0.112, 2.19, 1.395), 0.056)(p), 2.195 - p.y) }), 0xb98347, rough: 0.9)
    s.paint({ p in max(abs(p.y - 1.985 - abs(p.x) * 0.15) - 0.008, 1.5 - p.z) }, 0x5a331b, soft: 0.006)
    s.add({ p in max(max(min(cone(V3(0, 1.25, -0.6), V3(0, 1.28, 0.5), 0.4, 0.37)(p), ellipsoid(V3(0, 1.62, -0.05), V3(0.3, 0.46, 0.45))(p)), abs(p.z + 0.05) - 0.36), 1.05 - p.y) }, 0xc22f36, k: 0.01, rough: 0.9)
    s.shade { p, c in abs(p.z + 0.05) < 0.4 && p.y > 1.02 && c.y < 0.3 ? (p.y < 1.13 ? hex(GOLD) : (sin(p.z * 34) > 0.55 ? hex(TURQ) : (sin(p.z * 17) > 0.8 ? hex(GOLD) : c))) : c * (0.9 + 0.2 * noise(p * 8)) }
    s.add(torus(V3(0, 2.05, 1.46), 0.115, 0.016, rot(78, V3(1, 0, 0))), 0xc22f36, rough: 0.7)
    return s.build()
}
func boat() -> Mesh { // felucca hull + sail, bow at +z, ~3 m
    let s = Sculpt("boat", V3(-0.6, -0.3, -1.75), V3(0.6, 1.2, 1.75), 0.027)
    let hull: SDF = { p in let z = p.z / 1.55, up = 0.62 * z * z * z * z, w = 0.46 * sqrt(max(0.004, 1 - z * z * 0.96)); let q = SIMD2(p.x / w, (p.y - up - 0.18) / 0.36); return max((simd_length(q) - 1) * 0.22, p.y - up - 0.2, abs(p.z) - 1.52) }
    s.add(hull, 0xb4743a, rough: 0.6); s.cut({ p in let z = p.z / 1.55; return max(hull(p - V3(0, 0.05, 0)) + 0.035, abs(z) - 0.86) }, 0x8a5226)
    s.add(cone(V3(0, 0.75, 1.5), V3(0, 1.08, 1.42), 0.06, 0.09), GOLD, k: 0.05, rough: 0.3, metal: 0.8)
    s.add(cone(V3(0, 0.75, -1.5), V3(0, 1.08, -1.42), 0.06, 0.09), GOLD, k: 0.05, rough: 0.3, metal: 0.8)
    s.shade { p, c in c.z < 0.35 && c.x > 0.6 && p.y > 0.1 + 0.62 * pow(p.z / 1.55, 4) && p.y < 0.17 + 0.62 * pow(p.z / 1.55, 4) ? hex(TURQ) : c * (0.85 + 0.3 * noise(p * V3(20, 30, 3))) }
    var m = s.build()
    let mast = Sculpt("m", V3(-0.15, 0, -0.2), V3(0.15, 3.1, 0.5), 0.03)
    mast.add(cone(V3(0, 0.05, 0.2), V3(0, 2.95, 0.2), 0.045, 0.03), 0x8a5226, rough: 0.7); m.append(mast.build())
    let n = 10
    for i in 0..<n { // billowing striped sail
        let y0 = 0.7 + 2.15 * Float(i) / Float(n), y1 = 0.7 + 2.15 * Float(i + 1) / Float(n)
        func row(_ y: Float) -> [V3] { (0...10).map { k in let u = Float(k) / 10 * 2 - 1, v = (y - 0.7) / 2.15; return V3(u * mixf(0.95, 0.55, v), y, 0.22 + 0.34 * (1 - u * u) * sin(Float.pi * (0.12 + v * 0.8))) } }
        m.ribbon(row(y0), row(y1), { _ in i % 3 == 1 ? hex(0xe2552f) : hex(0xfff3d6) }, rough: 0.85)
    }
    m.name = "boat"; return m
}
func tent() -> Mesh {
    var m = Mesh(name: "tent")
    let n = 8
    for i in 0..<n {
        let a0 = Float(i) / Float(n) * 6.2832 + 0.39, a1 = a0 + 6.2832 / Float(n)
        if i == 1 { continue }
        func line(_ a: Float) -> [V3] { (0...8).map { k in let u = Float(k) / 8; let r = u < 0.5 ? mixf(0.05, 1.45, pow(u * 2, 0.85)) : mixf(1.45, 1.6, (u - 0.5) * 2), y = u < 0.5 ? mixf(2.6, 1.35, pow(u * 2, 1.25)) : mixf(1.35, 0, (u - 0.5) * 2); return V3(cos(a) * r, y, sin(a) * r) } }
        m.ribbon(line(a0), line(a1), { _ in i % 2 == 0 ? hex(0xe2552f) : hex(0xfff0cf) }, rough: 0.9)
    }
    return m
}
func cart() -> Mesh { // mine-cart / treasure sled
    let s = Sculpt("cart", V3(-0.6, -0.02, -0.8), V3(0.6, 0.95, 0.8), 0.02)
    s.add(both(cone(V3(0.38, 0.09, -0.7), V3(0.38, 0.09, 0.7), 0.075, 0.075)), 0x7a4a22, rough: 0.8)
    s.add(box(V3(0, 0.24, 0), V3(0.5, 0.06, 0.62), 0.02), 0xa06a36, rough: 0.8)
    s.add(box(V3(0, 0.58, 0), V3(0.4, 0.29, 0.46), 0.07), STONE, rough: 0.9); s.warp { p in fbm(p * 6) * 0.03 }
    return s.build()
}
func crate() -> Mesh {
    let s = Sculpt("crate", V3(-0.56, -0.02, -0.56), V3(0.56, 1.06, 0.56), 0.02)
    s.add(box(V3(0, 0.5, 0), V3(0.46, 0.46, 0.46), 0.02), 0xb77f45, rough: 0.85)
    s.warp { p in let q = p.y * 6.2; return abs(q - q.rounded()) < 0.07 ? 0.02 : 0 }
    for x in [-0.43, 0.43] as [Float] { for z in [-0.43, 0.43] as [Float] { s.add(box(V3(x, 0.5, z), V3(0.08, 0.5, 0.08), 0.02), 0x8a5226, rough: 0.85) } }
    s.shade { p, c in c * (0.75 + 0.45 * noise(V3(p.x * 6, p.y * 40, p.z * 6))) }
    return s.build()
}
func capstone() -> Mesh { // pyramidion, unit base (±0.5), 0.64 high
    let s = Sculpt("capstone", V3(-0.6, -0.03, -0.6), V3(0.6, 0.75, 0.6), 0.02)
    s.add({ p in max(max(abs(p.x), abs(p.z)) * 0.78 + p.y * 0.62 - 0.39, -p.y) - 0.012 }, 0xffc53a, rough: 0.2, metal: 0.95)
    return s.build()
}
func obelisk() -> Mesh { // 6 m
    let s = Sculpt("obelisk", V3(-0.75, -0.03, -0.75), V3(0.75, 6.2, 0.75), 0.042)
    s.add(box(V3(0, 0.25, 0), V3(0.65, 0.27, 0.65), 0.05), 0xc98a62, rough: 0.8)
    let sh: SDF = { p in let w = 0.4 - 0.026 * p.y; return max(max(abs(p.x), abs(p.z)) - w, max(0.5 - p.y, p.y - 5.3)) }
    s.add(sh, 0xd0835e, rough: 0.6)
    s.add({ p in max(max(abs(p.x), abs(p.z)) * 0.86 + (p.y - 5.3) * 0.36 - 0.225, 5.29 - p.y) }, GOLD, rough: 0.22, metal: 0.95)
    s.shade { p, c in
        guard p.y > 0.7, p.y < 5.2 else { return c }
        let u = abs(p.x) > abs(p.z) ? p.z : p.x
        return abs(u) < 0.2 && noise(V3((u * 17).rounded() * 3, (p.y * 8).rounded() * 3, 2)) > 0.53 ? c * V3(0.55, 0.5, 0.5) : c * (0.9 + 0.2 * noise(p * 9))
    }
    return s.build()
}
func pedestal() -> Mesh { // 1.1 high
    let s = Sculpt("pedestal", V3(-0.75, -0.02, -0.75), V3(0.75, 1.2, 0.75), 0.021)
    s.add(cylinder(V3(0, 0.1, 0), 0.68, 0.11, 0.03), STONE, rough: 0.8); s.add(cylinder(V3(0, 0.27, 0), 0.54, 0.08, 0.03), 0xf3dc9a, rough: 0.8)
    s.add(cylinder(V3(0, 0.62, 0), 0.37, 0.32, 0.02), STONE, rough: 0.8); s.add(cylinder(V3(0, 1.0, 0), 0.5, 0.09, 0.03), GOLD, rough: 0.25, metal: 0.9)
    s.shade { p, c in p.y > 0.36 && p.y < 0.88 && c.z < 0.6 && c.z > 0.3 ? (Int((atan2(p.x, p.z) + 3.2) * 5) % 2 == 0 ? hex(LAPIS) : (Int(p.y * 14) % 2 == 0 ? hex(GOLD) : c)) : c }
    return s.build()
}
func chest() -> Mesh {
    let s = Sculpt("chest", V3(-0.75, -0.02, -0.5), V3(0.75, 1.15, 0.55), 0.018)
    s.add(box(V3(0, 0.32, 0), V3(0.62, 0.32, 0.38), 0.03), 0x8f4f22, rough: 0.6)
    s.cut(box(V3(0, 0.62, 0), V3(0.55, 0.16, 0.31), 0.02), 0x3a1c0c)
    s.add(turned({ p in max(cone(V3(-0.62, 0.0, 0), V3(0.62, 0, 0), 0.36, 0.36)(p), max(-p.y, abs(p.x) - 0.62)) }, rot(-62, V3(1, 0, 0))), 0x8f4f22, rough: 0.6)
    for x in [-0.55, 0, 0.55] as [Float] { s.add(box(V3(x, 0.3, 0), V3(0.05, 0.31, 0.4), 0.015), GOLD, rough: 0.25, metal: 0.9) }
    s.add({ p in let d = ellipsoid(V3(0, 0.56, 0), V3(0.54, 0.19, 0.3))(p); return d + (noise(p * 15) - 0.5) * 0.09 }, 0xffc53a, rough: 0.2, metal: 0.95)
    for (x, z, c) in [(-0.3, 0.12, RED), (0.12, 0.16, TURQ), (0.34, 0.05, LAPIS), (-0.05, -0.05, 0x9b3fd1)] as [(Float, Float, UInt32)] { s.add(sphere(V3(x, 0.72, z), 0.065), c, rough: 0.08) }
    // sit: move lid to the back
    return s.build()
}
func gateArch() -> Mesh { // listening gate: glowing ring stands
    let s = Sculpt("gate", V3(-0.42, -0.02, -0.42), V3(0.42, 3.4, 0.42), 0.03)
    s.add(cylinder(V3(0, 0.12, 0), 0.38, 0.14, 0.04), GOLD, rough: 0.3, metal: 0.85)
    s.add(cone(V3(0, 0.2, 0), V3(0, 2.6, 0), 0.16, 0.13), LAPIS, rough: 0.35); for i in 0..<6 { s.add(torus(V3(0, 0.45 + Float(i) * 0.4, 0), 0.15, 0.035), GOLD, rough: 0.25, metal: 0.9) }
    s.add(sphere(V3(0, 2.95, 0), 0.3), 0xffe27a, k: 0.05, rough: 0.2, metal: 0.3); return s.build()
}

// MARK: Hats (pivot: top of Noar's neck, same space as noar_head)
func hatExplorer() -> Mesh {
    let s = Sculpt("hat_explorer", V3(-0.5, 0.3, -0.52), V3(0.5, 0.75, 0.52), 0.0105)
    let t = rot(-9, V3(1, 0, 0)), c = V3(0, 0.42, -0.02)
    s.add(turned({ p in let q = p - c, r = simd_length(SIMD2(q.x, q.z * 0.95)); return max(r - 0.43, abs(q.y - 0.5 * max(0, r - 0.3) * abs(q.x) * 2.4) - 0.014) - 0.008 }, t, c), 0xb98a52, rough: 0.9)
    s.add(turned(ellipsoid(c + V3(0, 0.06, 0), V3(0.285, 0.2, 0.28)), t, c), 0xc4965c, k: 0.03, rough: 0.9)
    s.cut(turned(ellipsoid(c + V3(0, 0.29, 0.02), V3(0.05, 0.07, 0.2)), t, c), nil, k: 0.06)
    s.cut(box(V3(0, 0.2, 0), V3(1, 0.17, 1)))
    s.cut(ellipsoid(V3(0, 0.33, -0.01), V3(0.262, 0.22, 0.25)), 0x5a3a1c)
    s.add(turned({ p in let q = p - c; return max(abs(ellipsoid(V3(0, 0.06, 0), V3(0.292, 0.207, 0.287))(q)) - 0.012, abs(q.y - 0.045) - 0.032) }, t, c), 0xb91c1f, rough: 0.7)
    return s.build()
}
func hatPharaoh() -> Mesh {
    let s = Sculpt("hat_pharaoh", V3(-0.46, -0.24, -0.42), V3(0.46, 0.75, 0.46), 0.0085)
    nemes(s, V3(0, 0.3, -0.005), 1.08)
    s.cut(ellipsoid(V3(0, 0.28, 0), V3(0.25, 0.24, 0.24)), nil, k: 0)
    return s.build()
}
func hatFalcon() -> Mesh { // Horus helmet
    let s = Sculpt("hat_falcon", V3(-0.4, 0.05, -0.42), V3(0.4, 0.95, 0.5), 0.009)
    s.add(ellipsoid(V3(0, 0.33, -0.02), V3(0.305, 0.3, 0.3)), LAPIS, rough: 0.35, metal: 0.3)
    s.cut({ p in max(ellipsoid(V3(0, 0.2, 0.26), V3(0.24, 0.23, 0.28))(p), p.y - 0.42) }, nil, k: 0.02)
    s.cut(ellipsoid(V3(0, 0.27, 0), V3(0.272, 0.25, 0.26)), 0x14305f)
    s.cut(box(V3(0, 0.0, 0), V3(1, 0.14, 1)))
    s.add(cone(V3(0, 0.47, 0.22), V3(0, 0.38, 0.41), 0.07, 0.015), GOLD, k: 0.03, rough: 0.25, metal: 0.9)
    s.add(both(ellipsoid(V3(0.13, 0.5, 0.2), V3(0.045, 0.045, 0.04))), 0xffffff, rough: 0.2); s.add(both(sphere(V3(0.14, 0.505, 0.228), 0.024)), 0x101018, rough: 0.1)
    s.add({ p in let q = p - V3(0, 0.76, -0.02); return max(simd_length(SIMD2(q.x, q.y)) - 0.15, abs(q.z) - 0.035) }, 0xe2452a, rough: 0.25)
    s.add({ p in let q = p - V3(0, 0.76, -0.02); return max(abs(simd_length(SIMD2(q.x, q.y)) - 0.15) - 0.018, abs(q.z) - 0.045) }, GOLD, rough: 0.25, metal: 0.9)
    s.shade { p, c in c.z > 0.6 && c.x < 0.3 && sin(p.y * 70 + sin(p.x * 60) * 1.2) > 0.6 ? hex(TURQ) : c }
    return s.build()
}
func hatSun() -> Mesh { // golden sun crown
    let s = Sculpt("hat_sun", V3(-0.42, 0.32, -0.42), V3(0.42, 0.82, 0.42), 0.0095)
    s.add({ p in let q = p - V3(0, 0.45, -0.01), r = simd_length(SIMD2(q.x, q.z)), a = atan2(q.x, q.z); let h = 0.05 + 0.13 * pow(abs(cos(a * 4)), 3) * (1 + 0.45 * max(0, cos(a))); return max(abs(r - 0.268 - q.y * 0.12) - 0.018, max(-q.y - 0.05, q.y - h)) * 0.7 }, GOLD, rough: 0.2, metal: 0.95)
    for i in 0..<8 { let a = Float(i) * .pi / 4; s.add(sphere(V3(sin(a) * 0.29, 0.45, cos(a) * 0.29 - 0.01), 0.032), i % 2 == 0 ? 0xe2352a : TURQ, rough: 0.08) }
    return s.build()
}
func amulet() -> Mesh { // the Sun Amulet: six coloured wedges join into this
    let s = Sculpt("amulet", V3(-0.62, -0.62, -0.16), V3(0.62, 0.62, 0.16), 0.0135)
    s.add({ p in let r = simd_length(SIMD2(p.x, p.y)), a = atan2(p.y, p.x); return max(r - 0.45 - 0.11 * pow(abs(cos(a * 6)), 2), abs(p.z) - 0.05) * 0.7 }, 0xffc53a, rough: 0.2, metal: 0.95)
    s.add({ p in max(simd_length(SIMD2(p.x, p.y)) - 0.38, abs(p.z) - 0.085) }, 0xffc53a, rough: 0.2, metal: 0.95)
    s.shade { p, c in let r = simd_length(SIMD2(p.x, p.y)); guard r < 0.35, r > 0.14 else { return c }; let a = (atan2(p.y, p.x) + .pi) / (.pi / 3), f = a - a.rounded(.down); return f < 0.06 || f > 0.94 ? c : [hex(0x23b5d3), hex(0xe8542f), hex(0xf2c230), hex(0x8a4fd0), hex(0x2f6fe0), hex(0x36b56a)][Int(a) % 6] }
    s.add(sphere(.zero, 0.13), 0xfff0a0, rough: 0.1, metal: 0.2)
    return s.build()
}

// MARK: Home — the green hills around Gurrakoc
func pine() -> Mesh { // ~4.6 m
    let s = Sculpt("pine", V3(-1.4, -0.1, -1.4), V3(1.4, 4.8, 1.4), 0.07)
    s.add(cone(V3(0, -0.1, 0), V3(0, 1.4, 0), 0.17, 0.13), 0x7a5230, rough: 0.95)
    for i in 0..<5 { let y = 0.75 + Float(i) * 0.76, r = 1.22 - Float(i) * 0.21
        s.add({ p in let a = atan2(p.x, p.z), h = (p.y - y) / 1.15, w = r * (1 - h) * (1 + 0.11 * sin(a * 9 + Float(i) * 1.7)); return max((simd_length(SIMD2(p.x, p.z)) - w) * 0.62, y + 0.1 * sin(a * 9 + Float(i) * 1.7) - p.y, p.y - y - 1.15) }, i % 2 == 0 ? 0x2f7a3c : 0x3a8a44, k: 0.03, rough: 0.85) }
    s.shade { p, c in c * (0.72 + 0.5 * noise(p * 7) + 0.03 * p.y) }
    return s.build()
}
func hay() -> Mesh { // round bale, 1.5 m tall, its round face towards you
    let s = Sculpt("hay", V3(-0.95, -0.05, -0.65), V3(0.95, 1.6, 0.65), 0.028)
    s.add({ p in let r = simd_length(SIMD2(p.x, p.y - 0.75)); return max(r - 0.76, abs(p.z) - 0.52) }, 0xe5b84a, rough: 0.95)
    s.warp { p in (noise(V3(p.x * 9, p.y * 9, p.z * 30)) - 0.5) * 0.05 }
    s.shade { p, c in let r = simd_length(SIMD2(p.x, p.y - 0.75)), a = atan2(p.y - 0.75, p.x), t = r * 9 - a / (2 * .pi); return c * (abs(p.z) > 0.46 ? 0.72 + 0.42 * smooth(0, 0.6, t - t.rounded(.down)) : 0.8 + 0.35 * noise(V3(p.x * 6, p.y * 6, p.z * 40))) }
    return s.build()
}
func sheep() -> Mesh {
    let s = Sculpt("sheep", V3(-0.5, -0.05, -0.75), V3(0.5, 1.15, 0.85), 0.022)
    for x in [-0.17, 0.17] as [Float] { for z in [-0.28, 0.28] as [Float] { s.add(cone(V3(x, 0, z), V3(x, 0.4, z), 0.055, 0.065), 0x4a3a33, rough: 0.8) } }
    for i in 0..<46 { let y = 1 - 2 * (Float(i) + 0.5) / 46, r = (1 - y * y).squareRoot(), a = Float(i) * 2.4; s.add(sphere(V3(r * cos(a) * 0.27, 0.6 + y * 0.22, r * sin(a) * 0.42), 0.13), 0xfbf5e8, k: 0.02, rough: 0.98) }
    s.add(ellipsoid(V3(0, 0.6, 0), V3(0.32, 0.3, 0.46)), 0xfbf5e8, k: 0.02, rough: 0.98)
    s.add(ellipsoid(V3(0, 0.78, 0.56), V3(0.13, 0.17, 0.18)), 0x54423a, k: 0.01, rough: 0.8); s.add(both(turned(ellipsoid(V3(0.17, 0.83, 0.5), V3(0.1, 0.035, 0.05)), rot(-18, V3(0, 0, 1)), V3(0.17, 0.83, 0.5))), 0x54423a, k: 0.01, rough: 0.8)
    s.add(sphere(V3(0, 0.95, 0.5), 0.12), 0xfbf5e8, k: 0.03, rough: 0.98)
    s.add(both(sphere(V3(0.085, 0.83, 0.68), 0.034)), 0xffffff, rough: 0.2); s.add(both(sphere(V3(0.09, 0.83, 0.703), 0.018)), 0x15100c, rough: 0.2)
    return s.build()
}
func plane() -> Mesh { // chubby little airliner, nose at +z, ~4.6 m
    let s = Sculpt("plane", V3(-2.5, -0.8, -2.5), V3(2.5, 1.9, 2.5), 0.026)
    s.add({ p in let z = p.z / 2.2, r = 0.62 * (1 - pow(max(0, z), 4) * 0.95) * (1 - pow(max(0, -z), 1.8) * 0.72); return max((simd_length(SIMD2(p.x, p.y - 0.12 * max(0, -z) * 2)) - max(0.03, r)) * 0.8, abs(p.z) - 2.2) }, 0xffffff, rough: 0.3)
    s.add(sphere(V3(0, 0, 1.92), 0.32), 0xffffff, k: 0.18, rough: 0.3)
    s.add(both({ p in let u = p.x / 2.3; return max(abs(p.y + 0.16 - 0.16 * u) - (0.085 - 0.04 * u), abs(p.z - 0.15 + 0.75 * u) - (0.62 - 0.3 * u), p.x - 2.3) * 0.8 }), 0xf0f3f8, k: 0.05, rough: 0.3)
    s.add(both({ p in let u = p.x / 0.95; return max(abs(p.y - 0.36) - 0.045, abs(p.z + 1.85 + 0.3 * u) - (0.3 - 0.1 * u), p.x - 0.95) * 0.8 }), RED, k: 0.03, rough: 0.35)
    s.add({ p in let u = (p.y - 0.3) / 1.2; return max(abs(p.x) - 0.05, abs(p.z + 1.75 + 0.4 * u) - (0.42 - 0.2 * u), p.y - 1.5, 0.2 - p.y) * 0.8 }, RED, k: 0.03, rough: 0.35)
    s.add(both({ p in let q = p - V3(1.05, -0.42, 0.15); return max(simd_length(SIMD2(q.x, q.y)) - 0.2, abs(q.z) - 0.4) }), GOLD, k: 0.02, rough: 0.35)
    s.shade { p, c in
        if abs(p.x) > 0.3, abs(p.x) < 0.75, p.y > 0.08, p.y < 0.3, p.z > -1.35, p.z < 1.25 { let t = (p.z + 1.4) / 0.33, f = t - t.rounded(.down); if f > 0.25, f < 0.75 { return hex(0x2a5f94) } }
        if p.z > 1.45, p.y > 0.2, p.z < 1.95 { return hex(0x244f7c) }
        return p.y < -0.12 && p.y > -0.24 && abs(p.x) < 0.66 ? hex(RED) : c }
    return s.build()
}
func timber() -> Mesh { // felled tree across one lane
    let s = Sculpt("timber", V3(-1.1, -0.05, -0.5), V3(1.1, 0.85, 0.5), 0.022)
    s.add({ p in max(simd_length(SIMD2(p.y - 0.34, p.z)) - 0.34, abs(p.x) - 0.94) }, 0x8a5c34, rough: 0.95)
    s.add(cone(V3(0.35, 0.6, 0.05), V3(0.42, 0.78, 0.1), 0.07, 0.06), 0x8a5c34, k: 0.03, rough: 0.95)
    s.warp { p in abs(p.x) < 0.9 ? (noise(V3(p.x * 4, p.y * 20, p.z * 20)) - 0.5) * 0.06 : 0 }
    s.shade { p, c in let r = simd_length(SIMD2(p.y - 0.34, p.z)); return abs(p.x) > 0.915 ? (sin(r * 70) > 0.2 ? hex(0xe2b878) : hex(0xc9965a)) : c * (0.7 + 0.5 * noise(V3(p.x * 4, p.y * 18, p.z * 18))) }
    return s.build()
}
func cloud() -> Mesh {
    let s = Sculpt("cloud", V3(-2.2, -0.7, -1.2), V3(2.2, 1.3, 1.2), 0.07)
    for (x, y, z, r) in [(-1.2, 0, 0, 0.6), (-0.45, 0.28, 0.1, 0.8), (0.45, 0.2, -0.15, 0.85), (1.25, -0.05, 0.1, 0.6), (0.1, -0.1, 0.4, 0.65)] as [(Float, Float, Float, Float)] { s.add(sphere(V3(x, y, z), r), 0xffffff, k: 0.2, rough: 1) }
    return s.build()
}
