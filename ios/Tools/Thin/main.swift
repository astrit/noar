import Foundation
import simd

// Thins sculpted models to about a third: folds edges away where the surface is flat and the paint is even.
// Usage: thin <folder from Tools/Sculpt> <Noar/Resources/Models> [names…]
// Always start from freshly sculpted models: running it on its own output thins them again.
struct V { var p: SIMD3<Double>, c: SIMD3<Double>, raw: Data }
struct Q { var a = simd_double3x3(), b = SIMD3<Double>(), c = 0.0 // sum of squared distances to planes
    mutating func add(_ n: SIMD3<Double>, _ d: Double, _ w: Double) { a = a + simd_double3x3(n * n.x * w, n * n.y * w, n * n.z * w); b += n * d * w; c += d * d * w }
    static func + (l: Q, r: Q) -> Q { Q(a: l.a + r.a, b: l.b + r.b, c: l.c + r.c) }
    func error(_ p: SIMD3<Double>) -> Double { simd_dot(p, a * p) + 2 * simd_dot(b, p) + c } }
struct Model { var head: Data, v: [V], t: [SIMD3<Int32>] }

func read(_ u: URL) -> Model {
    let d = try! (Data(contentsOf: u) as NSData).decompressed(using: .lzfse) as Data
    return d.withUnsafeBytes { b in
        let vc = Int(b.loadUnaligned(fromByteOffset: 4, as: UInt32.self)), ic = Int(b.loadUnaligned(fromByteOffset: 8, as: UInt32.self)), o = 12 + vc * 24
        let v = (0..<vc).map { i -> V in let s = 12 + i * 24; func f(_ k: Int) -> Double { Double(b.loadUnaligned(fromByteOffset: s + k, as: Float.self)) }; return V(p: SIMD3(f(0), f(4), f(8)), c: SIMD3(Double(b[s + 16]), Double(b[s + 17]), Double(b[s + 18])) / 255 + SIMD3(repeating: Double(b[s + 20]) / 255 * 0.6), raw: Data(b[s..<s + 24])) }
        func ix(_ i: Int) -> Int32 { vc < 65536 ? Int32(b.loadUnaligned(fromByteOffset: o + i * 2, as: UInt16.self)) : Int32(b.loadUnaligned(fromByteOffset: o + i * 4, as: UInt32.self)) }
        return Model(head: Data(b[0..<4]), v: v, t: (0..<ic / 3).map { SIMD3(ix($0 * 3), ix($0 * 3 + 1), ix($0 * 3 + 2)) }) }
}
func write(_ m: Model, _ u: URL) {
    var map = [Int32](repeating: -1, count: m.v.count), vs = Data(), n: Int32 = 0, idx: [Int32] = []
    for t in m.t { for k in 0..<3 { let i = Int(t[k]); if map[i] < 0 { map[i] = n; n += 1; vs += m.v[i].raw }; idx.append(map[i]) } }
    var d = m.head; for x in [UInt32(n), UInt32(idx.count)] { withUnsafeBytes(of: x) { d.append(contentsOf: $0) } }; d += vs
    if n < 65536 { idx.map { UInt16($0) }.withUnsafeBytes { d.append(contentsOf: $0) } } else { idx.map { UInt32($0) }.withUnsafeBytes { d.append(contentsOf: $0) } }
    try! ((d as NSData).compressed(using: .lzfse) as Data).write(to: u)
}
func thin(_ m: Model, to goal: Int) -> Model {
    var t = m.t, q = [Q](repeating: Q(), count: m.v.count); let P = m.v.map(\.p), C = m.v.map(\.c); var gone = [Bool](repeating: false, count: t.count), alive = t.count
    func normal(_ a: Int32, _ b: Int32, _ c: Int32) -> SIMD3<Double> { simd_cross(P[Int(b)] - P[Int(a)], P[Int(c)] - P[Int(a)]) }
    for f in t { let n = normal(f.x, f.y, f.z), l = simd_length(n); if l > 0 { let u = n / l, d = -simd_dot(u, P[Int(f.x)]); for k in 0..<3 { q[Int(f[k])].add(u, d, l) } } }
    // keep open rims where they are
    var edges: [UInt64: Int] = [:]; for f in t { for k in 0..<3 { let a = min(f[k], f[(k + 1) % 3]), b = max(f[k], f[(k + 1) % 3]); edges[UInt64(a) << 32 | UInt64(b), default: 0] += 1 } }
    var rim = [Bool](repeating: false, count: m.v.count); for (e, k) in edges where k == 1 { rim[Int(e >> 32)] = true; rim[Int(e & 0xffffffff)] = true }; edges = [:]
    var lo = P[0], hi = P[0]; for p in P { lo = simd_min(lo, p); hi = simd_max(hi, p) }; let size = simd_length(hi - lo)
    var round = 0
    while alive > goal, round < 60 {
        t = zip(t, gone).filter { !$0.1 }.map(\.0); gone = [Bool](repeating: false, count: t.count)
        var start = [Int32](repeating: 0, count: m.v.count + 1); for f in t { for k in 0..<3 { start[Int(f[k]) + 1] += 1 } }; for i in 1..<start.count { start[i] += start[i - 1] }
        var fill = start, near = [Int32](repeating: 0, count: t.count * 3); for (i, f) in t.enumerated() { for k in 0..<3 { near[Int(fill[Int(f[k])])] = Int32(i); fill[Int(f[k])] += 1 } }
        // the cheapest edges first; each corner of the mesh changes at most once a round
        var list: [(Double, Int32, Int32)] = []; list.reserveCapacity(t.count * 3)
        for f in t { for k in 0..<3 { let a = f[k], b = f[(k + 1) % 3]; if a > b { continue }
            let s = q[Int(a)] + q[Int(b)], dc = simd_length_squared(C[Int(a)] - C[Int(b)]), l2 = simd_length_squared(P[Int(a)] - P[Int(b)]), pay = (dc * 0.05 + 1e-5) * l2 * l2
            if !rim[Int(b)] || rim[Int(a)] { list.append((s.error(P[Int(a)]) + pay, a, b)) }; if !rim[Int(a)] || rim[Int(b)] { list.append((s.error(P[Int(b)]) + pay, b, a)) } } }
        list.sort { $0.0 < $1.0 }; var busy = [Bool](repeating: false, count: m.v.count), done = 0; let most = max(64, (alive - goal) / 2 + 1, 0); _ = size
        for (_, keep, drop) in list.prefix(max(200, list.count / 3)) {
            if done >= most { break }; let a = Int(keep), b = Int(drop); if busy[a] || busy[b] { continue }
            var ok = true, ring: [Int32] = []
            for i in start[b]..<start[b + 1] { let f = t[Int(near[Int(i)])]; for k in 0..<3 where f[k] != drop { ring.append(f[k]) }; if f.x == keep || f.y == keep || f.z == keep { continue }
                let g = SIMD3(f.x == drop ? keep : f.x, f.y == drop ? keep : f.y, f.z == drop ? keep : f.z), n0 = normal(f.x, f.y, f.z), n1 = normal(g.x, g.y, g.z); if simd_dot(n0, n1) <= 0.3 * simd_length(n0) * simd_length(n1) || simd_length(n1) < 1e-14 { ok = false; break } }
            if !ok { continue }
            var shared = Set<Int32>(); for i in start[a]..<start[a + 1] { let f = t[Int(near[Int(i)])]; for k in 0..<3 where f[k] != keep { shared.insert(f[k]) } }
            if shared.intersection(ring).count > 2 { continue } // would pinch the surface
            for i in start[b]..<start[b + 1] { let j = Int(near[Int(i)]); var f = t[j]; if f.x == keep || f.y == keep || f.z == keep { if !gone[j] { gone[j] = true; alive -= 1 }; continue }; for k in 0..<3 where f[k] == drop { f[k] = keep }; t[j] = f }
            q[a] = q[a] + q[b]; for r in ring { busy[Int(r)] = true }; for r in shared { busy[Int(r)] = true }; busy[a] = true; busy[b] = true; done += 1
        }
        round += 1; if done == 0 { break }
    }
    var o = m; o.t = zip(t, gone).filter { !$0.1 }.map(\.0); return o
}

let dir = URL(fileURLWithPath: CommandLine.arguments[1]), out = URL(fileURLWithPath: CommandLine.arguments[2]), only = CommandLine.arguments.dropFirst(3)
let files = try! FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil).filter { $0.pathExtension == "nmsh" }.sorted { $0.path < $1.path }.filter { f in only.isEmpty || only.contains(f.deletingPathExtension().lastPathComponent) }
let lock = NSLock(); var sums = (0, 0)
DispatchQueue.concurrentPerform(iterations: files.count) { i in
    let u = files[i], n = u.deletingPathExtension().lastPathComponent, m = read(u), lo = n.hasSuffix("_lo"), c = m.t.count
    let a = thin(m, to: min(c, max(lo ? 420 : 1200, Int(Double(c) * (lo ? 0.2 : 0.33))))); write(a, out.appendingPathComponent(n + ".nmsh"))
    lock.withLock { sums.0 += c; sums.1 += a.t.count; if c > 60000 || n == "scarab_lo" { print(n, c, "->", a.t.count) } }
}
print("all", files.count, sums)
