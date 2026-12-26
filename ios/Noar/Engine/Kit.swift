import SceneKit
import UIKit

typealias V3 = SIMD3<Float>
func hex(_ v: UInt32) -> V3 { V3(Float((v >> 16) & 255), Float((v >> 8) & 255), Float(v & 255)) / 255 }
extension V3 {
    var ui: UIColor { UIColor(red: CGFloat(x), green: CGFloat(y), blue: CGFloat(z), alpha: 1) }
    var linear: V3 { V3(pow(x, 2.2), pow(y, 2.2), pow(z, 2.2)) }
}
func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func lerp(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
func clamp01(_ x: Float) -> Float { min(max(x, 0), 1) }
func ease(_ x: Float) -> Float { let t = clamp01(x); return t * t * (3 - 2 * t) }
/// Frame-rate independent smoothing
func damp(_ a: Float, _ b: Float, _ rate: Float, _ dt: Float) -> Float { lerp(a, b, 1 - exp(-rate * dt)) }
func damp(_ a: V3, _ b: V3, _ rate: Float, _ dt: Float) -> V3 { lerp(a, b, 1 - exp(-rate * dt)) }

struct Rand {
    var s: UInt64
    init(_ seed: Int) { s = UInt64(bitPattern: Int64(seed)) &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> Float { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Float(s >> 40) / Float(1 << 24) }
    mutating func range(_ a: Float, _ b: Float) -> Float { a + (b - a) * next() }
    mutating func int(_ n: Int) -> Int { min(n - 1, Int(next() * Float(n))) }
    mutating func pick<T>(_ a: [T]) -> T { a[int(a.count)] }
    mutating func chance(_ p: Float) -> Bool { next() < p }
}

/// All materials. Every world material shares a "curved world" vertex shader.
enum Mats {
    private static var cache: [String: SCNMaterial] = [:]
    private static let lock = NSRecursiveLock()

    /// Every material carries the shape of the road: hills, and up to three corners. See Road.
    static let bendArgs = """
    #pragma arguments
    float4x4 road;
    #pragma declaration
    float3 roadGo(float3 p, float4x4 m, thread float &yaw) {
        yaw = 0.0; if (m[2].w < 0.5) { return p; }
        float s = -p.z, h = 0.0, from = m[2].z; float2 o = float2(0.0);
        float2 k[3] = { m[1].xy, m[1].zw, m[2].xy };
        for (int i = 0; i < 3; i++) {
            if (k[i].y == 0.0 || s <= k[i].x) { break; }
            o += float2(sin(h), -cos(h)) * (k[i].x - from);
            float l = min(s - k[i].x, 12.0), r = 7.6394373 * k[i].y; float2 c = o + float2(cos(h), sin(h)) * r;
            h += l / r; o = c - float2(cos(h), sin(h)) * r; from = k[i].x + l;
        }
        o += float2(sin(h), -cos(h)) * (s - from) + float2(cos(h), sin(h)) * p.x - m[3].xy;
        yaw = h - m[3].z; float a = cos(m[3].z), b = sin(m[3].z);
        return float3(o.x * a + o.y * b, p.y, -m[0].w - (o.x * b - o.y * a));
    }

    """
    private static let hills = """
    float4 wp = scn_node.modelTransform * _geometry.position;
    float bd = clamp(road[0].z - wp.z - 4.0, 0.0, 110.0);
    float yaw = 0.0;
    wp.x += road[0].x * bd * bd;
    wp.y += road[0].y * bd * bd;

    """
    static let bendBody = hills + """
    wp.xyz = roadGo(wp.xyz, road, yaw);
    _geometry.position = scn_node.inverseModelTransform * wp;
    if (abs(yaw) > 0.0005) { float3 wn = (scn_node.modelTransform * float4(_geometry.normal, 0.0)).xyz; float ca = cos(yaw), sa = sin(yaw);
        _geometry.normal = normalize((scn_node.inverseModelTransform * float4(ca * wn.x - sa * wn.z, wn.y, sa * wn.x + ca * wn.z, 0.0)).xyz); }
    """
    /// Pictures that always face the camera are moved, not turned
    static let cardBody = hills + """
    float3 at = scn_node.modelTransform[3].xyz; wp.xyz += roadGo(at, road, yaw) - at;
    _geometry.position = scn_node.inverseModelTransform * wp;
    """
    /// For things that must not bend, like the pyramid: they turn as one piece around the door (road[3].w)
    private static let door = """
    float4 wp = scn_node.modelTransform * _geometry.position;
    float3 dr = float3(0.0, 0.0, -road[3].w); float bd = clamp(road[0].z - dr.z - 4.0, 0.0, 110.0), yaw = 0.0;
    float3 lift = float3(road[0].x, road[0].y, 0.0) * bd * bd, dg = roadGo(dr, road, yaw) + lift; float ca = cos(yaw), sa = sin(yaw);

    """
    private static let firmBody = door + """
    float3 dq = wp.xyz - dr; wp.xyz = dg + float3(ca * dq.x - sa * dq.z, dq.y, sa * dq.x + ca * dq.z);
    _geometry.position = scn_node.inverseModelTransform * wp;
    if (abs(yaw) > 0.0005) { float3 wn = (scn_node.modelTransform * float4(_geometry.normal, 0.0)).xyz;
        _geometry.normal = normalize((scn_node.inverseModelTransform * float4(ca * wn.x - sa * wn.z, wn.y, sa * wn.x + ca * wn.z, 0.0)).xyz); }
    """
    private static let firmCard = door + """
    float3 at = scn_node.modelTransform[3].xyz, dq = at - dr; wp.xyz += dg + float3(ca * dq.x - sa * dq.z, dq.y, sa * dq.x + ca * dq.z) - at;
    _geometry.position = scn_node.inverseModelTransform * wp;
    """
    static func firm(_ m: SCNMaterial) -> SCNMaterial {
        guard let k = m.name, !k.hasSuffix(" firm"), let g = m.shaderModifiers?[.geometry] else { return m }
        return named(k + " firm") { let c = m.copy() as! SCNMaterial; var s = m.shaderModifiers!; s[.geometry] = g.replacingOccurrences(of: bendBody, with: firmBody).replacingOccurrences(of: cardBody, with: firmCard); c.shaderModifiers = s; return c }
    }
    static func firm(_ n: SCNNode) { n.enumerateHierarchy { q, _ in if let g = q.geometry { let c = g.copy() as! SCNGeometry; c.name = g.name; c.materials = g.materials.map(firm); q.geometry = c } } }
    static func named(_ key: String, _ make: () -> SCNMaterial) -> SCNMaterial {
        lock.lock(); defer { lock.unlock() }
        if let m = cache[key] { return m }
        let m = make(); m.name = key
        if m.shaderModifiers?[.geometry] == nil { m.shaderModifiers = (m.shaderModifiers ?? [:]).merging([.geometry: bendArgs + "#pragma body\n" + (key.hasPrefix("glow") ? cardBody : bendBody)]) { a, _ in a } }
        m.setValue(current, forKey: "road")
        cache[key] = m; return m
    }
    static let straight = NSValue(scnMatrix4: SCNMatrix4(simd_float4x4()))
    private static var current = straight
    static func setRoad(_ m: simd_float4x4) {
        lock.lock(); defer { lock.unlock() }
        current = NSValue(scnMatrix4: SCNMatrix4(m)); for m in cache.values { m.setValue(current, forKey: "road") }
    }
    static func setStraight() { setRoad(simd_float4x4()) }

    /// Painted per vertex (colour, roughness, metalness): used by everything sculpted
    static func sculpt(_ tint: V3 = .one, glow: V3 = .zero) -> SCNMaterial {
        named("sculpt \(tint) \(glow)") {
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = tint.ui
            if glow != .zero { m.emission.contents = glow.ui }
            m.shaderModifiers = [
                .geometry: bendArgs + "#pragma varyings\nfloat2 rm;\n#pragma body\nout.rm = _geometry.texcoords[0];\n" + bendBody,
                .surface: "#pragma varyings\nfloat2 rm;\n#pragma body\n_surface.roughness = in.rm.x; _surface.metalness = in.rm.y;"]
            return m
        }
    }
    static func tex(_ name: String, rough: Float = 0.88, metal: Float = 0, tint: V3 = .one, bump: CGFloat = 1) -> SCNMaterial {
        named("tex \(name) \(tint) \(metal)") {
            let m = SCNMaterial(); m.lightingModel = .physicallyBased
            m.diffuse.contents = image(name); m.normal.contents = image(name + "_n"); m.normal.intensity = bump
            m.roughness.contents = NSNumber(value: rough); m.metalness.contents = NSNumber(value: metal)
            if tint != .one { m.multiply.contents = tint.ui }
            for p in [m.diffuse, m.normal] { p.wrapS = .repeat; p.wrapT = .repeat; p.mipFilter = .linear; p.maxAnisotropy = 8 }
            return m
        }
    }
    static func glow(_ sprite: String, _ c: V3, _ alpha: CGFloat = 1, depth: Bool = true) -> SCNMaterial {
        named("glow \(sprite) \(c) \(alpha) \(depth)") {
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = image(sprite, "png"); m.multiply.contents = c.ui
            m.blendMode = .add; m.transparency = alpha; m.writesToDepthBuffer = false; m.readsFromDepthBuffer = depth; m.isDoubleSided = true; return m
        }
    }
    static func flat(_ c: V3) -> SCNMaterial { named("flat \(c)") { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = c.ui; m.isDoubleSided = true; return m } }
    static func solid(_ c: V3, rough: Float = 0.7, metal: Float = 0) -> SCNMaterial { named("solid \(c) \(rough) \(metal)") { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = c.ui; m.roughness.contents = NSNumber(value: rough); m.metalness.contents = NSNumber(value: metal); return m } }
    static var shadowBlob: SCNMaterial { named("blob") { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = image("shadow", "png"); m.writesToDepthBuffer = false; return m } }

    static var water: SCNMaterial {
        named("water") {
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = hex(0x1f9fc0).ui
            m.normal.contents = image("water_n"); m.normal.wrapS = .repeat; m.normal.wrapT = .repeat; m.normal.mipFilter = .linear; m.normal.intensity = 0.55
            m.roughness.contents = NSNumber(value: 0.06); m.metalness.contents = NSNumber(value: 0.35)
            m.shaderModifiers = [.geometry: bendArgs + "#pragma body\n_geometry.texcoords[0] += float2(0.012, 0.03) * scn_frame.time;\n" + bendBody]
            return m
        }
    }
    /// Living fire, drawn entirely in the shader on a camera-facing card
    static func flame(_ hot: V3 = hex(0xffd873), _ cool: V3 = hex(0xff5a14)) -> SCNMaterial {
        named("flame \(hot)") {
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor.white; m.blendMode = .add; m.writesToDepthBuffer = false; m.isDoubleSided = true
            let h = hot.linear * 2.4, c = cool.linear * 1.7
            m.shaderModifiers = [
                .geometry: bendArgs + "#pragma varyings\nfloat3 fuv;\n#pragma body\nout.fuv = float3(_geometry.texcoords[0], scn_node.modelTransform[3].x * 1.7 + scn_node.modelTransform[3].z * 0.37);\n" + cardBody,
                .fragment: """
                #pragma declaration
                float fh(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }
                float fn(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(fh(i), fh(i + float2(1, 0)), f.x), mix(fh(i + float2(0, 1)), fh(i + float2(1, 1)), f.x), f.y); }
                #pragma varyings
                float3 fuv;
                #pragma body
                float2 u = float2(in.fuv.x * 2.0 - 1.0, 1.0 - in.fuv.y);
                float ft = scn_frame.time * 1.0 + in.fuv.z;
                float wob = (fn(float2(u.x * 2.2 + in.fuv.z, u.y * 2.4 - ft * 2.6)) - 0.5) * 0.9 * u.y + (fn(float2(u.x * 5.0, u.y * 6.0 - ft * 5.0)) - 0.5) * 0.35 * u.y;
                float w = 0.62 * pow(max(0.0, 1.0 - u.y), 0.75) * smoothstep(-0.02, 0.16, u.y);
                float s = 1.0 - abs(u.x + wob) / max(w, 0.001);
                float a = smoothstep(0.0, 0.5, s) * smoothstep(1.0, 0.72, u.y);
                float3 fc = mix(float3(\(c.x), \(c.y), \(c.z)), float3(\(h.x), \(h.y), \(h.z)), smoothstep(0.25, 0.95, s * (1.15 - u.y * 0.7)));
                _output.color = float4(fc * a, a);
                """]
            return m
        }
    }

    // MARK: images
    private static var images: [String: UIImage] = [:]
    static func image(_ n: String, _ ext: String = "jpg") -> UIImage? {
        lock.lock(); defer { lock.unlock() }
        if let i = images[n] { return i }
        guard let u = Bundle.main.url(forResource: n, withExtension: ext), let i = UIImage(contentsOfFile: u.path) else { Kit.missing.insert(n); print("MISSING picture", n); return nil }
        images[n] = i; return i
    }
}

/// Loads meshes baked by Tools/Sculpt
enum Kit {
    private static var cache: [String: SCNGeometry] = [:]
    private static let lock = NSRecursiveLock()
    static func file(_ name: String) -> Data? { Bundle.main.url(forResource: name, withExtension: "nmsh").flatMap { try? Data(contentsOf: $0) }.flatMap { try? ($0 as NSData).decompressed(using: .lzfse) as Data } }
    /// Names that were asked for and have no file. The "sim" check fails when this is not empty.
    static var missing: Set<String> = []
    static func geo(_ name: String) -> SCNGeometry {
        lock.lock(); defer { lock.unlock() }
        if let g = cache[name] { return g }
        guard let d = file(name) else { missing.insert(name); print("MISSING model", name); return SCNGeometry() }
        var gammaLUT = [Float](repeating: 0, count: 256); for i in 0..<256 { gammaLUT[i] = pow(Float(i) / 255, 2.2) }
        let g: SCNGeometry = d.withUnsafeBytes { b in
            let vc = Int(b.loadUnaligned(fromByteOffset: 4, as: UInt32.self)), ic = Int(b.loadUnaligned(fromByteOffset: 8, as: UInt32.self))
            var f = [Float](repeating: 0, count: vc * 12)
            f.withUnsafeMutableBufferPointer { o in
                for i in 0..<vc {
                    let s = 12 + i * 24, k = i * 12
                    o[k] = b.loadUnaligned(fromByteOffset: s, as: Float.self); o[k + 1] = b.loadUnaligned(fromByteOffset: s + 4, as: Float.self); o[k + 2] = b.loadUnaligned(fromByteOffset: s + 8, as: Float.self)
                    for j in 0..<3 { o[k + 3 + j] = Float(b.load(fromByteOffset: s + 12 + j, as: Int8.self)) / 127; o[k + 6 + j] = gammaLUT[Int(b[s + 16 + j])] }
                    o[k + 9] = 1; o[k + 10] = Float(b[s + 20]) / 255; o[k + 11] = Float(b[s + 21]) / 255
                }
            }
            let data = f.withUnsafeBytes { Data($0) }
            func src(_ s: SCNGeometrySource.Semantic, _ n: Int, _ off: Int) -> SCNGeometrySource { SCNGeometrySource(data: data, semantic: s, vectorCount: vc, usesFloatComponents: true, componentsPerVector: n, bytesPerComponent: 4, dataOffset: off * 4, dataStride: 48) }
            let io = 12 + vc * 24, w = vc < 65536 ? 2 : 4
            let e = SCNGeometryElement(data: Data(b[io..<io + ic * w]), primitiveType: .triangles, primitiveCount: ic / 3, bytesPerIndex: w)
            return SCNGeometry(sources: [src(.vertex, 3, 0), src(.normal, 3, 3), src(.color, 4, 6), src(.texcoord, 2, 10)], elements: [e])
        }
        g.name = name; g.materials = [Mats.sculpt()]; cache[name] = g; return g
    }
    /// The same shape with far fewer corners, for far away: everything inside one of `n` steps of its height becomes a single corner
    static func rough(_ name: String, _ n: Int) -> SCNGeometry {
        let g = geo(name); guard let s = g.sources.first, let e = g.elements.first else { return g }; let (lo, hi) = g.boundingBox, step = Float(hi.y - lo.y) / Float(n), wide = e.bytesPerIndex == 4
        var ids: [SIMD3<Int32>: UInt32] = [:], out: [[Float]] = [], of = [UInt32](repeating: 0, count: s.vectorCount), idx: [UInt32] = [], had: Set<SIMD3<UInt32>> = []
        s.data.withUnsafeBytes { b in for i in 0..<s.vectorCount { let v = (0..<12).map { b.loadUnaligned(fromByteOffset: i * 48 + $0 * 4, as: Float.self) }, k = SIMD3(Int32((v[0] / step).rounded()), Int32(((v[1] - Float(lo.y)) / step).rounded()), Int32((v[2] / step).rounded()))
            if let q = ids[k] { for j in 0..<12 { out[Int(q)][j] += v[j] }; out[Int(q)][12] += 1; of[i] = q } else { ids[k] = UInt32(out.count); of[i] = UInt32(out.count); out.append(v + [1]) } } }
        e.data.withUnsafeBytes { b in for t in 0..<e.primitiveCount { func ix(_ k: Int) -> UInt32 { let o = t * 3 + k; return of[wide ? Int(b.loadUnaligned(fromByteOffset: o * 4, as: UInt32.self)) : Int(b.loadUnaligned(fromByteOffset: o * 2, as: UInt16.self))] }; let a = ix(0), c = ix(1), d = ix(2); if a != c, c != d, a != d { let m = min(a, c, d), r = m == a ? SIMD3(a, c, d) : m == c ? SIMD3(c, d, a) : SIMD3(d, a, c); if had.insert(r).inserted { idx += [a, c, d] } } } }
        let f = out.flatMap { v -> [Float] in var q = v[0..<12].map { $0 / v[12] }; let m = simd_normalize(V3(q[3], q[4], q[5]) + V3(0, 0.001, 0)); q[3] = m.x; q[4] = m.y; q[5] = m.z; return q }, data = f.withUnsafeBytes { Data($0) }
        func src(_ s: SCNGeometrySource.Semantic, _ c: Int, _ off: Int) -> SCNGeometrySource { SCNGeometrySource(data: data, semantic: s, vectorCount: out.count, usesFloatComponents: true, componentsPerVector: c, bytesPerComponent: 4, dataOffset: off * 4, dataStride: 48) }
        let r = SCNGeometry(sources: [src(.vertex, 3, 0), src(.normal, 3, 3), src(.color, 4, 6), src(.texcoord, 2, 10)], elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)]); r.name = name; r.materials = g.materials
        #if DEBUG
        print("rough", name, n, e.primitiveCount, "to", idx.count / 3)
        #endif
        return r
    }
    private static var tinted: [String: SCNGeometry] = [:]
    static func geo(_ name: String, _ mat: SCNMaterial) -> SCNGeometry {
        lock.lock(); defer { lock.unlock() }
        let k = name + (mat.name ?? ""); if let g = tinted[k] { return g }
        let g = geo(name).copy() as! SCNGeometry; g.materials = [mat]; g.name = name; tinted[k] = g; return g
    }
    static func node(_ name: String, _ p: V3 = .zero, yaw: Float = 0, scale: Float = 1, mat: SCNMaterial? = nil, shadow: Bool = true) -> SCNNode {
        let n = SCNNode(geometry: mat == nil ? geo(name) : geo(name, mat!)); n.simdPosition = p; n.simdEulerAngles.y = yaw; n.simdScale = V3(repeating: scale); n.castsShadow = shadow; return n
    }
    static func card(_ w: CGFloat, _ h: CGFloat, _ m: SCNMaterial, _ p: V3 = .zero, billboard: Bool = true) -> SCNNode {
        let g = SCNPlane(width: w, height: h); g.materials = [m]; let n = SCNNode(geometry: g); n.simdPosition = p; n.castsShadow = false
        if billboard { let c = SCNBillboardConstraint(); c.freeAxes = .all; n.constraints = [c] }; return n
    }
    static func fire(_ p: V3, _ s: CGFloat = 1, hot: V3 = hex(0xffd873), cool: V3 = hex(0xff5a14)) -> SCNNode {
        let n = SCNNode(); n.simdPosition = p
        let g = SCNPlane(width: 0.85 * s, height: 1.35 * s); g.materials = [Mats.flame(hot, cool)]
        let f = SCNNode(geometry: g); f.simdPosition.y = Float(0.5 * s); f.castsShadow = false; f.renderingOrder = 5
        let c = SCNBillboardConstraint(); c.freeAxes = .Y; f.constraints = [c]
        let h = card(3.4 * s, 3.4 * s, Mats.glow("p_soft", cool, 0.5), V3(0, Float(0.45 * s), 0)); h.renderingOrder = 4
        n.addChildNode(f); n.addChildNode(h); return n
    }
}

/// Collects textured quads into one mesh per material
final class Build {
    private struct Part { var p: [Float] = [], idx: [UInt32] = [] }
    private var parts: [String: (SCNMaterial, Part)] = [:]
    func quad(_ m: SCNMaterial, _ a: V3, _ b: V3, _ c: V3, _ d: V3, uv: Float = 3, uv0: SIMD2<Float> = .zero, uvs: [SIMD2<Float>]? = nil, col: [V3] = [.one, .one, .one, .one]) {
        let k = m.name!; var e = parts.removeValue(forKey: k) ?? (m, Part()) // taken out, so that it can grow without being copied
        let n = simd_normalize(simd_cross(b - a, d - a)), w = simd_length(b - a) / uv, h = simd_length(d - a) / uv
        let t = uvs ?? [uv0 + SIMD2(0, h), uv0 + SIMD2(w, h), uv0 + SIMD2(w, 0), uv0]
        let s = UInt32(e.1.p.count / 12)
        for (i, p) in [a, b, c, d].enumerated() { e.1.p += [p.x, p.y, p.z, n.x, n.y, n.z, col[i].x, col[i].y, col[i].z, 1, t[i].x, t[i].y] }
        e.1.idx += [s, s + 1, s + 2, s, s + 2, s + 3]; parts[k] = e
    }
    /// Axis-aligned box. Faces to skip can be listed: "-y" etc.
    func box(_ m: SCNMaterial, _ lo: V3, _ hi: V3, uv: Float = 3, skip: String = "-y", ao: Float = 0.6) {
        let o = SIMD2(lo.z * 0.31 + lo.x * 0.17, lo.y / uv), dk = V3(repeating: ao), v = [dk, dk, V3.one, V3.one]
        if !skip.contains("+z") { quad(m, V3(lo.x, lo.y, hi.z), V3(hi.x, lo.y, hi.z), V3(hi.x, hi.y, hi.z), V3(lo.x, hi.y, hi.z), uv: uv, uv0: o, col: v) }
        if !skip.contains("-z") { quad(m, V3(hi.x, lo.y, lo.z), V3(lo.x, lo.y, lo.z), V3(lo.x, hi.y, lo.z), V3(hi.x, hi.y, lo.z), uv: uv, uv0: o, col: v) }
        if !skip.contains("+x") { quad(m, V3(hi.x, lo.y, hi.z), V3(hi.x, lo.y, lo.z), V3(hi.x, hi.y, lo.z), V3(hi.x, hi.y, hi.z), uv: uv, uv0: o, col: v) }
        if !skip.contains("-x") { quad(m, V3(lo.x, lo.y, lo.z), V3(lo.x, lo.y, hi.z), V3(lo.x, hi.y, hi.z), V3(lo.x, hi.y, lo.z), uv: uv, uv0: o, col: v) }
        if !skip.contains("+y") { quad(m, V3(lo.x, hi.y, hi.z), V3(hi.x, hi.y, hi.z), V3(hi.x, hi.y, lo.z), V3(lo.x, hi.y, lo.z), uv: uv, uv0: o) }
        if !skip.contains("-y") { quad(m, V3(lo.x, lo.y, lo.z), V3(hi.x, lo.y, lo.z), V3(hi.x, lo.y, hi.z), V3(lo.x, lo.y, hi.z), uv: uv, uv0: o, col: [dk, dk, dk, dk]) }
    }
    /// Height-field with smooth normals
    func terrain(_ m: SCNMaterial, x0: Float, x1: Float, z0: Float, z1: Float, nx: Int, nz: Int, uv: Float = 6, tint: V3 = .one, reach: ((Float) -> Float)? = nil, _ h: (Float, Float) -> Float) {
        let u0 = (min(x0, x1) / uv).rounded(.down), v0 = (min(z0, z1) / uv).rounded(.down) // far from the middle of the world the picture would lose its sharpness
        let k = m.name!; var e = parts[k] ?? (m, Part()); let s = UInt32(e.1.p.count / 12)
        for j in 0...nz { for i in 0...nx {
            let z = lerp(z0, z1, Float(j) / Float(nz)), w = reach?(z) ?? 1e6, x = lerp(max(-w, x0), min(w, x1), Float(i) / Float(nx)), y = h(x, z), d: Float = 0.4
            let n = simd_normalize(V3(h(x - d, z) - h(x + d, z), 2 * d, h(x, z - d) - h(x, z + d)))
            e.1.p += [x, y, z, n.x, n.y, n.z, tint.x, tint.y, tint.z, 1, x / uv - u0, z / uv - v0]
        } }
        let w = UInt32(nx + 1), flip = (x1 > x0) == (z1 > z0)
        for j in 0..<UInt32(nz) { for i in 0..<UInt32(nx) { let a = s + j * w + i, q = [a, a + w, a + w + 1, a, a + w + 1, a + 1]; e.1.idx += flip ? q : [q[0], q[2], q[1], q[3], q[5], q[4]] } }
        parts[k] = e
    }
    func node(shadow: Bool = false) -> SCNNode {
        let n = SCNNode()
        for (_, (m, p)) in parts.sorted(by: { $0.key < $1.key }) {
            let vc = p.p.count / 12, data = p.p.withUnsafeBytes { Data($0) }
            func src(_ s: SCNGeometrySource.Semantic, _ c: Int, _ off: Int) -> SCNGeometrySource { SCNGeometrySource(data: data, semantic: s, vectorCount: vc, usesFloatComponents: true, componentsPerVector: c, bytesPerComponent: 4, dataOffset: off * 4, dataStride: 48) }
            let g = SCNGeometry(sources: [src(.vertex, 3, 0), src(.normal, 3, 3), src(.color, 4, 6), src(.texcoord, 2, 10)], elements: [SCNGeometryElement(indices: p.idx, primitiveType: .triangles)])
            g.materials = [m]; let c = SCNNode(geometry: g); c.castsShadow = shadow; n.addChildNode(c)
        }
        return n
    }
}

extension SCNNode {
    /// Look at a point while staying upright
    func aim(_ t: V3) { simdLook(at: t, up: V3(0, 1, 0), localFront: V3(0, 0, -1)) }
    func add(_ kids: SCNNode?...) { for k in kids { if let k { addChildNode(k) } } }
    func removeAll() { for c in childNodes { c.removeFromParentNode() } }
}
