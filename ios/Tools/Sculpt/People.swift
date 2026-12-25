// The people: natural proportions, real faces, hair, hands and clothes. Units are metres.
// Roughness doubles as a material tag for the game's shader: skin 0.5, hair 0.62, cloth 0.9.
import Foundation
import simd

let rSkin: Float = 0.5, rHair: Float = 0.62, rCloth: Float = 0.9
enum Cut { case quiff, crop, side, slick, buzz, curls, receding, bald, plis, long, wavy, bob, bun, tousled, fringe, fade }
enum Whiskers { case none, stubble, short, full, moustache, goatee }
enum Part { case all, top, pants, shoes } // Noar's wardrobe is sculpted piece by piece
enum Leg { case slim, wide, cargo, shorts }
enum Kicks { case plain, runner, high }
enum Top { case hoodie, tee, polo, shirt, vest, blouse, cardigan }

struct Look {
    var name: String, age: Float, height: Float
    var woman = false, girth: Float = 1, belly: Float = 0
    var skin: UInt32 = 0xe3ad8b, hair: UInt32 = 0x2c1d14, iris = "brown"
    var cut = Cut.crop, beard = Whiskers.none, brow: Float = 1
    var jaw: Float = 1, nose: Float = 1, noseW: Float = 1, cheek: Float = 1, lips: Float = 1, wide: Float = 1, long: Float = 1, smile: Float = 1
    var eyeS: Float = 1, vol: Float = 1, gap: Float = 1, eyes: Float = 1, ears: Float = 1, lines: Float = 1, ruddy: Float = 1, part: Float = -0.012, sweep: Float = 0, fore: Float = 0, browC: UInt32? = nil // size of the eyes, thickness of the hair, how far the lips are apart, how open the eyes are, how far the ears stick out, wrinkles, red cheeks, parting, hair across the forehead, height of the forehead
    var top = Top.tee, topC: UInt32 = 0x2b2f3a, trim: UInt32 = 0x1d2029, under: UInt32 = 0xf2efe6, pants: UInt32 = 0x35435c, shoe: UInt32 = 0xf0f0ee, sole: UInt32 = 0xffffff
    var sleeves = false, tattoo = false, glasses = false, earrings = false, watch = false
    var loose: Float = 0, leg = Leg.slim, kicks = Kicks.plain, plaid = false, print = false // oversized tops, cut of the trousers, sneakers
    var child: Bool { age < 13 }
}

/// Joint positions, shared with the game through people.json
struct Rig {
    let hip: Float, neck: Float, shoulderX: Float, shoulderY: Float, upper: Float, fore: Float, legX: Float, thigh: Float, shin: Float, head: Float, s: Float, w: Float, T: Float
    init(_ l: Look) {
        let a = l.age, H = l.height
        head = a < 4 ? 1.04 : a < 13 ? 1.19 : l.woman ? 1.29 : 1.32
        neck = H - 0.238 * head; s = neck / 1.52
        hip = neck * (a < 4 ? 0.545 : a < 13 ? 0.585 : 0.605); T = (neck - hip) / 0.6
        w = s * l.girth * (a < 4 ? 1.36 : a < 13 ? 1.12 : l.woman ? 0.93 : 1.04)
        shoulderX = (l.woman ? 0.146 : 0.17) * (l.child ? s * 1.06 : w); shoulderY = neck - 0.098 * T
        upper = 0.288 * s * (a < 4 ? 0.88 : 1); fore = 0.25 * s * (a < 4 ? 0.88 : 1)
        legX = 0.09 * w; let leg = hip - 0.02 * s - 0.075 * s; thigh = leg * 0.51; shin = leg * 0.49
    }
    static let abduct: Float = 0.72 // arms are sculpted held away from the body
}
let EY: Float = 0.124 // eye line above the top of the neck

func gauss(_ x: Float, _ s: Float) -> Float { exp(-x * x / (2 * s * s)) }
/// Piecewise-smooth curve through points
private func curve(_ pts: [(Float, Float)], _ x: Float) -> Float {
    if x <= pts[0].0 { return pts[0].1 }
    for i in 1..<pts.count where x < pts[i].0 { return mixf(pts[i - 1].1, pts[i].1, smooth(pts[i - 1].0, pts[i].0, x)) }
    return pts.last!.1
}
func sun(_ a: Float, _ b: Float, _ k: Float) -> Float { let h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * 0.25 }

func neckR(_ l: Look) -> Float { (l.age < 4 ? 0.036 : l.child ? 0.037 : l.woman ? 0.0425 : 0.0535) }
func eyeR(_ l: Look) -> Float { l.eyeS * (l.age < 4 ? 0.0212 : l.age < 13 ? 0.0188 : l.woman ? 0.0172 : 0.0160) }
func personHead(_ l: Look, hair: Bool = true, name: String? = nil) -> Mesh {
    let kid = l.child, tot = l.age < 4, old = smooth(38, 72, l.age) * l.lines, E = EY
    let low: Float = (tot ? 0.74 : kid ? 0.8 : l.woman ? 0.93 : 1) * l.long, full: Float = (tot ? 1.75 : kid ? 1.35 : 1) * l.cheek
    let s = Sculpt(name ?? l.name + "_head", V3(-0.13, -0.05, -0.16), V3(0.13, 0.27, 0.13), 0.0013); s.aoRadius = 0.017; s.aoStrength = 0.6
    let hangs = [.long, .wavy, .bob].contains(l.cut), f = lodScale
    s.axes = (axis(-0.125, 0.125, -0.052, 0.052, 0.0015 * f, 0.0036 * f), axis(hangs ? -0.17 : -0.05, 0.285, 0.035, 0.15, 0.0015 * f, 0.0036 * f), axis(-0.165, 0.125, 0.06, 0.112, 0.0015 * f, 0.004 * f))
    // below the eyes a child's face is shorter
    func q(_ p: V3) -> V3 { p.y < E ? V3(p.x, E + (p.y - E) / low, p.z) : p }
    let W = l.wide, jw = l.jaw * (l.woman ? 0.82 : tot ? 0.55 : kid ? 0.66 : 1)
    let cran = ellipsoid(V3(0, 0.142, -0.018), V3(0.077 * W, 0.096, 0.097)), fore = ellipsoid(V3(0, 0.156, 0.016), V3(0.064 * W, 0.06, 0.067))
    let face = ellipsoid(V3(0, E - 0.036, 0.02), V3(0.0605 * W, 0.078, 0.067)), bone = both(sphere(V3(0.040 * W, E - 0.021, 0.05), 0.0265))
    let fat = both(sphere(V3(0.036 * W, E - 0.05, 0.052), 0.0225 + 0.006 * (full - 1))), jawS = both(cone(V3(0.053 * W * (0.6 + 0.4 * jw), E - 0.064, -0.006), V3(0.019, E - 0.097, 0.06), 0.0165 * jw, 0.0165 * jw))
    let chin = ellipsoid(V3(0, E - 0.097, 0.0715), V3(0.021 * jw, 0.016, 0.0145 * jw)), muzzle = ellipsoid(V3(0, E - 0.058, 0.056), V3(0.035, 0.028, 0.0335))
    let ridge = both(cone(V3(0.012, E + 0.0195, 0.0815), V3(0.045 * W, E + 0.018, 0.065), l.woman || kid ? 0.0055 : 0.0088, 0.006))
    let base: SDF = { p0 in
        let p = q(p0); var d = cran(p); d = sun(d, fore(p), 0.03); d = sun(d, face(p), 0.035); d = sun(d, bone(p), 0.03); d = sun(d, fat(p), 0.03 * full); d = sun(d, jawS(p), 0.034); d = sun(d, chin(p), 0.026); d = sun(d, muzzle(p), 0.022); return sun(d, ridge(p), 0.018)
    }
    let skin = l.skin
    s.add(base, skin, rough: rSkin)
    s.add(cone(V3(0, 0.05, -0.012), V3(0, -0.03, -0.02), neckR(l), neckR(l)), skin, k: 0.03, rough: rSkin)
    // ears
    let ear = turned(ellipsoid(V3(0.0775 * W, E - 0.013, -0.013), V3(0.0085, 0.032, 0.0195)), rot(-9, V3(1, 0, 0)), V3(0.0775, E - 0.013, -0.013))
    func out(_ d: @escaping SDF) -> SDF { l.ears == 1 ? d : turned(d, rot(-16 * (l.ears - 1), V3(0, 1, 0)), V3(0.074 * W, E, 0.002)) }
    s.add(both(out(turned(ear, rot(-16, V3(0, 1, 0)), V3(0.074, E, 0.002)))), skin, k: 0.012, rough: rSkin)
    s.cut(both(out(ellipsoid(V3(0.0875 * W, E - 0.007, -0.013), V3(0.0062, 0.0215, 0.0118)))), nil, k: 0.006); s.cut(both(out(ellipsoid(V3(0.084 * W, E - 0.015, -0.003), V3(0.006, 0.0085, 0.006)))), nil, k: 0.004)
    s.add(both(out(cone(V3(0.0825 * W, E + 0.004, -0.018), V3(0.0815 * W, E - 0.022, -0.014), 0.0022, 0.0028))), skin, k: 0.004, rough: rSkin)
    // nose
    let nl = (tot ? 0.45 : kid ? 0.55 : l.woman ? 0.88 : 1) * l.nose, nw = (kid ? 0.84 : l.woman ? 0.86 : 1) * l.noseW, tipZ: Float = 0.0865 + 0.0175 * nl, tipY = E - 0.0345
    s.add({ p in cone(V3(0, E + 0.008, 0.0795 + 0.002 * nl), V3(0, tipY + 0.004, tipZ - 0.0025), 0.0068 * nw, 0.0088 * nw)(q(p)) }, skin, k: 0.014, rough: rSkin)
    s.add({ p in ellipsoid(V3(0, tipY, tipZ - 0.0015), V3(0.0108 * nw, 0.0092, 0.0098))(q(p)) }, skin, k: 0.008, rough: rSkin)
    s.add({ p in both(ellipsoid(V3(0.0118 * nw, tipY - 0.0022, tipZ - 0.0115), V3(0.0072, 0.0070, 0.0098)))(q(p)) }, skin, k: 0.0065, rough: rSkin)
    if l.woman || kid { s.paint({ p in both(ellipsoid(V3(0.0052 * nw, tipY - 0.0085, tipZ - 0.006), V3(0.0024, 0.0022, 0.0045)))(q(p)) }, 0x8c4a3c, soft: 0.0012) } else { s.cut({ p in both(ellipsoid(V3(0.0062 * nw, tipY - 0.0088, tipZ - 0.0075), V3(0.0029, 0.0022, 0.0042)))(q(p)) }, 0xa8685a, k: 0.0025) }
    // eyes: socket, lids around the ball, the almond opening
    let R = eyeR(l), ex: Float = (kid ? 0.0335 : 0.0322) * W, ez = 0.0797 - R - 0.0002, eye = V3(ex, E, ez)
    s.cut(both(ellipsoid(V3(ex, E - 0.001, 0.0965), V3(0.0225 * R / 0.0155, 0.0148 * R / 0.0155, 0.0165))), nil, k: 0.013)
    s.add(both(sphere(eye, R + 0.0026)), skin, k: 0.0075, rough: rSkin)
    let hu: Float = R * (kid ? 0.7 : l.woman ? 0.66 : 0.58) * (1 - 0.14 * old) * l.eyes, hl: Float = R * (kid ? 0.56 : 0.46) * (0.4 + 0.6 * l.eyes), hw = R * 1.02
    func almond(_ p: V3) -> Float { let u = (abs(p.x) - ex) / hw, y = p.y - E - 0.0011 * u * (l.woman ? 1.6 : 1), g = max(0, 1 - u * u); return max(y - hu * pow(g, 0.62), -y - hl * pow(g, 0.75), (abs(u) - 1) * hw) }
    s.warp { p in guard p.z > 0.05 else { return 0 }; let u = (abs(p.x) - ex) / hw, y = p.y - E, g = max(0, 1 - u * u * 0.62).squareRoot(); return 0.0013 * gauss(y - hu * g - 0.0044, 0.0011) * smooth(1.5, 0.8, abs(u)) + (kid ? 0 : 0.0003 + 0.0017 * old) * gauss(y + hl * g + 0.0075 + 0.002 * old, 0.0016) * smooth(1.3, 0.6, abs(u)) }
    s.paint({ p in p.z < 0.05 ? 1 : abs(almond(p)) - 0.0012 }, 0xb87f6c, soft: 0.0012)
    s.paint({ p in p.z < 0.05 || p.y < E - 0.0005 ? 1 : abs(almond(p) - 0.0002) - (l.woman ? 0.0018 : kid ? 0.0013 : 0.0009) }, 0x21140f, soft: 0.0006)
    s.cut(both(sphere(eye, R + 0.0006)), 0xc98d7c, k: 0)
    s.cut({ p in max(almond(p), ez - p.z) }, 0xc98d7c, k: 0.0009)
    // mouth: a natural smile that shows a few teeth
    let M = E - 0.0615, sm = 0.0066 * l.smile, lp = (l.woman ? 1.16 : kid ? 1.08 : 1.02) * l.lips, mw: Float = (tot ? 0.0215 : kid ? 0.0245 : 0.0275)
    let lipC: UInt32 = l.woman ? 0xd07a72 : kid ? 0xdc9086 : 0xc07a6a
    func bow(_ x: Float) -> Float { sm * pow(min(abs(x) / mw, 1.25), 2) }
    func m(_ p0: V3) -> V3 { let p = q(p0); return V3(p.x, p.y - M - bow(p.x), p.z - 0.0042 + 0.34 * p.x * p.x / 0.045) } // lips follow the curve of the teeth
    s.add({ p in both(ellipsoid(V3(0.0075, 0.0052, 0.0862), V3(0.0128, 0.0047 * lp, 0.0068)))(m(p)) }, lipC, k: 0.004, rough: 0.42)
    s.add({ p in both(cone(V3(0.012, 0.0045, 0.0862), V3(mw + 0.0015, 0.0012, 0.0822), 0.0045 * lp, 0.0014))(m(p)) }, lipC, k: 0.004, rough: 0.42)
    s.add({ p in ellipsoid(V3(0, -0.0064, 0.0852), V3(0.0165, 0.0056 * lp, 0.0068))(m(p)) }, lipC, k: 0.004, rough: 0.42)
    s.add({ p in both(cone(V3(0.0125, -0.0056, 0.0848), V3(mw + 0.001, -0.0004, 0.0815), 0.0046 * lp, 0.0014))(m(p)) }, lipC, k: 0.004, rough: 0.42)
    let open = 0.0036 * l.gap
    s.cut({ p in let r = m(p), u = r.x / mw; return max(abs(r.y - 0.0002) - open * max(0, 1 - u * u) - 0.0002, 0.074 - r.z, abs(r.x) - mw) }, 0x96504a, k: 0.0011)
    s.add({ p in let r = m(p); let gap = 0.0005 * gauss(abs((r.x / 0.0062) - (r.x / 0.0062).rounded(.down) - 0.0) < 0.5 ? (r.x / 0.0062) - (r.x / 0.0062).rounded(.down) : 1 - ((r.x / 0.0062) - (r.x / 0.0062).rounded(.down)), 0.06); return max(abs(r.z - 0.0822) - 0.0024 + gap, abs(r.y - 0.0034) - 0.0044, abs(r.x) - mw * 0.86) }, 0xfffaf0, rough: 0.3)
    s.shade { p, c in let r = m(p); return c.x > 0.9 && c.z > 0.8 && abs(r.y) < 0.009 && p.z > 0.05 && abs(p.x) < mw ? V3(2.5, 2.4, 2.2) : c } // teeth stay bright inside the mouth
    // folds of the face, deeper with age
    s.warp { p0 in
        let p = q(p0); guard p.z > 0.02 else { return 0 }; let x = abs(p.x); var d: Float = 0
        let t = sat((E - 0.038 - p.y) / 0.03), nx = mixf(0.0165 * nw, mw + 0.0085, t); d += (kid ? 0.0005 : 0.0009 + 0.0017 * old) * gauss(x - nx, 0.0021) * smooth(E - 0.034, E - 0.041, p.y) * smooth(E - 0.075, E - 0.064, p.y)
        d += 0.0008 * gauss(x, 0.0022) * smooth(E - 0.0425, E - 0.046, p.y) * smooth(E - 0.0545, E - 0.05, p.y)
        d += 0.0013 * gauss(p.y - (E - 0.0785), 0.003) * gauss(x, 0.013)
        if old > 0.05 { d += 0.0009 * old * (0.5 + 0.5 * cos((p.y - E - x * 0.1) * 640 + noise(p * 60) * 2)) * smooth(E + 0.032, E + 0.042, p.y) * smooth(E + 0.076, E + 0.062, p.y) * smooth(0.05, 0.03, x)
            d += 0.0008 * old * (0.5 + 0.5 * cos((p.y - E + (x - 0.05) * 0.7) * 900)) * gauss(x - 0.0535, 0.005) * gauss(p.y - E + 0.002, 0.009) }
        return d
    }
    // skin tone: warmer cheeks, nose and ears, cooler jaw
    s.shade { p0, c in
        guard c.x > 0.5, c.z > 0.25, c.x > c.y else { return c }
        let p = q(p0), x = abs(p.x); var o = c * (0.965 + 0.07 * noise(p * 130))
        let red = l.ruddy * 0.5 * gauss(simd_length(V3(x - 0.042, p.y - E + 0.032, p.z - 0.062)), 0.014) * (kid ? 1.35 : l.woman ? 1.1 : 0.75) + 0.36 * gauss(simd_length(p - V3(0, tipY, tipZ)), 0.011) + 0.3 * smooth(0.072, 0.082, x)
        o = o * (V3.one - V3(0.03, 0.26, 0.27) * red); o = o * (V3.one - V3(0.12, 0.17, 0.12) * gauss(p.y - E + 0.0125, 0.0045) * gauss(x - ex, 0.012) * (0.5 + old) * (p.z > 0.04 ? 1 : 0)); return o
    }
    let H = hex(l.hair), hairC = l.hair
    // beard and moustache
    if l.beard != .none {
        let line: SDF = { p0 in // negative inside the beard
            let p = q(p0), x = abs(p.x), a = atan2(x, p.z + 0.01)
            let topY = curve([(0, E - 0.0765), (0.27, E - 0.0755), (0.37, E - 0.062), (0.44, E - 0.051), (0.58, E - 0.054), (0.8, E - 0.047), (1.1, E - 0.028), (1.4, E + 0.0)], a) + (noise(p * 420) - 0.5) * 0.006
            var d = max(p.y - topY, 0.0 - p.y - (l.beard == .full ? 0.012 : 0.002), -0.004 - p.z)
            let mo = max(abs(p.y - (E - 0.0482) + 0.0050 * pow(x / 0.02, 2)) - (l.beard == .moustache ? 0.0066 : 0.0050) * (1 - 0.35 * x / 0.034), x - (l.beard == .moustache ? 0.037 : 0.033)), side = max(abs(x - 0.0335 - 0.12 * (E - 0.066 - p.y)) - 0.0058, abs(p.y - (E - 0.068)) - 0.017)
            if l.beard == .moustache { d = mo } else if l.beard == .goatee { d = min(mo, side, max(x - 0.027, p.y - (E - 0.079), -0.002 - p.y)) } else { d = min(d, mo) }
            let r = m(p0); return max(d, -(simd_length(SIMD2(r.x / (mw + 0.001), (r.y + 0.0042) / 0.0088)) - 1) * 0.009)
        }
        if l.beard == .stubble { s.paint({ p in line(p) }, mixHex(l.skin, l.hair, 0.42), soft: 0.004) } else {
            let th: Float = l.beard == .full ? 0.0105 : l.beard == .moustache ? 0.0098 : 0.0062
            s.paint({ p in line(p) - 0.0015 }, mixHex(l.skin, l.hair, 0.6), soft: 0.003)
            s.add({ p in let c = noise(V3(p.x * 330, p.y * 95, p.z * 330)), n = noise(V3(p.x * 620, p.y * 170, p.z * 620)); let e = line(p); let mu = p.z > 0.06 && q(p).y > E - 0.064 ? max(th, l.beard == .moustache ? 0.0125 : 0.0085) * (1 - 0.4 * smooth(0.012, 0.034, abs(p.x))) : th; return max(base(p) - mu * smooth(0.002, -0.005, e) + (c - 0.5) * th * 0.62 + (n - 0.5) * 0.0012, e * 0.8) }, hairC, k: 0.0012, rough: rHair)
        }
    }
    // brows made of fine hairs
    let bh: Float = (l.woman ? 0.0021 : kid ? 0.0019 : 0.0031) * l.brow, by = E + (tot ? 0.0265 : kid ? 0.0245 : l.woman ? 0.0225 : 0.0195)
    let browLine: SDF = { p in let x = abs(p.x), u = (x - 0.0115) / 0.0385; return max(abs(p.y - by - 0.0052 * sin(min(max(u, 0), 1) * 2.35) + 0.0035 * u) - bh * (u < 0.55 ? 1 : 1 - (u - 0.55) * 1.7), (abs(u - 0.5) - 0.5) * 0.0385, 0.03 - p.z) }
    s.paint({ p in browLine(p) }, mixHex(l.skin, l.browC ?? l.hair, 0.7), soft: 0.0016)
    s.add({ p in let n = noise(V3(abs(p.x) * 330 + p.y * 420, p.y * 160, 3)); return max(base(p) - 0.0016 - (n - 0.4) * 0.0022, browLine(p) + (noise(V3(p.x * 800, p.y * 300, 1)) - 0.5) * 0.0016) }, l.browC ?? hairC, k: 0.0008, rough: rHair)
    if hair { hairDo(s, l, base, q) } else { s.add({ p in max(base(p) - 0.002, hairline(l, p) + 0.006) }, l.hair, k: 0.001, rough: rHair) }
    if l.glasses {
        s.add(both({ p in let u = p - V3(0.0325 * W, E - 0.002, 0.0925 - abs(p.x) * 0.12), d = simd_length(SIMD2(max(abs(u.x) - 0.0055, 0), max(abs(u.y) - 0.002, 0))) - 0.0175; return simd_length(SIMD2(d, u.z)) - 0.00165 }), 0x17171b, rough: 0.25)
        s.add(cone(V3(-0.0095, E + 0.004, 0.0925), V3(0.0095, E + 0.004, 0.0925), 0.0016, 0.0016), 0x17171b, rough: 0.25)
        s.add(both(cone(V3(0.0555 * W, E + 0.003, 0.0855), V3(0.0785 * W, E + 0.006, -0.008), 0.0018, 0.0018)), 0x17171b, rough: 0.25)
    }
    if l.earrings { s.add(both(sphere(V3(0.0805 * W, E - 0.052, -0.004), 0.0042)), 0xf0c048, rough: 0.2, metal: 0.95) }
    _ = H; return s.build()
}
func mixHex(_ a: UInt32, _ b: UInt32, _ t: Float) -> UInt32 { let c = hex(a) + (hex(b) - hex(a)) * t; return UInt32(c.x * 255) << 16 | UInt32(c.y * 255) << 8 | UInt32(c.z * 255) }

/// Negative where hair grows. Angle 0 is the forehead, pi the nape.
func hairline(_ l: Look, _ p: V3) -> Float {
    let a = abs(atan2(p.x, p.z + 0.012)), E = EY, rec: Float = l.cut == .receding ? 1 : l.woman || l.child ? 0 : smooth(30, 60, l.age) * 0.5, side: Float = l.woman ? E - 0.01 : E - 0.026
    let y = curve([(0, E + 0.073 + 0.012 * rec), (0.35, E + 0.074 + 0.026 * rec), (0.62, E + 0.066 + 0.022 * rec), (0.92, E + 0.04 + 0.012 * rec), (1.16, E + 0.012), (1.34, side), (1.5, side + 0.004), (1.62, E + 0.022), (1.86, E + 0.016), (2.1, E - 0.03), (2.5, E - 0.066), (3.15, E - 0.074)], a)
    let inFront = smooth(1.15, 0.75, a); var low: Float = l.sweep * smooth(-0.02, 0.05, p.x) * smooth(1.3, 0.8, a) - l.fore * inFront
    if l.cut == .fringe { let t = atan2(p.x, p.z + 0.012); low += (0.024 + 0.008 * (noise(V3(t * 34, 2, 5)) - 0.5) + 0.003 * sin(t * 47)) * inFront } // combed forward, uneven tips
    if l.cut == .curls && l.age < 4 { low += (0.020 + 0.022 * (noise(V3(p.x * 70, 1, 9)) - 0.5)) * inFront }
    if l.cut == .fade { low -= 0.004 * inFront; low += 0.01 * gauss(a - 0.98, 0.14) }
    return y - low - p.y + (noise(p * 260) - 0.5) * (l.woman || l.cut == .slick ? 0.0014 : 0.004)
}
private func hairDo(_ s: Sculpt, _ l: Look, _ base: @escaping SDF, _ q: @escaping (V3) -> V3) {
    let E = EY, C = l.hair
    // thickness of the hair at each place, and the way its strands run
    func strands(_ p: V3, _ fx: Float, _ fy: Float, _ fz: Float) -> Float {
        // strands run down and out from the crown
        let a = atan2(p.x, p.z + 0.045), d = simd_length(p - V3(0, 0.236, -0.045)); return (noise(V3(sin(a) * fx, cos(a) * fx, d * fy)) - 0.5) + 0.6 * (noise(V3(sin(a) * fx * 2.6, cos(a) * fx * 2.6, d * fy * 1.6 + 7)) - 0.5) + 0 * fz }
    func shell(_ t: @escaping (V3) -> Float, _ amp: Float, _ f: V3, edge: Float = 0) { s.add({ p in let e = hairline(l, p); let grow = smooth(0.004, l.woman ? -0.05 : l.cut == .slick ? -0.034 : -0.02, e); return max(base(p) - t(p) * (0.12 + 0.88 * grow) - strands(p, f.x, f.y, f.z) * amp * grow, e + edge) }, C, k: 0.0014, rough: rHair) }
    func up(_ p: V3) -> Float { smooth(E + 0.03, E + 0.1, p.y) }
    func front(_ p: V3) -> Float { smooth(-0.02, 0.075, p.z) }
    switch l.cut {
    case .buzz: shell({ _ in 0.0028 }, 0.0016, V3(420, 420, 420))
    case .crop, .plis: shell({ p in 0.0045 + 0.0115 * up(p) }, 0.0075, V3(9, 24, 0))
    case .fringe: shell({ p in 0.0052 + 0.0105 * up(p) + 0.003 * smooth(0.05, 0.085, p.z) }, 0.007, V3(13, 9, 0))
    case .fade: shell({ p in 0.0014 + 0.0125 * smooth(E + 0.05, E + 0.088, p.y) }, 0.0055, V3(16, 34, 0))
    case .quiff: shell({ p in 0.0035 + 0.0165 * up(p) + 0.017 * up(p) * smooth(0.03, 0.085, p.z) }, 0.0125, V3(7.5, 20, 0))
    case .tousled: shell({ p in 0.008 + 0.019 * up(p) }, 0.017, V3(5, 26, 0))
    case .side: shell({ p in 0.0045 + 0.019 * up(p) * (0.55 + 0.45 * smooth(-0.045, -0.02, p.x)) - 0.009 * gauss(p.x + 0.036, 0.0035) * up(p) }, 0.0075, V3(8, 14, 0))
    case .slick: shell({ p in 0.005 + 0.013 * l.vol * up(p) }, 0.006 * l.vol, V3(10, 9, 0))
    case .receding: shell({ p in 0.0042 + 0.0035 * up(p) }, 0.0038, V3(11, 26, 0))
    case .bald: s.add({ p in max(base(p) - 0.0045 - strands(p, 11, 20, 0) * 0.004, hairline(l, p), p.y - E - 0.036 - 0.02 * smooth(0, -0.09, p.z), p.z - 0.004 - 0.02 * noise(p * 150)) }, C, k: 0.0015, rough: rHair)
    case .curls:
        let tot = l.age < 4, ring: Float = tot ? 0.0132 : 0.0092, thick: Float = tot ? 0.0052 : 0.0054, count = tot ? 170 : 210; shell({ p in (tot ? 0.008 : 0.012) + (tot ? 0.008 : 0.013) * up(p) }, tot ? 0.003 : 0.01, V3(90, 90, 90)); var i = 0
        while i < count { let y = 1 - Float(i) / Float(count) * 1.25, r = max(0, 1 - y * y).squareRoot(), a = Float(i) * 2.39996, d = V3(sin(a) * r, y, cos(a) * r), c = V3(0, 0.142, -0.018) + d * V3(0.09, tot ? 0.118 : 0.112, 0.108); i += 1; if hairline(l, c) > -0.006 { continue }; let ax = simd_normalize(simd_cross(d, V3(0.3, 1, 0.2))), tq = simd_quatf(from: V3(0, 1, 0), to: simd_normalize(d + ax * 0.6)); s.add(torus(c + d * (tot ? 0.004 * sin(Float(i) * 1.7) : 0), ring * (tot ? 0.85 + 0.3 * abs(sin(Float(i) * 2.3)) : 1), thick, tq), C, k: 0.004, rough: rHair) }
    case .long, .wavy, .bob, .bun:
        let part: Float = l.cut == .bob ? 0.02 : l.part, th: Float = l.cut == .bun ? 0.0085 : 0.0155 * l.vol
        shell({ p in th * (0.7 + 0.5 * up(p)) - 0.008 * gauss(p.x - part, 0.0028) * up(p) }, l.cut == .bun ? 0.0045 : 0.0065, V3(9, 7, 0))
        if l.cut == .bun { let c = V3(0, E + 0.055, -0.128); s.add({ p in let v = p - c, a = atan2(v.y, v.x); return ellipsoid(.zero, V3(0.036, 0.034, 0.028))(v) + (noise(V3(a * 5 + simd_length(v) * 190, simd_length(v) * 60, 2)) - 0.5) * 0.007 }, C, k: 0.008, rough: rHair) } else {
            let end: Float = l.cut == .bob ? E - 0.1 : E - 0.2 * l.vol, wav: Float = l.cut == .wavy ? 1 : 0.25
            let fall: SDF = { p in
                let x = abs(p.x), t = sat((E + 0.05 - p.y) / (E + 0.05 - end)), wv = sin(p.y * 72 + p.x * 30 + p.z * 40) * 0.0065 * wav * t
                let side = simd_length(V3(x - 0.071 - 0.012 * smooth(0, 0.5, t) + 0.012 * smooth(0.6, 1, t) - wv, 0, (p.z + 0.014 + 0.016 * t) * 0.46)) - 0.0225 * l.vol * smooth(-0.5, 0.3, t) * (1 - 0.45 * t * t)
                let back = ellipsoid(V3(0, 0, -0.07 - 0.012 * smooth(0, 0.4, t)), V3(0.074 + 0.016 * smooth(0, 0.4, t) - 0.016 * t * t, 9, 0.042 - 0.012 * t))(V3(p.x, 0, p.z + wv))
                return max(sun(side, back, 0.03), end - p.y - 0.02 * noise(V3(p.x * 90, 1, p.z * 90)), p.y - E - 0.06)
            }
            s.add({ p in fall(p) + strands(p + V3(sin(p.y * 72) * 0.004 * (l.cut == .wavy ? 1 : 0), 0, 0), 8.5, 6, 0) * 0.0085 }, C, k: 0.014, rough: rHair)
        }
    }
    if l.cut == .plis { // the white felt cap many Albanian grandfathers wear
        s.add({ p in let c = max(ellipsoid(V3(0, 0.158, -0.018), V3(0.093, 0.1, 0.112))(p), E + 0.052 - p.y - 0.13 * (p.z + 0.02)); return c }, 0xf3eee2, k: 0.002, rough: 0.97)
    }
    // strand by strand colour, a little grey at the temples with age
    let grey = smooth(36, 62, l.age) * 0.5
    s.shade { p, c in
        guard simd_length(c - hex(C)) < 0.13, base(p) > 0.0012 else { return c }
        let n = strands(p, 16, 14, 0); var o = c * (1 + 0.5 * n); if grey > 0, noise(V3(p.x * 500, p.y * 50, p.z * 500)) > 0.72 - 0.25 * smooth(0.05, 0.075, abs(p.x)) * grey { o = o + (V3(0.62, 0.6, 0.58) - o) * grey }
        if l.cut == .fade { o = o + (hex(l.skin) * 0.86 - o) * 0.72 * smooth(E + 0.066, E + 0.03, p.y) * smooth(E - 0.028, E - 0.004, p.y) }; return o
    }
}

func eyeball(_ name: String, _ out: UInt32, _ inn: UInt32) -> Mesh { // faces +z, radius 1
    let s = Sculpt("eye_" + name, V3(repeating: -1.1), V3(repeating: 1.1), 0.03); s.aoStrength = 0
    s.add(sphere(.zero, 1), 0xefe9e2, rough: 0.05)
    s.shade { p, c in
        guard p.z > 0 else { return c }; let r = simd_length(SIMD2(p.x, p.y)), a = atan2(p.y, p.x)
        var o = c * (1 - 0.1 * noise(p * 9)) * (V3.one - V3(0, 0.1, 0.12) * smooth(0.65, 1, r))
        let iris = hex(inn) + (hex(out) - hex(inn)) * smooth(0.22, 0.5, r + 0.1 * (noise(V3(a * 14, r * 3, 1)) - 0.5)), rays = 0.72 + 0.56 * noise(V3(cos(a) * 11, sin(a) * 11, r * 4))
        o = o + (iris * rays * (0.85 + 0.4 * smooth(0.3, -0.5, p.y)) - o) * smooth(0.565, 0.535, r); o = o * (1 - 0.72 * exp(-pow((r - 0.545) / 0.035, 2))); return o * (1 - 0.97 * smooth(0.245, 0.215, r))
    }
    s.paint(sphere(V3(-0.2, 0.27, 0.94), 0.085), 0xffffff, soft: 0.03)
    return s.build()
}
func eyelid() -> Mesh { // half a shell, pole up; tinted with the skin colour in the game
    let s = Sculpt("eyelid", V3(repeating: -1.1), V3(repeating: 1.1), 0.05); s.aoStrength = 0
    s.add({ p in max(abs(simd_length(p) - 1.015) - 0.03, -p.y) }, 0xffffff, rough: rSkin); s.paint({ p in p.y - 0.07 }, 0x4a3028, soft: 0.03); return s.build()
}

// MARK: body, sculpted in one piece and bent by the skeleton in the game
func personBody(_ l: Look, _ part: Part = .all, name: String? = nil) -> Mesh {
    let g = Rig(l), S = g.s, w = g.w, T = g.T, kid = l.child, up = V3(0, 1, 0), dir = V3(sin(Rig.abduct), -cos(Rig.abduct), 0)
    let sh = V3(g.shoulderX, g.shoulderY, -0.012 * S), el = sh + dir * g.upper, wr = el + dir * g.fore, hipJ = V3(g.legX, g.hip - 0.02 * S, 0), kn = hipJ + V3(0.012 * S, -g.thigh, 0.004), an = kn + V3(0.006 * S, -g.shin, -0.014 * S)
    let x1 = wr.x + 0.05, s = Sculpt(name ?? l.name + "_body", V3(part == .shoes ? -0.17 : -x1, -0.03, -0.24 * w - l.belly), V3(part == .shoes ? 0.17 : x1, part == .shoes ? 0.17 : part == .pants ? g.hip + 0.14 : g.neck + 0.07, 0.27 * w + l.belly), part == .shoes ? 0.0034 : 0.0088 * (kid ? 0.76 : 1)); s.aoRadius = 0.05; s.aoStrength = 0.85
    _ = up
    func y(_ f: Float) -> Float { g.hip + f * T }
    let nb = g.neck - 0.036 * T // where the clothes meet the neck
    // trousers
    if part == .pants, l.leg != .slim { baggy(s, l, g, hipJ, kn, an) } else if part == .all || part == .pants {
    let pl: Float = l.woman ? 0.9 : 1.02
    s.add(ellipsoid(V3(0, y(0.02), 0), V3(0.15 * w * (l.woman ? 1.1 : 1), 0.11 * T, 0.108 * w)), l.pants, rough: rCloth)
    s.add(both(cone(hipJ, kn, 0.088 * w * pl, 0.0615 * w * pl)), l.pants, k: 0.03, rough: rCloth)
    s.add(both(cone(kn, an + V3(0, 0.035 * S, 0), 0.0605 * w * pl, 0.0545 * w * pl)), l.pants, k: 0.02, rough: rCloth)
    s.warp { p in // creases behind the knee, bunching over the shoes, pulls from the hip
        guard p.y < y(0.02) else { return 0 }; let n = noise(V3(p.x * 14, p.y * 8, p.z * 14) / S), k = gauss(p.y - kn.y, 0.055 * S), b = gauss(p.y - an.y - 0.06 * S, 0.045 * S), h = gauss(p.y - hipJ.y + 0.05 * S, 0.05 * S)
        return -(k * sin((p.y + p.x * 0.25 + n * 0.05) * 105 / S) * 0.0032 + b * sin((p.y + n * 0.04) * 130 / S) * 0.0045 + h * sin((p.y - abs(p.x) * 0.9 + n * 0.05) * 95 / S) * 0.0034) * S - (n - 0.5) * 0.007 * S }
    s.shade { p, c in guard p.y < y(0.1), simd_length(c - hex(l.pants)) < 0.1 else { return c } // washed fronts, seams
        let x = abs(p.x), leg = mixf(an.x, hipJ.x, sat((p.y - an.y) / (hipJ.y - an.y))); var o = c * (0.93 + 0.14 * noise(p * 90)); o = o + (V3(repeating: 0.62) - o) * 0.17 * gauss(x - leg, 0.03) * smooth(0, 0.05, p.z) * smooth(kn.y - 0.14 * S, kn.y + 0.1 * S, p.y); return o * (1 - 0.28 * gauss(p.z + 0.004, 0.0035) * smooth(leg + 0.03 * w, leg + 0.05 * w, x)) }
    }
    // top
    let chest = ellipsoid(V3(0, y(0.4), -0.006 * S), V3((l.woman ? 0.137 : 0.158) * w, 0.2 * T, 0.112 * w)), waist = ellipsoid(V3(0, y(0.16), l.belly * 0.55), V3((l.woman ? 0.118 : 0.142) * w + l.belly * 0.6, 0.18 * T, 0.105 * w + l.belly)), hips = ellipsoid(V3(0, y(-0.04), 0.002), V3((l.woman ? 0.189 : 0.192) * w, 0.24 * T, 0.142 * w + l.belly * 0.4))
    let trap = both(cone(V3(0.018 * w, nb - 0.022 * T, -0.018 * S), sh + V3(-0.012 * S, 0.004, 0), 0.044 * w, 0.056 * w)), ball = both(sphere(sh, 0.0625 * w)), bust = both(ellipsoid(V3(0.062 * w, y(0.385), 0.07 * w), V3(0.058, 0.056, 0.05) * w))
    let hem = y(-0.1), long = l.sleeves, sEnd = sh + dir * g.upper * (l.loose > 0 ? 0.86 : 0.62)
    let slv = both(long ? { p in min(sun(cone(sh, el, 0.058 * w, 0.0475 * w)(p), cone(el, wr - dir * 0.012, 0.0475 * w, 0.0365 * w)(p), 0.01), 1) - l.loose * 0.9 } : cone(sh, sEnd, 0.061 * w + l.loose * 0.6, 0.0575 * w + l.loose * 1.5))
    let torso: SDF = { p in var d = chest(p); d = sun(d, waist(p), 0.09 * S); d = sun(d, hips(p), 0.08 * S); d = sun(d, trap(p), 0.07 * S); d = sun(d, ball(p), 0.045 * S); if l.woman && !kid { d = sun(d, bust(p), 0.04 * S) }; return d - l.loose * smooth(nb - 0.01 * T, nb - 0.13 * T, p.y) }
    func cloth(_ p: V3) -> Float { // soft folds: pulls from the armpits, a little sag at the waist, rings at the elbow
        let x = abs(p.x), n = noise(V3(p.x * 9, p.y * 7, p.z * 9 + 5) / S), a = V3(x, p.y, p.z), arm = simd_dot(a - sh, dir), off = simd_length(a - sh - dir * arm)
        var d = (noise(V3(p.x * 13, p.y * 24 + x * 18, p.z * 13) / S) - 0.5) * 0.0085 * S
        if arm > 0.05 * S, off < 0.12 * S { d = d * 0.5 + (gauss(arm - g.upper, 0.055 * S) + 0.35) * sin((arm + n * 0.06) * 120 / S) * 0.0036 * S } else { d += gauss(p.y - y(0.1), 0.07 * T) * sin((p.y + n * 0.07 + x * 0.18) * 82 / S) * 0.0042 * S + gauss(simd_length(SIMD2(x - 0.12 * w, p.y - y(0.4))), 0.07 * S) * sin((x * 0.75 + p.y) * 95 / S + n * 3) * 0.0038 * S }
        return d
    }
    if part == .all || part == .top {
    let c0 = l.top == .vest || l.top == .cardigan ? l.under : l.topC
    s.add({ p in max(min(torso(p), 1) + cloth(p), hem - p.y - 0.006 * sin(p.x * 30)) }, c0, k: 0.002, rough: rCloth)
    s.add({ p in max(slv(p) + cloth(p), long ? -1 : simd_dot(V3(abs(p.x), p.y, p.z) - sEnd, dir)) }, c0, k: 0.02 * S, rough: rCloth)
    if long { s.add(both(cone(wr - dir * 0.034 * S, wr - dir * 0.008 * S, 0.0375 * w, 0.0355 * w)), l.top == .hoodie || l.top == .cardigan ? l.trim : c0, k: 0.002, rough: rCloth) }
    let front: (V3) -> Float = { p in 0.02 - p.z }
    switch l.top {
    case .tee, .blouse:
        s.add(torus(V3(0, nb - 0.02 * T, -0.004 * S), 0.066 * w, 0.0085 * S, rot(20, V3(1, 0, 0))), l.trim, k: 0.004, rough: rCloth)
        s.cut(ellipsoid(V3(0, nb + 0.012 * T, 0.012 * S), V3(0.058 * w, 0.034 * T, 0.062 * w)), l.trim, k: 0.004)
    case .polo, .shirt, .vest, .cardigan:
        let cc = l.top == .polo ? l.trim : c0
        s.cut(ellipsoid(V3(0, nb + 0.006 * T, 0.034 * S), V3(0.034 * w, 0.044 * T, 0.05 * w)), nil, k: 0.004)
        s.add({ p in let q = turned(cylinder(V3(0, nb - 0.006 * T, -0.008 * S), 0.0705 * w, 0.019 * S, 0.004), rot(17, V3(1, 0, 0)), V3(0, nb, 0))(p); return max(abs(q) - 0.004 * S, 0.023 * S * smooth(0.02, 0.07, p.z) - abs(p.x)) }, cc, k: 0.004, rough: rCloth)
        s.add({ p in let x = abs(p.x), d = nb - p.y; return max(torso(p) - 0.0105 * S, d - 0.095 * T + abs(x - 0.044 * w) * 1.15, 0.006 + max(0, d - 0.045 * T) * 0.42 - x, p.y - nb + 0.012 * T, 0.02 - p.z) }, cc, k: 0.002, rough: rCloth)
        let low = l.top == .polo ? y(0.36) : hem
        if l.top != .vest && l.top != .cardigan { s.paint({ p in max(abs(abs(p.x) - 0.014 * S) - 0.0016, front(p), p.y - nb, low - p.y) }, mixHex(c0, 0x000000, 0.35), soft: 0.002) }
        var yb = nb - 0.075 * T; while yb > low + 0.02 { var z: Float = 0.3; while torso(V3(0, yb, z)) > -0.001, z > 0 { z -= 0.002 }; s.add(ellipsoid(V3(0, yb, z + 0.004), V3(0.0062, 0.0062, 0.005)), 0xe9e2d2, rough: 0.35); yb -= 0.078 * T }
    case .hoodie:
        s.add(torus(V3(0, nb - 0.012 * T, -0.02 * S), 0.074 * w, 0.021 * S, rot(20, V3(1, 0, 0))), l.topC, k: 0.016, rough: rCloth)
        s.add(ellipsoid(V3(0, nb - 0.045 * T, -0.105 * w), V3(0.088 * w, 0.075 * T, 0.036 * w)), l.topC, k: 0.03, rough: rCloth)
        s.add({ p in max(torso(p) - 0.006 * S, abs(p.x) - 0.085 * w + max(0, p.y - y(0.1)) * 0.45, abs(p.y - y(0.1)) - 0.062 * T, front(p)) }, l.topC, k: 0.003, rough: rCloth)
        s.paint({ p in max(abs(max(abs(p.x) - 0.085 * w + max(0, p.y - y(0.1)) * 0.45, abs(p.y - y(0.1)) - 0.062 * T)) - 0.0025, front(p)) }, l.trim, soft: 0.003)
        s.add(both(cone(V3(0.026 * w, nb - 0.045 * T, 0.088 * w), V3(0.03 * w, y(0.36), 0.115 * w), 0.0034 * S, 0.0038 * S)), 0xe8e4da, rough: 0.69)
        s.add({ p in max(torso(p) - 0.004, abs(p.y - hem - 0.016 * T) - 0.017 * T) }, l.trim, k: 0.004, rough: rCloth)
    }
    if l.top == .vest || l.top == .cardigan { // open front over the shirt
        s.add({ p in let v = 0.020 * S + 0.05 * w * smooth(y(0.2), y(0.6), p.y); return max(torso(p) + cloth(p) * 0.6 - 0.0085 * S, hem - 0.012 - p.y, p.y - nb - 0.004, p.z > 0 ? v - abs(p.x) : -1, l.top == .vest ? 0.074 * w - simd_length(V3(abs(p.x), p.y, p.z) - sh - V3(0.012, -0.012, 0)) : -1) }, l.topC, k: 0.002, rough: rCloth)
        if l.top == .cardigan { s.add({ p in max(slv(p) + cloth(p) * 0.6 - 0.0065 * S, simd_dot(V3(abs(p.x), p.y, p.z) - wr, dir) + 0.03 * S) }, l.topC, k: 0.012, rough: rCloth) } else { s.paint({ p in max(abs(abs(p.x) - 0.026 * S - 0.05 * w * smooth(y(0.2), y(0.6), p.y)) - 0.0022, front(p), p.y - nb + 0.03, hem - p.y) }, l.trim, soft: 0.003) }
    }
    if l.top == .hoodie || part == .top, l.name == "noar" || l.name == "kian" { // Noar's golden pyramid
        let ez: Float = { var z: Float = 0.3; while torso(V3(0, y(0.36), z)) > 0, z > 0 { z -= 0.001 }; return z }()
        if l.top == .hoodie { s.add({ p in let q = p - V3(0, y(0.36), ez); return max(simd_length(SIMD2(q.x, q.y)) - 0.03, abs(q.z) - 0.0085) }, 0xf2b531, rough: 0.28, metal: 0.9)
        s.paint({ p in let q = p - V3(0, y(0.36) - 0.004, ez); return max(abs(q.x) * 1.35 + q.y * 0.9 - 0.0165, -q.y - 0.01, -q.z) }, 0x9a5b08, soft: 0.002) }
        if l.print { s.paint({ p in let q = p - V3(0, y(0.33), 0), e = max(abs(q.x) * 1.25 + q.y * 0.8 - 0.05, -q.y - 0.035), row = abs(q.y / 0.017 - (q.y / 0.017).rounded()) * 0.017 - 0.0016; return max(min(abs(e) - 0.0034, max(e, row)), -p.z) }, 0xf0b431, soft: 0.002, rough: 0.4, metal: 0.25) }
        s.add(both({ p in let t = abs(abs(p.x) - 0.088 * w - 0.02 * w * smooth(y(0.25), y(0.55), p.y)) - 0.0165 * S; return max(torso(p) - 0.0085 * S, t, y(0.12) - p.y) }), part == .top ? 0xf4f4f4 : l.name == "kian" ? 0x1d58c9 : 0xb91c1f, k: 0.002, rough: part == .top ? 0.75 : 0.8)
    }
    // bare arms and neck
    let ag: Float = l.woman ? 0.86 : 1.02
    if !long {
        s.add(both(cone(sh + dir * g.upper * 0.35, el, 0.0465 * w * ag, 0.0385 * w * ag)), l.skin, rough: rSkin)
        s.add(both(ellipsoidAlong(el + dir * g.fore * 0.28, dir, 0.0415 * w * ag, g.fore * 0.36)), l.skin, k: 0.03, rough: rSkin); s.add(both(cone(el, wr, 0.036 * w * ag, 0.0262 * w * ag)), l.skin, k: 0.02, rough: rSkin)
    } else { s.add(both(cone(wr - dir * 0.03 * S, wr, 0.0275 * w * ag, 0.0262 * w * ag)), l.skin, rough: rSkin) }
    if l.watch { s.add({ p in let c = wr - dir * 0.02 * S, v = p - c, a = simd_dot(v, dir); return max(abs(simd_length(v - dir * a) - 0.0295 * w) - 0.0035, abs(a) - 0.009) }, 0x2a2420, rough: 0.6); s.add({ p in let c = wr - dir * 0.02 * S + V3(0.02, 0.02, 0) , v = p - c; return simd_length(v) - 0.017 }, 0xd8dbe0, rough: 0.2, metal: 0.8) }
    let nr = neckR(l) * g.head * 0.97; s.add(cone(V3(0, g.neck - 0.06 * T, -0.022 * S), V3(0, g.neck + 0.035, -0.018), nr * 1.06, nr), l.skin, k: 0, rough: rSkin)
    s.shade { p, c in p.y > g.hip && simd_length(c - hex(l.skin)) < 0.12 ? c * (0.96 + 0.08 * noise(p * 70)) : c }
    if l.plaid { s.shade { p, c in // flannel checks, running along the sleeves too
        guard simd_length(c - hex(l.topC)) < 0.1 else { return c }; let a = V3(abs(p.x), p.y, p.z), arm = simd_dot(a - sh, dir), slv = arm > 0.04 * S && simd_length(a - sh - dir * arm) < 0.075 * S, u = slv ? arm : p.y, v = slv ? p.z * 1.0 : p.x
        func band(_ t: Float) -> Float { let f = t / 0.05, k = abs(f - f.rounded()); return smooth(0.29, 0.25, k) * 0.5 + smooth(0.045, 0.02, abs(k - 0.4)) * 0.3 }; return c * (1 - 0.5 * band(u)) * (1 - 0.5 * band(v)) } }
    }
    // shoes
    if part == .shoes { sneakers(s, l, S, an) } else if part == .all {
    let f = 0.98 * S * (kid ? 1.08 : l.woman ? 0.9 : 1), ax = an.x
    s.add(both(cone(V3(ax, 0.052 * f, -0.045 * f), V3(ax + 0.006, 0.045 * f, 0.03 * f), 0.039 * f, 0.041 * f)), l.shoe, rough: 0.55); s.add(both(cone(V3(ax + 0.006, 0.04 * f, 0.04 * f), V3(ax + 0.012, 0.036 * f, 0.135 * f), 0.043 * f, 0.036 * f)), l.shoe, k: 0.03 * f, rough: 0.55)
    s.add(both(cone(V3(ax, 0.05 * f, -0.02 * f), V3(ax, 0.105 * f, -0.018 * f), 0.042 * f, 0.043 * f)), l.shoe, k: 0.02 * f, rough: 0.55)
    s.cut({ p in max(p.y - 0.004, -1) }, l.sole, k: 0)
    s.add(both({ p in let a = SIMD2(ax, -0.045 * f), b = SIMD2(ax + 0.012, 0.135 * f), q = SIMD2(p.x, p.z), t = sat(simd_dot(q - a, b - a) / simd_length_squared(b - a)); return max(simd_length(q - a - (b - a) * t) - mixf(0.044, 0.045, sin(t * 2.2)) * f, abs(p.y - 0.014 * f) - 0.0145 * f) }), l.sole, k: 0.002, rough: 0.5)
    s.paint({ p in let x = abs(abs(p.x) - ax - 0.006) - 0.018 * f, z = p.z / f, u = (z - 0.03) / 0.018; return max(x, abs(u - u.rounded()) * 0.018 * f - 0.0032 * f, abs(z - 0.055) - 0.036, 0.055 * f - p.y, p.y - 0.1 * f) }, mixHex(l.shoe, l.sole, 0.6) == l.shoe ? 0xc9c9c9 : l.sole, soft: 0.002)
    }
    return s.build()
}
private func ellipsoidAlong(_ c: V3, _ d: V3, _ r: Float, _ h: Float) -> SDF { let e = ellipsoid(.zero, V3(r, h, r)), m = simd_quatf(from: d, to: V3(0, 1, 0)); return { e(m.act($0 - c)) } }

/// A left hand hanging from the wrist, palm towards the body. Adult size; the game scales it.
func personHand(_ name: String, _ skin: UInt32, fist: Bool) -> Mesh {
    let s = Sculpt(name, V3(-0.085, -0.2, -0.065), V3(0.045, 0.035, 0.085), 0.0031); s.aoRadius = 0.014
    s.add(cone(V3(0, 0.02, 0), V3(0, -0.022, 0.001), 0.0258, 0.0245), skin, rough: rSkin)
    s.add(box(V3(-0.001, -0.052, 0), V3(0.0145, 0.042, 0.0385), 0.0143), skin, k: 0.022, rough: rSkin); s.add(ellipsoid(V3(-0.009, -0.045, 0.025), V3(0.014, 0.032, 0.0165)), skin, k: 0.014, rough: rSkin)
    for (i, z) in [Float(0.0295), 0.0098, -0.0098, -0.0285].enumerated() {
        let L: Float = [0.074, 0.083, 0.077, 0.06][i], a = V3(0.001, -0.086 + abs(z) * 0.12, z), pts = fist ? [a, a + V3(-0.012, -0.024, 0), a + V3(-0.045, -0.017, 0), a + V3(-0.046, 0.014, 0)] : [a, a + V3(-0.006, -L * 0.46, z * 0.05), a + V3(-0.017, -L * 0.77, z * 0.06), a + V3(-0.03, -L, z * 0.05)], r: [Float] = [0.0098, 0.0089, 0.0081, 0.0068]
        for k in 0..<3 { s.add(cone(pts[k], pts[k + 1], r[k] * (i == 3 ? 0.88 : 1), r[k + 1] * (i == 3 ? 0.88 : 1)), skin, k: k == 0 ? 0.006 : 0.002, rough: rSkin) }
        if !fist { s.paint(ellipsoid(pts[3] + V3(0.0068, 0.004, 0), V3(0.0042, 0.0075, 0.005)), mixHex(skin, 0xffe6de, 0.55), soft: 0.002) }
    }
    let t = fist ? [V3(-0.006, -0.03, 0.036), V3(-0.03, -0.06, 0.05), V3(-0.05, -0.088, 0.034)] : [V3(-0.006, -0.03, 0.034), V3(-0.018, -0.062, 0.055), V3(-0.025, -0.092, 0.058)]
    s.add(cone(t[0], t[1], 0.0135, 0.0112), skin, k: 0.012, rough: rSkin); s.add(cone(t[1], t[2], 0.0112, 0.0088), skin, k: 0.003, rough: rSkin)
    s.shade { p, c in c * (V3.one - V3(0.02, 0.12, 0.12) * smooth(-0.09, -0.12, p.y)) * (0.97 + 0.06 * noise(p * 160)) }
    return s.build()
}

// MARK: who is who
let everyone: [Look] = {
    let W: UInt32 = 0xf2f0ea, K: UInt32 = 0x1d1d22, BLACK: UInt32 = 0x26262b, jeans: UInt32 = 0x34435c, dark: UInt32 = 0x2b2f38, sand: UInt32 = 0x9c8462
    return [
        Look(name: "noar", age: 7, height: 1.3, skin: 0xe8b796, hair: 0x43342a, iris: "dark", cut: .fringe, nose: 1.1, noseW: 1.14, cheek: 0.82, wide: 0.99, long: 1.06, smile: 1.25, eyeS: 0.89, gap: 1.3, eyes: 0.82, ears: 1.9, top: .hoodie, topC: 0x26262d, trim: 0x34343d, pants: 0x4a5870, shoe: 0xf4f2ee, sole: 0xd8282a, sleeves: true),
        Look(name: "kian", age: 2, height: 0.92, skin: 0xebba9b, hair: 0x8d7352, iris: "dark", cut: .curls, jaw: 1.1, cheek: 0.8, lips: 1.3, smile: 0.1, eyeS: 0.88, gap: 0.8, eyes: 0.94, ears: 1.6, browC: 0x7a5a3c, top: .hoodie, topC: 0x5c2230, trim: 0x441824, pants: 0xe6e0d2, shoe: 0x1d58c9, sleeves: true),
        // familja Malsija
        Look(name: "dad", age: 34, height: 1.82, girth: 1.06, skin: 0xd8a283, hair: 0x2b211c, iris: "dark", cut: .fade, beard: .short, jaw: 1.04, nose: 1.08, long: 1.03, smile: 0.7, eyeS: 0.88, gap: 0.12, eyes: 0.74, ears: 1.7, ruddy: 1.35, fore: 0.004, topC: 0xcdbb9f, trim: 0xb8a588, pants: jeans, shoe: W, tattoo: true, watch: true),
        Look(name: "mum", age: 32, height: 1.68, woman: true, skin: 0xe9bd9f, hair: 0x1d1513, iris: "dark", cut: .long, jaw: 0.8, nose: 0.98, cheek: 0.85, lips: 0.98, smile: 0.9, eyeS: 0.92, vol: 1.35, gap: 0.1, eyes: 0.8, part: 0.008, fore: 0.009, top: .blouse, topC: 0x1f1e22, trim: 0x141317, pants: 0x1f4038, shoe: 0xb9793a, sole: 0xefe5d0, sleeves: true, earrings: true),
        Look(name: "sokol", age: 65, height: 1.75, girth: 1.1, belly: 0.03, skin: 0xcb9074, hair: 0x4b4542, iris: "dark", cut: .slick, jaw: 1.12, nose: 1.14, noseW: 1.2, cheek: 1.0, wide: 1.0, long: 1.05, smile: 0.7, eyeS: 0.86, vol: 1.5, gap: 0.08, eyes: 0.72, ears: 1.7, lines: 0.75, ruddy: 1.7, fore: 0.008, top: .shirt, topC: 0x9cc3e0, trim: 0x7fa8c8, pants: 0x35302b, shoe: 0x2d211a, sole: 0x17120f, sleeves: true),
        Look(name: "marta", age: 62, height: 1.62, woman: true, girth: 1.14, belly: 0.02, skin: 0xdda68a, hair: 0xcfb185, iris: "dark", cut: .long, jaw: 1.02, nose: 1.08, noseW: 1.16, cheek: 1.1, lips: 0.86, wide: 1.04, smile: 0.75, eyeS: 0.86, vol: 1.25, gap: 0.08, eyes: 0.7, lines: 0.55, ruddy: 1.45, part: -0.03, sweep: 0.02, browC: 0x6e5a4c, top: .blouse, topC: 0xefe6cf, trim: 0xddd0b2, pants: 0x3f3947, shoe: 0x3a2a24, sole: 0x201713, sleeves: true, earrings: true, watch: true),
        Look(name: "gona", age: 37, height: 1.69, woman: true, skin: 0xe2b08f, hair: 0x6b3f22, iris: "green", cut: .wavy, top: .blouse, topC: 0xc65f2e, trim: 0xa34a20, pants: 0x3c4c6e, shoe: W, sleeves: true, earrings: true),
        Look(name: "astrit", age: 33, height: 1.8, skin: 0xd9a582, hair: 0x271a13, cut: .side, beard: .stubble, topC: K, trim: 0x101014, pants: jeans, shoe: W, tattoo: true, glasses: true),
        Look(name: "lulja", age: 30, height: 1.66, woman: true, skin: 0xdfab88, hair: 0x231612, cut: .bob, top: .blouse, topC: 0x74489c, trim: 0x5b367d, pants: 0xd9cfbd, shoe: 0x5b367d, sleeves: true, earrings: true),
        Look(name: "lona", age: 31, height: 1.72, woman: true, skin: 0xeabd9f, hair: 0xb88d50, iris: "blue", cut: .long, long: 0.98, top: .cardigan, topC: 0x2f64a0, trim: 0x23507f, pants: 0x39404f, shoe: W, sleeves: true),
        Look(name: "agron", age: 40, height: 1.84, girth: 1.13, skin: 0xcd9874, hair: 0x1f1612, cut: .buzz, beard: .full, jaw: 1.1, noseW: 1.08, topC: BLACK, trim: 0x15151a, pants: dark, shoe: 0x2a2a2e, tattoo: true, watch: true),
        Look(name: "bekim", age: 38, height: 1.78, girth: 1.03, skin: 0xd8a480, hair: 0x4a3020, iris: "hazel", cut: .slick, beard: .goatee, top: .polo, topC: 0xa52a2c, trim: 0x1e1e22, pants: jeans, shoe: 0x6b4a2e, sole: 0xe8dcc4, tattoo: true),
        Look(name: "ndreca", age: 44, height: 1.8, girth: 1.12, belly: 0.03, skin: 0xcb9571, hair: 0x2b211c, cut: .receding, beard: .short, jaw: 1.06, nose: 1.12, topC: 0x55565e, trim: 0x3c3d44, pants: dark, shoe: 0x4a3524, tattoo: true),
        Look(name: "zef", age: 70, height: 1.73, skin: 0xcb9877, hair: 0xd6d2ca, iris: "blue", cut: .bald, beard: .moustache, nose: 1.15, top: .shirt, topC: 0xe9e3d6, trim: 0xcfc6b4, pants: 0x4a4038, shoe: 0x3a2a20, sole: 0x1d1714, sleeves: true),
        // familja Bibaj
        Look(name: "beni", age: 36, height: 1.81, girth: 1.05, skin: 0xd6a27e, hair: 0x2e1e15, cut: .tousled, beard: .short, top: .polo, topC: 0x2c7a4a, trim: 0xf0ece0, pants: jeans, shoe: W),
        Look(name: "besnik", age: 42, height: 1.77, girth: 1.12, belly: 0.035, skin: 0xcf9a76, hair: 0x1f1814, cut: .crop, beard: .full, top: .shirt, topC: 0x24604f, trim: 0x18463a, pants: 0x3c3f47, shoe: 0x3a2a20),
        Look(name: "burim", age: 34, height: 1.75, skin: 0xdca985, hair: 0x7a4f2c, iris: "green", cut: .side, beard: .moustache, topC: 0x7d9a3c, trim: 0x5f7729, pants: 0x4a4f5e, shoe: W),
        Look(name: "blerim", age: 31, height: 1.86, girth: 0.95, skin: 0xe0ad8a, hair: 0x3a261a, cut: .curls, long: 1.04, topC: 0xe6e4da, trim: 0x2c7a4a, pants: jeans, shoe: 0x2c7a4a),
        Look(name: "teodor", age: 48, height: 1.79, girth: 1.08, belly: 0.03, skin: 0xd3a07e, hair: 0x6e665d, iris: "blue", cut: .slick, beard: .goatee, top: .shirt, topC: 0x7fa7b8, trim: 0x64899a, pants: sand, shoe: 0x5a3d28),
        Look(name: "ferdinand", age: 29, height: 1.83, girth: 1.02, skin: 0xe2b08d, hair: 0xa3733f, iris: "blue", cut: .quiff, beard: .stubble, topC: 0x2f8f86, trim: 0x23716a, pants: dark, shoe: W),
        Look(name: "anton", age: 45, height: 1.72, girth: 1.18, belly: 0.05, skin: 0xd29d79, hair: 0x241a15, cut: .bald, beard: .full, cheek: 1.2, top: .polo, topC: 0x4d7d3a, trim: 0x39602a, pants: 0x3a3f4a, shoe: 0x2a2a2e),
        Look(name: "kastriot", age: 37, height: 1.88, girth: 1.08, skin: 0xcf9b77, hair: 0x19110e, cut: .buzz, beard: .stubble, jaw: 1.12, topC: 0x1f5a3c, trim: 0x16442d, pants: jeans, shoe: 0x1f5a3c),
        Look(name: "uka", age: 58, height: 1.74, girth: 1.06, belly: 0.03, skin: 0xc89370, hair: 0x9a948a, cut: .receding, beard: .moustache, nose: 1.1, top: .vest, topC: 0x40583f, trim: 0x2e402d, under: 0xe8e2d2, pants: 0x3f3a33, shoe: 0x3a2a20, sole: 0x1d1714, sleeves: true),
    ]
}()
/// Heads, bodies, hands and eyes, and the skeletons
func people(_ out: String) {
    var info: [String] = []
    for (n, o, i) in [("brown", 0x3f2413, 0x7d4a22), ("hazel", 0x4e3a1c, 0x92773a), ("dark", 0x1c100a, 0x4a2c1a), ("green", 0x47542f, 0x93853c), ("blue", 0x365a80, 0x86abc6)] as [(String, UInt32, UInt32)] { lodScale = 1.3; eyeball(n, o, i).write(out) }
    lodScale = 1.6; eyelid().write(out)
    for l in everyone {
        // closer to the camera means finer: Noar, Kian, their parents, and then everybody else
        let g = Rig(l), fine: Float = l.name == "noar" ? 1 : l.name == "kian" ? 1.1 : ["mum", "dad"].contains(l.name) ? 1.22 : 1.45
        lodScale = fine; personHead(l).write(out); lodScale = min(0.95 * fine, 1.25); personBody(l).write(out)
        let tone = String(l.skin, radix: 16)
        func n(_ x: Float) -> String { String(format: "%.4f", x) }
        info.append("\"\(l.name)\":{\"hip\":\(n(g.hip)),\"neck\":\(n(g.neck)),\"sx\":\(n(g.shoulderX)),\"sy\":\(n(g.shoulderY)),\"upper\":\(n(g.upper)),\"fore\":\(n(g.fore)),\"lx\":\(n(g.legX)),\"thigh\":\(n(g.thigh)),\"shin\":\(n(g.shin)),\"head\":\(n(g.head)),\"s\":\(n(g.s)),\"w\":\(n(g.w)),\"t\":\(n(g.T)),\"low\":\(n((l.age < 4 ? 0.74 : l.child ? 0.8 : l.woman ? 0.93 : 1) * l.long)),\"eye\":\(n(eyeR(l))),\"ex\":\(n((l.child ? 0.0335 : 0.0322) * l.wide)),\"hand\":\(n(g.s * (l.age < 4 ? 1.0 : l.woman ? 0.9 : 1.03))),\"iris\":\"\(l.iris)\",\"skin\":\"\(tone)\",\"tattoo\":\(l.tattoo)}")
    }
    lodScale = 1.0; personHead(everyone[0], hair: false, name: "noar_head_hat").write(out)
    wardrobe(out)
    lodScale = 1.0; personHand("hand", 0xffffff, fist: false).write(out); personHand("fist", 0xffffff, fist: true).write(out) // tinted in the game
    try! "{\(info.joined(separator: ",\n"))}".write(toFile: out + "/people.json", atomically: true, encoding: .utf8)
}
