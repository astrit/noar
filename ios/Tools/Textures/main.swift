// Bakes every tileable texture, sky and sprite used by the game.
import AppKit
import simd
setbuf(stdout, nil)
typealias V3 = SIMD3<Float>
let out = CommandLine.arguments[1], repo = CommandLine.arguments[2]
let N = 1024
func hex(_ v: UInt32) -> V3 { V3(Float((v >> 16) & 255), Float((v >> 8) & 255), Float(v & 255)) / 255 }
func sat(_ x: Float) -> Float { min(max(x, 0), 1) }
func mix(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * sat(t) }
func mixf(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * sat(t) }
func ss(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = sat((x - a) / (b - a)); return t * t * (3 - 2 * t) }
func h2(_ x: Int, _ y: Int, _ s: Int = 0) -> Float { var h = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263 &+ s &* 974634777); h = (h ^ (h >> 13)) &* 1274126177; return Float((h ^ (h >> 16)) & 0xffff) / 65535 }
func pm(_ a: Int, _ n: Int) -> Int { let r = a % n; return r < 0 ? r + n : r }
/// Tileable value noise. x,y in 0..1, `f` cells
func n2(_ x: Float, _ y: Float, _ fx: Int, _ fy: Int, _ s: Int = 0) -> Float {
    let X = x * Float(fx), Y = y * Float(fy), i = Int(X.rounded(.down)), j = Int(Y.rounded(.down)), a = X - Float(i), b = Y - Float(j)
    let u = a * a * (3 - 2 * a), v = b * b * (3 - 2 * b)
    func g(_ p: Int, _ q: Int) -> Float { h2(pm(p, fx), pm(q, fy), s) }
    return (g(i, j) * (1 - u) + g(i + 1, j) * u) * (1 - v) + (g(i, j + 1) * (1 - u) + g(i + 1, j + 1) * u) * v
}
func fbm(_ x: Float, _ y: Float, _ f: Int, _ o: Int = 5, _ s: Int = 0) -> Float { var a: Float = 0.5, r: Float = 0, k = f, t: Float = 0; for i in 0..<o { r += a * n2(x, y, k, k, s + i); t += a; a *= 0.55; k *= 2 }; return r / t }
func save(_ px: [V3], _ w: Int, _ h: Int, _ name: String, _ q: CGFloat = 0.88) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: w * 3, bitsPerPixel: 24)!
    let d = rep.bitmapData!
    for i in 0..<w * h { d[i * 3] = UInt8(sat(px[i].x) * 255); d[i * 3 + 1] = UInt8(sat(px[i].y) * 255); d[i * 3 + 2] = UInt8(sat(px[i].z) * 255) }
    try! rep.representation(using: .jpeg, properties: [.compressionFactor: q])!.write(to: URL(fileURLWithPath: "\(out)/\(name).jpg")); print(name)
}
func par<T>(_ w: Int, _ h: Int, _ zero: T, _ f: @escaping (Int, Int) -> T) -> [T] {
    var a = [T](repeating: zero, count: w * h)
    a.withUnsafeMutableBufferPointer { b in nonisolated(unsafe) let b = b; DispatchQueue.concurrentPerform(iterations: h) { y in for x in 0..<w { b[y * w + x] = f(x, y) } } }
    return a
}
/// f returns (height, colour); writes albedo + normal
func surface(_ name: String, _ strength: Float, w: Int = N, h: Int = N, _ f: @escaping (Float, Float) -> (Float, V3)) {
    let s = par(w, h, (Float(0), V3.zero)) { x, y in f((Float(x) + 0.5) / Float(w), (Float(y) + 0.5) / Float(h)) }
    save(s.map { $0.1 }, w, h, name)
    save(par(w, h, V3.zero) { x, y in
        let dx = s[y * w + pm(x + 1, w)].0 - s[y * w + pm(x - 1, w)].0, dy = s[pm(y + 1, h) * w + x].0 - s[pm(y - 1, h) * w + x].0
        return simd_normalize(V3(-dx * strength, dy * strength, 1)) * 0.5 + 0.5
    }, w, h, name + "_n", 0.92)
}
/// Staggered masonry. Returns (edge distance 0..1 px-ish, id)
func bricks(_ x: Float, _ y: Float, rows: Int, cols: Int, jitter: Float) -> (Float, Int, Float, Float) {
    let yy = y * Float(rows), r = Int(yy), fy = yy - Float(r)
    let off = r % 2 == 0 ? Float(0) : 0.5
    let xx = x * Float(cols) + off
    var c = Int(xx.rounded(.down)); var fx = xx - Float(c)
    // uneven block widths
    let j0 = (h2(pm(c, cols), r, 9) - 0.5) * jitter, j1 = (h2(pm(c + 1, cols), r, 9) - 0.5) * jitter
    if fx < j0 { c -= 1; fx += 1 } else if fx > 1 + j1 { c += 1; fx -= 1 }
    let a = (h2(pm(c, cols), r, 9) - 0.5) * jitter, b = 1 + (h2(pm(c + 1, cols), r, 9) - 0.5) * jitter
    let ex = min(fx - a, b - fx) / Float(cols), ey = min(fy, 1 - fy) / Float(rows)
    // rounded corners
    let k: Float = 0.018, qx = max(k - ex, 0), qy = max(k - ey, 0)
    return (min(k - (qx * qx + qy * qy).squareRoot(), k), pm(c, cols) * 31 + r * 7, fx, fy)
}
func masonry(_ name: String, rows: Int, cols: Int, _ lo: UInt32, _ hi: UInt32, _ joint: UInt32, grit: Float, vary: Float = 0.3, chips: Float = 0.5, strength: Float = 26, speck: V3 = .zero) {
    surface(name, strength) { x, y in
        let wx = x + (fbm(x, y, 8, 3, 40) - 0.5) * 0.010, wy = y + (fbm(x, y, 8, 3, 50) - 0.5) * 0.010
        let (e, id, _, _) = bricks(wx - floor(wx), wy - floor(wy), rows: rows, cols: cols, jitter: 0.35)
        let chip = ss(0.62, 0.8, fbm(x, y, 14, 4, 3)) * chips
        let body = ss(0.0015, 0.015, e - chip * 0.008)
        let g = fbm(x, y, 24, 5, 7), big = fbm(x, y, 3, 4, 11), strata = n2(x, y, 5, 70, 19)
        let tone = h2(id, 5)
        var c = mix(hex(lo), hex(hi), 0.5 + (tone - 0.5) * vary * 2.4 + (g - 0.5) * 0.9 + (big - 0.5) * 0.7 + (strata - 0.5) * 0.18)
        if speck != .zero { let s = h2(Int(x * 512), Int(y * 512), 77); c += speck * (s > 0.86 ? 1 : (s < 0.12 ? -0.8 : 0)) }
        c = mix(hex(joint), c, body); c *= mixf(0.78, 1.04, ss(0.002, 0.018, e))
        return (body * (0.75 + 0.25 * tone) + g * grit + strata * grit * 0.35, c)
    }
}
masonry("wall_sand", rows: 4, cols: 2, 0xc08a4a, 0xf0c886, 0x6e4622, grit: 0.55)
masonry("wall_lime", rows: 3, cols: 2, 0xd9cbb0, 0xfbf3e0, 0x9a8a6c, grit: 0.25, vary: 0.2, chips: 0.25)
masonry("wall_granite", rows: 3, cols: 2, 0x8e4a3c, 0xc4745c, 0x3c1e1a, grit: 0.3, vary: 0.3, chips: 0.3, speck: V3(0.13, 0.1, 0.09))
masonry("wall_red", rows: 8, cols: 4, 0x9c4a28, 0xd9824c, 0x54261a, grit: 0.6, vary: 0.45)
masonry("floor_stone", rows: 3, cols: 2, 0xbd935c, 0xe9cb92, 0x7a5630, grit: 0.5, vary: 0.4, strength: 20)
masonry("floor_dark", rows: 3, cols: 3, 0x6f5a4c, 0xa58a70, 0x3a2a20, grit: 0.4, vary: 0.5, strength: 20)

// Djoser's blue faience tiles
surface("wall_blue", 30) { x, y in
    let rows = 16, cols = 8, fy = y * Float(rows), r = Int(fy), v = fy - Float(r), fx = x * Float(cols), c = Int(fx), u = fx - Float(c)
    let eu = min(u, 1 - u) / Float(cols), ev = min(v, 1 - v) / Float(rows), e = min(eu, ev)
    let id = r * 57 + c * 13, tone = h2(id, 3), gone = h2(id, 8) > 0.965
    let body = ss(0.002, 0.007, e), bulge = sin(Float.pi * v) * 0.8
    let g = fbm(x, y, 20, 4, 5)
    var col = mix(hex(0x0f7f8c), hex(0x3cc7bd), tone * 0.75 + (g - 0.5) * 0.8 + 0.12); if tone > 0.86 { col = mix(col, hex(0x2a62c4), 0.7) }
    if gone { col = hex(0xc79a5e) * (0.8 + 0.3 * g) }
    return (body * (gone ? 0.2 : 0.5 + bulge) + g * 0.12, mix(hex(0xd8b070) * (0.7 + 0.4 * g), col, body))
}
// wind-rippled sand
surface("sand", 9) { x, y in
    let w = fbm(x, y, 3, 4, 2)
    let ph = (y * 22 + sin(x * 2 * .pi) * 0.6 + sin(x * 4 * .pi + 1) * 0.3) + (w - 0.5) * 5
    var t = ph - floor(ph); t = t < 0.72 ? t / 0.72 : (1 - t) / 0.28
    let r = t * t * (3 - 2 * t) * ss(0.3, 0.6, fbm(x, y, 2, 3, 21)), g = h2(Int(x * 1024), Int(y * 1024), 4), b = fbm(x, y, 4, 5, 9)
    return (r * 0.85 + g * 0.09 + b * 0.8, mix(hex(0xe0a55c), hex(0xf9d596), 0.35 + r * 0.3 + (b - 0.5) * 0.7 + (g - 0.5) * 0.16))
}

// meadow, and red roof tiles, for the village
surface("grass", 14) { x, y in
    let a = fbm(x, y, 60, 4, 3), b = fbm(x, y, 5, 4, 8), g = h2(Int(x * 1024) / 2, Int(y * 1024) / 5, 4); var c = mix(hex(0x4f8f2c), hex(0x9acb4e), a * 0.7 + (b - 0.5) * 1.1 + (g - 0.5) * 0.35 + 0.1)
    let d = h2(Int(x * 1024) / 7, Int(y * 1024) / 7, 12); if d > 0.9972 { c = d > 0.9986 ? hex(0xfff6d8) : hex(0xffd84a) }
    return (a * 0.8 + g * 0.3, c)
}
surface("roof", 20) { x, y in
    let rows: Float = 10, v = y * rows, r = floor(v), f = v - r, u = x * 12 + (Int(r) % 2 == 0 ? 0.5 : 0), t = abs(u - floor(u) - 0.5) * 2, g = fbm(x, y, 20, 4, 3), k = h2(Int(floor(u)) % 12, Int(r), 5)
    return ((1 - t * t) * 0.7 + f * 0.6, mix(hex(0xa8402a), hex(0xd9694a), k * 0.7 + g * 0.5) * mixf(0.6, 1.05, ss(0, 0.25, f)) * mixf(1, 0.72, t * t))
}

// MARK: carved hieroglyphs (system font Noto Sans Egyptian Hieroglyphs)
func drawMask(_ w: Int, _ h: Int, _ f: (CGContext) -> Void) -> [Float] {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
    c.setFillColor(gray: 0, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: w, height: h)); c.setFillColor(gray: 1, alpha: 1); c.setStrokeColor(gray: 1, alpha: 1)
    let g = NSGraphicsContext(cgContext: c, flipped: false); NSGraphicsContext.current = g; f(c)
    let d = c.data!.assumingMemoryBound(to: UInt8.self); return (0..<w * h).map { Float(d[$0]) / 255 }
}
func blur(_ a: [Float], _ w: Int, _ h: Int, _ r: Int) -> [Float] {
    var s = a
    for _ in 0..<2 {
        let p = s; s = par(w, h, Float(0)) { x, y in var t: Float = 0; for k in -r...r { t += p[y * w + pm(x + k, w)] }; return t / Float(2 * r + 1) }
        let q = s; s = par(w, h, Float(0)) { x, y in var t: Float = 0; for k in -r...r { t += q[pm(y + k, h) * w + x] }; return t / Float(2 * r + 1) }
    }
    return s
}
let signs = Array("𓂀𓅓𓆣𓇳𓋹𓃭𓅃𓆓𓈖𓊹𓏏𓀭𓁹𓂋𓃀𓄿𓅱𓆑𓇋𓇼𓉐𓊪𓋴𓌳𓍿𓎛𓎡𓐍𓃠𓃒𓅆𓆛𓇯𓊖𓋔𓌀𓍯𓎟𓏛")
func glyphWall(_ name: String, _ lo: UInt32, _ hi: UInt32, _ paints: [UInt32], wear: Float) {
    let cols = 5, rows = 6
    let m = drawMask(N, N) { c in
        let cw = CGFloat(N) / CGFloat(cols), ch = CGFloat(N) / CGFloat(rows)
        for i in 0..<cols { c.fill(CGRect(x: CGFloat(i) * cw - 3, y: 0, width: 6, height: CGFloat(N))) }
        for i in 0..<cols { for j in 0..<rows {
            let g = String(signs[Int(h2(i, j, name.count) * 997) % signs.count])
            let two = h2(i, j, 5) > 0.62, sz = two ? cw * 0.5 : cw * 0.74
            let a: [NSAttributedString.Key: Any] = [.font: NSFont(name: "NotoSansEgyptianHieroglyphs-Regular", size: sz) ?? NSFont.systemFont(ofSize: sz), .foregroundColor: NSColor.white, .strokeColor: NSColor.white, .strokeWidth: -5]
            func put(_ s: String, _ cx: CGFloat, _ cy: CGFloat) { let t = NSAttributedString(string: s, attributes: a), b = t.boundingRect(with: .zero, options: [.usesDeviceMetrics]); t.draw(at: NSPoint(x: cx - b.midX, y: cy - b.midY)) }
            let x = (CGFloat(i) + 0.5) * cw, y = (CGFloat(j) + 0.5) * ch
            if two { put(g, x, y + ch * 0.23); put(String(signs[Int(h2(i, j, 31) * 991) % signs.count]), x, y - ch * 0.23) } else { put(g, x, y) }
        } }
    }
    let soft = blur(m, N, N, 3)
    surface(name, 22) { x, y in
        let px = Int(x * Float(N)), py = Int(y * Float(N)), k = py * N + px, s = soft[k]
        let g = fbm(x, y, 24, 5, 7), big = fbm(x, y, 3, 4, 13)
        let joint = min(ss(0, 0.004, abs(y - 0.5)), ss(0, 0.004, min(y, 1 - y)))
        var c = mix(hex(lo), hex(hi), 0.5 + (g - 0.5) * 0.9 + (big - 0.5) * 0.8)
        let ci = Int(x * 5), cj = Int(y * 6), paint = hex(paints[Int(h2(ci, cj, 3) * 100) % paints.count])
        c = mix(c * mixf(1, 0.72, s), paint * (0.75 + 0.5 * g), ss(0.35, 0.65, s) * mixf(1, ss(0.3, 0.62, big + (g - 0.5) * 0.7), wear))
        return ((1 - s) * 0.9 + g * 0.3 + joint * 0.5, c * mixf(0.7, 1, joint))
    }
}
glyphWall("glyph_sand", 0xc99554, 0xf2cf92, [0x1f4fb5, 0xb23a24, 0x1f8f7c, 0x7a4a1e], wear: 0.55)
glyphWall("glyph_white", 0xe2d6bd, 0xfdf6e6, [0x1c8fa0, 0x1f6fc0, 0x23a58e], wear: 0.15)
glyphWall("glyph_red", 0xa8522e, 0xdf8d58, [0xf2c65a, 0x1f8f8c, 0xf6e4c0], wear: 0.45)

// star ceiling (as in the pyramid of Unas)
surface("ceiling_stars", 14) { x, y in
    let n = 7, X = x * Float(n), Y = y * Float(n), u = X - floor(X) - 0.5, v = Y - floor(Y) - 0.5
    let a = atan2(u, -v), r = (u * u + v * v).squareRoot(), k = 2 * Float.pi / 5, f = abs(a / k - (a / k).rounded()) * 2
    let e = 0.4 * mixf(1, 0.2, pow(f, 0.62)) - r, s = ss(-0.012, 0.02, e), dot = ss(0.075, 0.05, r), g = fbm(x, y, 20, 5, 3)
    var c = mix(hex(0x123a86), hex(0x1d59b8), g * 1.3); c = mix(c, hex(0xf7cf5a) * (0.8 + 0.35 * g), s); c = mix(c, hex(0xc93e2a), dot)
    return (s * 0.4 + g * 0.35, c)
}
// painted frieze band, 1024x256
surface("frieze", 12, w: 1024, h: 256) { x, y in
    let g = fbm(x, y, 16, 5, 3), n: Float = 8, X = x * n, i = Int(X), u = abs(X - Float(i) - 0.5) * 2
    var c = hex(0xf4e2b4), hgt: Float = 0.5
    if y < 0.1 || y > 0.9 { c = hex(0xe5a52a); hgt = 1 } else if y < 0.18 || y > 0.82 { c = hex(0x1f4fb5) } else if y < 0.22 || y > 0.78 { c = hex(0xb8341f) } else {
        let v = (y - 0.22) / 0.56, p = u - sin((1 - v) * .pi * 0.62) * 0.92
        c = p < 0 ? (p < -0.34 ? hex(0xe5a52a) : (i % 2 == 0 ? hex(0x1c8f86) : hex(0xb8341f))) : hex(0x17336f); hgt = p < 0 ? 0.9 : 0.4
    }
    return (hgt * 0.6 + g * 0.35, c * (0.78 + 0.42 * g))
}
// golden panel
surface("gold", 8) { x, y in
    let g = fbm(x, y, 14, 5, 3), c = min(abs(x * 4 - (x * 4).rounded()), abs(y * 4 - (y * 4).rounded()))
    return (ss(0, 0.05, c) * 0.8 + g * 0.6, mix(hex(0xd08a16), hex(0xffd35c), g * 1.2 + ss(0, 0.05, c) * 0.15))
}
// water: colour is set by the material, this is only the normal map
do {
    let f: (Float, Float) -> Float = { x, y in sin((x * 3 + n2(x, y, 5, 5) * 0.55) * 2 * .pi) * 0.25 + fbm(x, y, 7, 4, 4) * 1.6 }
    let s = par(512, 512, Float(0)) { x, y in f(Float(x) / 512, Float(y) / 512) }
    save(par(512, 512, V3.zero) { x, y in simd_normalize(V3(-(s[y * 512 + pm(x + 1, 512)] - s[y * 512 + pm(x - 1, 512)]) * 6, (s[pm(y + 1, 512) * 512 + x] - s[pm(y - 1, 512) * 512 + x]) * 6, 1)) * 0.5 + 0.5 }, 512, 512, "water_n", 0.92)
}

// MARK: skies (equirectangular 2:1)
struct Sky { var name: String, top: UInt32, mid: UInt32, low: UInt32, ground: UInt32, sun: UInt32, sunAz: Float, sunEl: Float, cloud: UInt32, cover: Float, stars: Bool }
let skies = [
    Sky(name: "sky_saqqara", top: 0x3f8fd8, mid: 0x9fd2ee, low: 0xffe3b0, ground: 0xe9b870, sun: 0xfff0c0, sunAz: 0.62, sunEl: 0.42, cloud: 0xffffff, cover: 0.52, stars: false),
    Sky(name: "sky_dahshur", top: 0x5a6fc4, mid: 0xe59aa0, low: 0xffd08a, ground: 0xe0a066, sun: 0xffe0a0, sunAz: 0.6, sunEl: 0.2, cloud: 0xffd9c4, cover: 0.5, stars: false),
    Sky(name: "sky_giza", top: 0x1f78d0, mid: 0x6fc0f0, low: 0xf6ecd0, ground: 0xeec488, sun: 0xffffff, sunAz: 0.64, sunEl: 0.6, cloud: 0xffffff, cover: 0.48, stars: false),
    Sky(name: "sky_sphinx", top: 0x4a7fc8, mid: 0xf2c288, low: 0xffb35c, ground: 0xe0a050, sun: 0xffe6a0, sunAz: 0.58, sunEl: 0.24, cloud: 0xffe2b8, cover: 0.5, stars: false),
    Sky(name: "sky_night", top: 0x0a1238, mid: 0x24367c, low: 0x7a62a0, ground: 0x4a4468, sun: 0xe8f0ff, sunAz: 0.6, sunEl: 0.4, cloud: 0x5868a8, cover: 0.42, stars: true),
    Sky(name: "sky_meroe", top: 0x2f7ec0, mid: 0xf0b890, low: 0xff9a58, ground: 0xc86a38, sun: 0xfff0c8, sunAz: 0.66, sunEl: 0.32, cloud: 0xffe8d8, cover: 0.45, stars: false),
    Sky(name: "sky_home", top: 0x2a7fd6, mid: 0x86c8f2, low: 0xe6f3f4, ground: 0x8fb86a, sun: 0xfffbe8, sunAz: 0.62, sunEl: 0.5, cloud: 0xffffff, cover: 0.5, stars: false),
]
for s in skies {
    let w = 2048, h = 1024
    save(par(w, h, V3.zero) { px, py in
        let x = Float(px) / Float(w), el = 0.5 - (Float(py) + 0.5) / Float(h) // -0.5...0.5 (×π)
        if el < 0 { return mix(hex(s.low), hex(s.ground), ss(0, 0.02, -el)) * mixf(1, 0.72, -el * 2) }
        var c = mix(hex(s.low), hex(s.mid), ss(0, 0.13, el)); c = mix(c, hex(s.top), ss(0.08, 0.42, el))
        let e = el * .pi, a = x * 2 * .pi, d = V3(cos(e) * sin(a), sin(e), cos(e) * cos(a))
        let se = s.sunEl * .pi / 2, sa = s.sunAz * 2 * .pi, sd = V3(cos(se) * sin(sa), sin(se), cos(se) * cos(sa)), ca = simd_dot(d, sd)
        if s.stars { let q = h2(px / 2, py / 2, 9); if q > 0.9982 { c += V3(repeating: 0.75 * ss(0.03, 0.2, el) * h2(px / 2, py / 2, 2)) }; let mw = fbm(x, el, 6, 5, 77); c += V3(0.12, 0.09, 0.2) * ss(0.45, 0.8, mw) * ss(0.35, 0, abs(el - 0.28 - 0.1 * sin(a))) }
        c += hex(s.sun) * (pow(max(ca, 0), 14) * 0.28 + pow(max(ca, 0), 160) * 0.45)
        // soft cumulus: two octaves of warped noise flattened toward the horizon
        let cy = min(0.999, pow(el * 2, 0.62)), wv = fbm(x, cy, 5, 3, 31), n = fbm(x - floor(x), cy, 6, 6, 5 + s.name.count) + (wv - 0.5) * 0.35
        let cov = ss(1 - s.cover, 1 - s.cover + 0.17, n) * ss(0.015, 0.08, el) * ss(0.48, 0.3, el)
        let lit = ss(-0.08, 0.1, n - fbm(x, min(0.999, cy + 0.05), 6, 6, 5 + s.name.count) - (wv - 0.5) * 0.2)
        c = mix(c, mix(mix(hex(s.mid), hex(s.cloud), 0.45), hex(s.cloud), lit), cov * 0.9)
        c = mix(c, V3.one, ss(0.9975, 0.9988, ca)); return c
    }, w, h, s.name, 0.9)
}
// torch-lit interior used only for reflections and ambient light
save(par(512, 256, V3.zero) { px, py in
    let x = Float(px) / 512, y = Float(py) / 256; var c = mix(hex(0x5a4a5c), hex(0x3a2a20), y)
    for k in 0..<6 { let dx = min(abs(x - Float(k) / 6 - 0.08), 1 - abs(x - Float(k) / 6 - 0.08)) * 2, dy = y - 0.42; c += hex(0xffa040) * exp(-(dx * dx + dy * dy) * 110) * 1.3 }
    return c + hex(0x7a90c0) * exp(-pow(y, 2) * 30) * 0.5
}, 512, 256, "env_inside")

// MARK: sprites (with alpha)
func sprite(_ name: String, _ w: Int, _ h: Int, _ f: (Float, Float) -> (V3, Float)) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: w * 4, bitsPerPixel: 32)!
    for y in 0..<h { for x in 0..<w { let (c, a) = f((Float(x) + 0.5) / Float(w) * 2 - 1, (Float(y) + 0.5) / Float(h) * 2 - 1), k = (y * w + x) * 4, al = sat(a)
        rep.bitmapData![k] = UInt8(sat(c.x * al) * 255); rep.bitmapData![k + 1] = UInt8(sat(c.y * al) * 255); rep.bitmapData![k + 2] = UInt8(sat(c.z * al) * 255); rep.bitmapData![k + 3] = UInt8(al * 255) } }
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png")); print(name)
}
sprite("p_soft", 64, 64) { x, y in (V3.one, pow(max(0, 1 - (x * x + y * y).squareRoot()), 1.8)) }
sprite("p_spark", 64, 64) { x, y in let r = (x * x + y * y).squareRoot(); return (V3.one, pow(max(0, 1 - r), 3) + max(0, 1 - r) * (0.02 / (abs(x * y) * 6 + 0.02))) }
sprite("p_smoke", 128, 128) { x, y in let r = (x * x + y * y).squareRoot(); return (V3.one, pow(max(0, 1 - r), 1.2) * (0.35 + 0.9 * fbm(x * 0.5 + 0.5, y * 0.5 + 0.5, 4, 4, 6))) }
sprite("p_ring", 128, 128) { x, y in let r = (x * x + y * y).squareRoot(); return (V3.one, exp(-pow((r - 0.78) * 14, 2))) }
sprite("shaft", 64, 256) { x, y in (V3.one, pow(max(0, 1 - abs(x)), 1.4) * pow(sat(0.5 - y * 0.5), 1.1)) }
sprite("rays", 256, 256) { x, y in let r = (x * x + y * y).squareRoot(), a = atan2(y, x); return (V3.one, max(0, 1 - r) * (0.35 + 0.65 * ss(0.1, 0.9, 0.5 + 0.5 * cos(a * 12)))) }
sprite("shadow", 128, 128) { x, y in (V3.zero, 0.55 * ss(1, 0.1, (x * x + y * y).squareRoot())) }

// MARK: flags from the website's own SVGs
let src = try! String(contentsOfFile: repo + "/app/flags.ts", encoding: .utf8)
func grab(_ k: String) -> String { let r = src.range(of: "const \(k) =")!; let s = src[r.upperBound...].drop { $0 == " " || $0 == "\n" }; let q = s.first!; let b = s.dropFirst(); return String(b[..<b.firstIndex(of: q)!]) }
func star(_ cx: Double, _ cy: Double, _ r: Double) -> String { "<polygon points=\"" + (0..<10).map { i in let rr = i % 2 == 0 ? r : r * 0.4, a = -Double.pi / 2 + Double(i) * .pi / 5; return "\(cx + rr * cos(a)),\(cy + rr * sin(a))" }.joined(separator: " ") + "\"/>" }
let eb = src.range(of: "const EAGLE_HALF = [")!, ee = src.range(of: "].join(\" \")")!
let eagle = src[eb.upperBound..<ee.lowerBound].split(separator: "\n").compactMap { l in l.contains("\"") ? String(l.split(separator: "\"")[1]) : nil }.joined(separator: " ")
let stars = [(24.5, 18.0), (31, 14), (38.5, 11.8), (45.5, 11.8), (53, 14), (59.5, 18)].map { star($0.0, $0.1, 2.7) }.joined()
let svgs: [(String, String, Int)] = [("flag_ch", grab("SWISS"), 256),
    ("flag_xk", grab("KOSOVO").replacingOccurrences(of: "${KOSOVO_MAP}", with: grab("KOSOVO_MAP")).replacingOccurrences(of: "${KOSOVO_STARS.map(([x, y]) => star(x, y, 2.7)).join(\"\")}", with: stars), 358),
    ("flag_se", "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 16 10\"><path fill=\"#006aa7\" d=\"M0 0h16v10H0z\"/><path fill=\"#fecc02\" d=\"M5 0h2v10H5zM0 4h16v2H0z\"/></svg>", 410),
    ("flag_al", grab("ALBANIA").replacingOccurrences(of: "${EAGLE_HALF}", with: eagle), 358)]
for (n, s, w) in svgs {
    let im = NSImage(data: Data(s.utf8))!, rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: 256, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep); im.draw(in: NSRect(x: 0, y: 0, width: w, height: 256))
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(n).png")); print(n)
}

// MARK: tattoos, one sheet per man: left half is the left arm, shoulder at the top, wrist at the bottom
let eagleOnly = "<svg xmlns=\"http://www.w3.org/2000/svg\" " + { let a = grab("ALBANIA").replacingOccurrences(of: "${EAGLE_HALF}", with: eagle); return String(a[a.range(of: "viewBox")!.lowerBound...]).replacingOccurrences(of: "#[eEdDcC][0-9a-fA-F]{5}", with: "none", options: .regularExpression) }()
func tattoo(_ who: String, _ draw: (NSGraphicsContext) -> Void) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let c = NSGraphicsContext(bitmapImageRep: rep)!; NSGraphicsContext.current = c; NSColor.black.set(); draw(c); c.flushGraphics()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/tattoo_\(who).png")); print("tattoo_" + who)
}
func pts(_ p: [(Double, Double)], _ w: Double, close: Bool = false, fill: Bool = false) { let b = NSBezierPath(); b.move(to: NSPoint(x: p[0].0, y: 1024 - p[0].1)); for q in p.dropFirst() { b.line(to: NSPoint(x: q.0, y: 1024 - q.1)) }; if close { b.close() }; b.lineWidth = w; b.lineJoinStyle = .miter; if fill { b.fill() } else { b.stroke() } }
func band(_ x: Double, _ y: Double, _ h: Double) { NSBezierPath(rect: NSRect(x: x, y: 1024 - y - h, width: 512, height: h)).fill() }
func zig(_ x: Double, _ y: Double, _ h: Double, _ n: Int, fill: Bool = true) { for i in 0..<n { let s = 512 / Double(n), a = x + Double(i) * s; pts([(a, y + h), (a + s / 2, y), (a + s, y + h)], 7, close: fill, fill: fill) } }
func eagleAt(_ x: Double, _ y: Double, _ w: Double) { let im = NSImage(data: Data(eagleOnly.utf8))!, h = w * Double(im.size.height / im.size.width); im.draw(in: NSRect(x: x - w / 2, y: 1024 - y - h / 2, width: w, height: h)) }
func ring(_ x: Double, _ y: Double, _ r: Double, _ w: Double) { let b = NSBezierPath(ovalIn: NSRect(x: x - r, y: 1024 - y - r, width: r * 2, height: r * 2)); b.lineWidth = w; b.stroke() }
func word(_ s: String, _ x: Double, _ y: Double, _ size: Double) { let a = NSAttributedString(string: s, attributes: [.font: NSFont(name: "Georgia-Bold", size: size)!, .foregroundColor: NSColor.black]), z = a.size(); NSGraphicsContext.saveGraphicsState(); let t = NSAffineTransform(); t.translateX(by: x, yBy: 1024 - y); t.rotate(byDegrees: -90); t.concat(); a.draw(at: NSPoint(x: -z.width / 2, y: -z.height / 2)); NSGraphicsContext.restoreGraphicsState() }
func peaks(_ x: Double, _ y: Double, _ k: Double) { pts([(x, y + 90 * k), (x + 80 * k, y + 20 * k), (x + 120 * k, y + 50 * k), (x + 200 * k, y - 60 * k), (x + 260 * k, y + 20 * k), (x + 300 * k, y - 10 * k), (x + 400 * k, y + 90 * k)], 9); pts([(x + 168 * k, y - 16 * k), (x + 190 * k, y + 4 * k), (x + 204 * k, y - 12 * k), (x + 226 * k, y - 22 * k)], 6) }
func pyramid(_ x: Double, _ y: Double, _ r: Double) { pts([(x - r, y + r * 0.75), (x, y - r * 0.85), (x + r, y + r * 0.75)], 9, close: true); pts([(x, y - r * 0.85), (x + r * 0.3, y + r * 0.75)], 6); for i in 1...3 { let f = Double(i) / 4; pts([(x - r * f, y - r * 0.85 + 1.6 * r * f), (x + r * 0.3 * f, y - r * 0.85 + 1.6 * r * f)], 4) } }
func sunray(_ x: Double, _ y: Double, _ r: Double) { ring(x, y, r * 0.55, 8); for i in 0..<12 { let a = Double(i) * .pi / 6; pts([(x + cos(a - 0.12) * r * 0.65, y + sin(a - 0.12) * r * 0.65), (x + cos(a) * r, y + sin(a) * r), (x + cos(a + 0.12) * r * 0.65, y + sin(a + 0.12) * r * 0.65)], 1, close: true, fill: true) } }
tattoo("dad") { _ in eagleAt(256, 650, 250); band(0, 850, 16); zig(0, 872, 34, 10); band(0, 912, 10); band(512, 400, 12); zig(512, 418, 40, 9); pyramid(768, 660, 105); sunray(768, 800, 46); band(512, 890, 22) }
tattoo("astrit") { _ in pyramid(256, 640, 110); word("NOAR", 256, 880, 60); peaks(570, 660, 1); band(512, 780, 10); zig(512, 796, 30, 12, fill: false); band(512, 834, 10); eagleAt(768, 440, 190) }
tattoo("agron") { _ in for i in 0..<4 { zig(0, 380 + Double(i) * 62, 56, 7 + i) }; eagleAt(256, 770, 250); word("MALSIJA", 768, 680, 104); band(512, 380, 26); band(512, 418, 8); band(512, 930, 26) }
tattoo("bekim") { _ in sunray(256, 650, 120); band(0, 810, 8); zig(0, 824, 44, 8); band(0, 874, 8); eagleAt(768, 670, 260) }
tattoo("ndreca") { _ in peaks(56, 640, 1); band(0, 770, 14); zig(0, 796, 44, 9); band(0, 850, 8); eagleAt(768, 650, 260); band(512, 840, 12); band(512, 862, 5) }
