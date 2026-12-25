// Tiny sculpting kit: signed-distance shapes -> smooth meshes (surface nets) with
// baked colour, ambient occlusion, roughness and metalness per vertex.
import Foundation
import simd

typealias V3 = SIMD3<Float>
typealias SDF = (V3) -> Float

func hex(_ v: UInt32) -> V3 { V3(Float((v >> 16) & 255), Float((v >> 8) & 255), Float(v & 255)) / 255 }
func sat(_ x: Float) -> Float { min(max(x, 0), 1) }
func mixf(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = sat((x - a) / (b - a)); return t * t * (3 - 2 * t) }

// MARK: noise
func hash3(_ x: Int32, _ y: Int32, _ z: Int32) -> Float {
    var h = UInt32(bitPattern: x &* 374761393 &+ y &* 668265263 &+ z &* 1274126177)
    h = (h ^ (h >> 13)) &* 1274126177
    return Float((h ^ (h >> 16)) & 0xffff) / 65535
}
func noise(_ p: V3) -> Float {
    let i = p.rounded(.down), f = p - i, u = f * f * (3 - 2 * f)
    let x = Int32(i.x), y = Int32(i.y), z = Int32(i.z)
    func l(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
    return l(l(l(hash3(x, y, z), hash3(x + 1, y, z), u.x), l(hash3(x, y + 1, z), hash3(x + 1, y + 1, z), u.x), u.y),
             l(l(hash3(x, y, z + 1), hash3(x + 1, y, z + 1), u.x), l(hash3(x, y + 1, z + 1), hash3(x + 1, y + 1, z + 1), u.x), u.y), u.z)
}
func fbm(_ p: V3) -> Float { (noise(p) * 0.55 + noise(p * 2.1) * 0.28 + noise(p * 4.3) * 0.17) - 0.5 }

// MARK: shapes
func sphere(_ c: V3, _ r: Float) -> SDF { { simd_length($0 - c) - r } }
func ellipsoid(_ c: V3, _ r: V3) -> SDF {
    { p in
        let q = p - c
        let k0 = simd_length(q / r), k1 = simd_length(q / (r * r))
        return k1 < 1e-6 ? -r.min() : k0 * (k0 - 1) / k1
    }
}
func box(_ c: V3, _ h: V3, _ r: Float = 0) -> SDF {
    { p in
        let q = simd_abs(p - c) - h + r
        return simd_length(simd_max(q, .zero)) + min(q.max(), 0) - r
    }
}
/// Capsule whose radius tapers from r1 to r2
func cone(_ a: V3, _ b: V3, _ r1: Float, _ r2: Float) -> SDF {
    let ba = b - a, l2 = simd_dot(ba, ba)
    return { p in
        let t = sat(simd_dot(p - a, ba) / l2)
        return simd_length(p - a - ba * t) - mixf(r1, r2, t)
    }
}
func torus(_ c: V3, _ R: Float, _ r: Float, _ m: simd_quatf = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)) -> SDF {
    let inv = m.inverse
    return { p in
        let q = inv.act(p - c)
        let d = simd_length(SIMD2(q.x, q.z)) - R
        return simd_length(SIMD2(d, q.y)) - r
    }
}
func cylinder(_ c: V3, _ r: Float, _ h: Float, _ round: Float = 0.01) -> SDF {
    { p in
        let q = p - c
        let d = SIMD2(simd_length(SIMD2(q.x, q.z)) - r + round, abs(q.y) - h + round)
        return min(max(d.x, d.y), 0) + simd_length(simd_max(d, .zero)) - round
    }
}
func rot(_ deg: Float, _ axis: V3) -> simd_quatf { simd_quatf(angle: deg * .pi / 180, axis: axis) }
func turned(_ s: @escaping SDF, _ q: simd_quatf, _ pivot: V3 = .zero) -> SDF { let i = q.inverse; return { s(i.act($0 - pivot) + pivot) } }
func both(_ s: @escaping SDF) -> SDF { { s(V3(abs($0.x), $0.y, $0.z)) } }
func isect(_ a: @escaping SDF, _ b: @escaping SDF) -> SDF { { max(a($0), b($0)) } }
func minus(_ a: @escaping SDF, _ b: @escaping SDF) -> SDF { { max(a($0), -b($0)) } }
func bumpy(_ s: @escaping SDF, _ amp: Float, _ f: Float) -> SDF { { s($0) + fbm($0 * f) * amp } }

// MARK: sculpt
/// 1 = full detail for close-ups; larger = lighter meshes for the run
nonisolated(unsafe) var lodScale: Float = 1

final class Sculpt {
    enum Op {
        case add(SDF, V3, Float, Float, Float)       // colour, blend, roughness, metalness
        case cut(SDF, V3?, Float)
        case paint(SDF, V3, Float, Float?, Float?)   // soft edge
        case shade((V3, V3) -> V3)                   // arbitrary recolour
        case warp((V3) -> Float)                     // displacement
    }
    let name: String, lo: V3, hi: V3, cell: Float
    var ops: [Op] = []
    /// Grid lines per axis; finer where the detail is (faces)
    var axes: ([Float], [Float], [Float])?
    var aoRadius: Float = 0.05, aoStrength: Float = 1
    init(_ name: String, _ lo: V3, _ hi: V3, _ cell: Float) { self.name = name; self.lo = lo; self.hi = hi; self.cell = cell * lodScale; aoRadius = cell * 7 }

    @discardableResult func add(_ s: @escaping SDF, _ c: UInt32, k: Float = 0, rough: Float = 0.7, metal: Float = 0) -> Sculpt { ops.append(.add(s, hex(c), k, rough, metal)); return self }
    @discardableResult func cut(_ s: @escaping SDF, _ c: UInt32? = nil, k: Float = 0.005) -> Sculpt { ops.append(.cut(s, c.map(hex), k)); return self }
    @discardableResult func paint(_ s: @escaping SDF, _ c: UInt32, soft: Float = 0.004, rough: Float? = nil, metal: Float? = nil) -> Sculpt { ops.append(.paint(s, hex(c), soft, rough, metal)); return self }
    @discardableResult func shade(_ f: @escaping (V3, V3) -> V3) -> Sculpt { ops.append(.shade(f)); return self }
    @discardableResult func warp(_ f: @escaping (V3) -> Float) -> Sculpt { ops.append(.warp(f)); return self }

    func dist(_ p: V3) -> Float {
        var d: Float = 1e3
        for op in ops {
            switch op {
            case let .add(s, _, k, _, _):
                let e = s(p)
                if k > 0 { let h = max(k - abs(d - e), 0) / k; d = min(d, e) - h * h * k * 0.25 } else { d = min(d, e) }
            case let .cut(s, _, k):
                let e = -s(p)
                if k > 0 { let h = max(k - abs(d - e), 0) / k; d = max(d, e) + h * h * k * 0.25 } else { d = max(d, e) }
            case let .warp(f): if d < 0.2 { d += f(p) }
            default: break
            }
        }
        return d
    }
    func look(_ p: V3) -> (V3, Float, Float) {
        var d: Float = 1e3, c = V3(repeating: 1), r: Float = 0.7, m: Float = 0
        for op in ops {
            switch op {
            case let .add(s, col, k, ro, me):
                let e = s(p), w = max(k * 0.25, cell * 0.6)
                let t = smooth(-w, w, d - e)
                c = c + (col - c) * t; r = mixf(r, ro, t); m = mixf(m, me, t)
                if k > 0 { let h = max(k - abs(d - e), 0) / k; d = min(d, e) - h * h * k * 0.25 } else { d = min(d, e) }
            case let .cut(s, col, _):
                let e = -s(p)
                if let col { c = c + (col - c) * smooth(-cell * 1.6, -cell * 0.2, e - d) }
                d = max(d, e)
            case let .paint(s, col, soft, ro, me):
                let t = 1 - smooth(-soft, soft, s(p))
                c = c + (col - c) * t
                if let ro { r = mixf(r, ro, t) }; if let me { m = mixf(m, me, t) }
            case let .shade(f): c = f(p, c)
            case let .warp(f): d += f(p)
            }
        }
        return (c, r, m)
    }

    func build() -> Mesh {
        let n = ((hi - lo) / cell).rounded(.up)
        let (ax, ay, az) = axes ?? ((0...Int(n.x)).map { lo.x + Float($0) * cell }, (0...Int(n.y)).map { lo.y + Float($0) * cell }, (0...Int(n.z)).map { lo.z + Float($0) * cell })
        let nx = ax.count, ny = ay.count, nz = az.count
        var g = [Float](repeating: 0, count: nx * ny * nz)
        g.withUnsafeMutableBufferPointer { b in
            nonisolated(unsafe) let b = b
            DispatchQueue.concurrentPerform(iterations: nz) { z in
                for y in 0..<ny { for x in 0..<nx {
                    b[x + nx * (y + ny * z)] = self.dist(V3(ax[x], ay[y], az[z]))
                } }
            }
        }
        func at(_ x: Int, _ y: Int, _ z: Int) -> Float { g[x + nx * (y + ny * z)] }
        var ids = [Int32](repeating: -1, count: g.count)
        var pos: [V3] = []
        let corners = (0..<8).map { ($0 & 1, ($0 >> 1) & 1, ($0 >> 2) & 1) }
        let edges = [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)]
        for z in 0..<nz - 1 { for y in 0..<ny - 1 { for x in 0..<nx - 1 {
            let v = corners.map { at(x + $0.0, y + $0.1, z + $0.2) }
            let neg = v.filter { $0 < 0 }.count
            if neg == 0 || neg == 8 { continue }
            var s = V3.zero, k: Float = 0
            for (a, b) in edges where (v[a] < 0) != (v[b] < 0) {
                let t = v[a] / (v[a] - v[b])
                let ca = corners[a], cb = corners[b]
                let pa = V3(Float(ca.0), Float(ca.1), Float(ca.2)), pb = V3(Float(cb.0), Float(cb.1), Float(cb.2))
                s += pa + (pb - pa) * t; k += 1
            }
            ids[x + nx * (y + ny * z)] = Int32(pos.count)
            let f = s / k; pos.append(V3(mixf(ax[x], ax[x + 1], f.x), mixf(ay[y], ay[y + 1], f.y), mixf(az[z], az[z + 1], f.z)))
        } } }
        var idx: [UInt32] = []
        func quad(_ a: Int32, _ b: Int32, _ c: Int32, _ d: Int32, _ flip: Bool) {
            if min(a, b, c, d) < 0 { return }
            let q = flip ? [a, c, b, a, d, c] : [a, b, c, a, c, d]
            idx += q.map { UInt32($0) }
        }
        func id(_ x: Int, _ y: Int, _ z: Int) -> Int32 { ids[x + nx * (y + ny * z)] }
        for z in 1..<nz - 1 { for y in 1..<ny - 1 { for x in 1..<nx - 1 {
            let a = at(x, y, z) < 0
            if a != (at(x + 1, y, z) < 0) { quad(id(x, y - 1, z - 1), id(x, y, z - 1), id(x, y, z), id(x, y - 1, z), !a) }
            if a != (at(x, y + 1, z) < 0) { quad(id(x - 1, y, z - 1), id(x - 1, y, z), id(x, y, z), id(x, y, z - 1), !a) }
            if a != (at(x, y, z + 1) < 0) { quad(id(x - 1, y - 1, z), id(x, y - 1, z), id(x, y, z), id(x - 1, y, z), !a) }
        } } }
        var out = Mesh(name: name)
        out.idx = idx
        out.v = [Vtx](repeating: Vtx(), count: pos.count)
        let chunk = 512
        out.v.withUnsafeMutableBufferPointer { b in
            nonisolated(unsafe) let b = b
            DispatchQueue.concurrentPerform(iterations: (pos.count + chunk - 1) / chunk) { ci in
                for i in ci * chunk..<min(pos.count, (ci + 1) * chunk) {
                    let p = pos[i], e = self.cell * 0.7
                    let nrm = simd_normalize(V3(self.dist(p + V3(e, 0, 0)) - self.dist(p - V3(e, 0, 0)),
                                                self.dist(p + V3(0, e, 0)) - self.dist(p - V3(0, e, 0)),
                                                self.dist(p + V3(0, 0, e)) - self.dist(p - V3(0, 0, e))) + V3(0, 1e-7, 0))
                    var occ: Float = 0, w: Float = 1
                    for s in 1...4 {
                        let h = self.aoRadius * Float(s) / 2
                        occ += max(0, h - self.dist(p + nrm * h)) / h * w; w *= 0.6
                    }
                    let ao = 1 - sat(occ * 0.42 * self.aoStrength) * 0.75
                    // average a few nearby looks so painted edges stay smooth
                    let t1 = simd_normalize(simd_cross(nrm, abs(nrm.y) < 0.9 ? V3(0, 1, 0) : V3(1, 0, 0))) * self.cell * 0.45, t2 = simd_cross(nrm, t1)
                    var c = V3.zero, r: Float = 0, m: Float = 0
                    for o in [V3.zero, t1, -t1, t2, -t2] { let l = self.look(p + o); c += l.0 / 5; r += l.1 / 5; m += l.2 / 5 }
                    b[i] = Vtx(p: p, n: nrm, c: simd_clamp(c * V3(mixf(1, ao, 0.88), ao, mixf(1, ao, 1.04)), .zero, .one), r: r, m: m)
                }
            }
        }
        return out
    }
}

struct Vtx { var p = V3.zero, n = V3(0, 1, 0), c = V3.one, r: Float = 0.7, m: Float = 0 }

struct Mesh {
    var name: String
    var v: [Vtx] = [], idx: [UInt32] = []
    mutating func append(_ o: Mesh) { let b = UInt32(v.count); v += o.v; idx += o.idx.map { $0 + b } }
    /// Two-sided strip of quads between two polylines
    mutating func ribbon(_ a: [V3], _ b: [V3], _ col: (Float) -> V3, rough: Float = 0.7) {
        for side in 0..<2 {
            let base = UInt32(v.count)
            for i in a.indices {
                let j = min(i + 1, a.count - 1), k = max(i - 1, 0)
                var n = simd_normalize(simd_cross(a[j] - a[k], b[i] - a[i] + V3(1e-6, 0, 0)))
                if (n.y < 0) != (side == 1) { n = -n }
                let c = col(Float(i) / Float(a.count - 1))
                v.append(Vtx(p: a[i], n: n, c: c, r: rough)); v.append(Vtx(p: b[i], n: n, c: c * 0.82, r: rough))
            }
            for i in 0..<UInt32(a.count - 1) {
                let q = base + i * 2, t: [UInt32] = [q, q + 1, q + 3, q, q + 3, q + 2]
                let fn = simd_cross(v[Int(t[1])].p - v[Int(t[0])].p, v[Int(t[2])].p - v[Int(t[0])].p)
                let ok = simd_dot(fn, v[Int(q)].n) > 0
                idx += ok ? t : [t[0], t[2], t[1], t[3], t[5], t[4]]
            }
        }
    }
    func write(_ dir: String) {
        var d = Data("NMSH".utf8)
        func put<T>(_ x: T) { withUnsafeBytes(of: x) { d.append(contentsOf: $0) } }
        put(UInt32(v.count)); put(UInt32(idx.count))
        for x in v {
            put(x.p.x); put(x.p.y); put(x.p.z)
            put(Int8(max(-127, min(127, x.n.x * 127)))); put(Int8(max(-127, min(127, x.n.y * 127)))); put(Int8(max(-127, min(127, x.n.z * 127)))); put(Int8(0))
            put(UInt8(sat(x.c.x) * 255)); put(UInt8(sat(x.c.y) * 255)); put(UInt8(sat(x.c.z) * 255)); put(UInt8(255))
            put(UInt8(sat(x.r) * 255)); put(UInt8(sat(x.m) * 255)); put(UInt8(0)); put(UInt8(0))
        }
        if v.count < 65536 { for i in idx { put(UInt16(i)) } } else { for i in idx { put(i) } }
        d = try! (d as NSData).compressed(using: .lzfse) as Data
        try! d.write(to: URL(fileURLWithPath: "\(dir)/\(name).nmsh"))
        print(name, v.count, "verts", d.count / 1024, "KB")
    }
}

/// Grid lines from a to b, `fine` apart between u and v and growing to `coarse` outside
func axis(_ a: Float, _ b: Float, _ u: Float, _ v: Float, _ fine: Float, _ coarse: Float) -> [Float] {
    var mid: [Float] = []; let n = Int(((v - u) / fine).rounded(.up)); for i in 0...n { mid.append(u + (v - u) * Float(i) / Float(n)) }
    var up: [Float] = [], x = v, d = fine; while x < b { d = min(coarse, d * 1.16); x += d; up.append(x) }
    var down: [Float] = []; x = u; d = fine; while x > a { d = min(coarse, d * 1.16); x -= d; down.append(x) }
    return down.reversed() + mid + up
}
