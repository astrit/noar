import SceneKit

/// Skeleton and features of one person, baked by Tools/Sculpt into people.json. Metres.
struct Bones: Decodable {
    let hip, neck, sx, sy, upper, fore, lx, thigh, shin, head, s, w, t, low, eye, ex, hand: Float, iris: String, skin: String, tattoo: Bool
    static let all: [String: Bones] = { let u = Bundle.main.url(forResource: "people", withExtension: "json")!; return try! JSONDecoder().decode([String: Bones].self, from: Data(contentsOf: u)) }()
    static let abduct: Float = 0.72, unit: Float = 1.236 // arms are sculpted held out; one metre is 1.236 world units
    var shoulder: V3 { V3(sx, sy, -0.012 * s) }
    var arm: V3 { V3(sin(Self.abduct), -cos(Self.abduct), 0) }
    var hipJoint: V3 { V3(lx, hip - 0.02 * s, 0) }
    var knee: V3 { V3(0.012 * s, -thigh, 0.004) }
    var tint: V3 { hex(UInt32(skin, radix: 16)!) }
}

/// Meshes that bend: each vertex follows up to four bones. Weights are worked out once, when a person first appears.
enum Skins {
    struct Skin { let geo: SCNGeometry, weights: SCNGeometrySource, indices: SCNGeometrySource }
    private static var cache: [String: Skin] = [:]
    private static let lock = NSRecursiveLock()
    static func load(_ name: String, _ mat: SCNMaterial, loose: Bool = false, _ weigh: (V3) -> [(Int, Float)]) -> Skin {
        lock.lock(); defer { lock.unlock() }
        let key = loose ? name + " loose" : name; if let s = cache[key] { return s }
        let d = Kit.file(name)!, vc = Int(d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self) }), base = Kit.geo(name)
        var w = [Float](repeating: 0, count: vc * 4), ix = [UInt16](repeating: 0, count: vc * 4), bind = [Float](repeating: 0, count: vc * 4)
        d.withUnsafeBytes { b in
            for i in 0..<vc {
                let o = 12 + i * 24, p = V3(b.loadUnaligned(fromByteOffset: o, as: Float.self), b.loadUnaligned(fromByteOffset: o + 4, as: Float.self), b.loadUnaligned(fromByteOffset: o + 8, as: Float.self))
                bind[i * 4] = p.x; bind[i * 4 + 1] = p.y; bind[i * 4 + 2] = p.z
                let list = weigh(p).sorted { $0.1 > $1.1 }.prefix(4), sum = max(list.reduce(0) { $0 + $1.1 }, 1e-6)
                for (k, e) in list.enumerated() { ix[i * 4 + k] = UInt16(e.0); w[i * 4 + k] = e.1 / sum }
            }
        }
        func src(_ d: Data, _ s: SCNGeometrySource.Semantic, _ float: Bool, _ n: Int, _ bytes: Int, _ off: Int, _ stride: Int) -> SCNGeometrySource { SCNGeometrySource(data: d, semantic: s, vectorCount: vc, usesFloatComponents: float, componentsPerVector: n, bytesPerComponent: bytes, dataOffset: off, dataStride: stride) }
        let bd = bind.withUnsafeBytes { Data($0) } // the unbent position, so skin, hair and cloth patterns stay put
        let g = SCNGeometry(sources: base.sources + [src(bd, .texcoord, true, 2, 4, 0, 16), src(bd, .texcoord, true, 2, 4, 8, 16)], elements: base.elements); g.materials = [mat]; g.name = name
        let s = Skin(geo: g, weights: src(w.withUnsafeBytes { Data($0) }, .boneWeights, true, 4, 4, 0, 16), indices: src(ix.withUnsafeBytes { Data($0) }, .boneIndices, false, 4, 2, 0, 8)); cache[key] = s; return s
    }
    /// A piece on its own, not worn by anybody
    static func plain(_ name: String, _ mat: SCNMaterial) -> SCNNode { lock.lock(); defer { lock.unlock() }; let g = load(name, mat, loose: true, { _ in [(0, 1)] }).geo.copy() as! SCNGeometry; g.materials = [mat]; return SCNNode(geometry: g) }
    static func node(_ s: Skin, _ bones: [SCNNode], _ bind: [simd_float4x4]) -> SCNNode {
        lock.lock(); defer { lock.unlock() }; let g = s.geo.copy() as! SCNGeometry // scenes can be built on several threads, so nobody shares
        let n = SCNNode(geometry: g); n.skinner = SCNSkinner(baseGeometry: g, bones: bones, boneInverseBindTransforms: bind.map { NSValue(scnMatrix4: SCNMatrix4($0.inverse)) }, boneWeights: s.weights, boneIndices: s.indices); n.castsShadow = true; return n
    }
}
extension Mats {
    /// Skin, hair and cloth for the people. The roughness painted on the mesh says which is which.
    /// Satin stitch: fine slanted threads that catch the light
    static func patch(_ flag: String) -> SCNMaterial {
        named("patch " + flag) {
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = image(flag, "png"); m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.roughness.contents = NSNumber(value: 0.7)
            m.shaderModifiers = [.surface: "#pragma body\nfloat2 u = _surface.diffuseTexcoord; float t = (u.x * 0.35 + u.y) * 300.0, k = 1.0 - smoothstep(1.2, 3.0, fwidth(t)); float2 d = abs(u - 0.5) * 2.0; float e = max(d.x, d.y); _surface.diffuse.rgb *= (0.86 + 0.14 * sin(t) * k) * (1.0 - 0.4 * smoothstep(0.86, 1.0, e)); _surface.normal = normalize(_surface.normal + float3(0.0, 1.0, 0.0) * cos(t) * 0.22 * k);"]
            return m
        }
    }
    static func fit(_ b: Bones, _ main: Fit.Dye, _ second: Fit.Dye, logo: Bool = false, pack: Bool = false) -> SCNMaterial { person("noar", b, body: true, dyes: (main, second), logo: logo || pack, pack: pack) }
    /// For pictures: only the clothes, without the arms or legs inside them
    static func empty(_ b: Bones, _ main: Fit.Dye, _ second: Fit.Dye, socks: Bool, text: String? = nil) -> SCNMaterial {
        let make: () -> SCNMaterial = { let m = fit(b, main, second, logo: text != nil).copy() as! SCNMaterial; m.isDoubleSided = true; var s = m.shaderModifiers!
            s[.surface] = s[.surface]!.replacingOccurrences(of: "float r0 = in.rm.x;", with: "float r0 = in.rm.x; if (r0 > 0.45 && r0 < \(socks ? 0.76 : 0.58)) { discard_fragment(); }"); m.shaderModifiers = s
            for (k, c) in [("dye", main), ("dye2", second)] { let v = hex(c.hex); m.setValue(NSValue(scnVector4: SCNVector4(pow(v.x, 2.2), pow(v.y, 2.2), pow(v.z, 2.2), 1)), forKey: k) }
            if let text { m.setValue(Logo.picture(text, on: main), forKey: "logo"); m.setValue(Mats.straight, forKey: "road") }; return m }
        return text == nil ? named("empty \(main) \(second) \(socks)", make) : make() // written ones change all the time, so they are not kept
    }
    static func person(_ who: String, _ b: Bones, body: Bool, dyes: (Fit.Dye, Fit.Dye)? = nil, logo: Bool = false, pack: Bool = false) -> SCNMaterial {
        let ink = b.tattoo && body
        return named("person \(dyes.map { "fit \($0.0) \($0.1)\(pack ? " pack" : logo ? " logo" : "")" } ?? (ink ? who : body ? "body" : "head"))") {
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = UIColor.white
            let tattoo = ink ? """
            float3 q0 = float3(abs(in.bp.x), in.bp.y, in.bp.z) - arm.xyz; float3 ad = float3(\(b.arm.x), \(b.arm.y), 0.0);
            float al = dot(q0, ad); float3 qr = q0 - ad * al; float an = atan2(qr.z, dot(qr, float3(-ad.y, ad.x, 0.0)));
            float tu = fract((an - 1.05) / 6.28318 + 0.5); // the middle of the picture faces forward
            float2 tuv = float2(in.bp.x > 0.0 ? 0.5 - tu * 0.5 : 0.5 + tu * 0.5, al / arm.w);
            constexpr sampler ts(filter::linear, mip_filter::linear, address::clamp_to_edge);
            float ti = (tuv.y > 0.0 && tuv.y < 1.0 && in.bp.y < arm.y && al > 0.0 && length(qr) < 0.12) ? ink.sample(ts, tuv).a : 0.0;
            _surface.diffuse.rgb = mix(_surface.diffuse.rgb, float3(0.012, 0.02, 0.03), ti * 0.86 * skinK);
            """ : ""
            m.shaderModifiers = [
                .geometry: bendArgs + "#pragma varyings\nfloat2 rm;\nfloat3 bp;\n#pragma body\nout.rm = _geometry.texcoords[0]; out.bp = float3(_geometry.texcoords[1], _geometry.texcoords[2].x);\n" + bendBody,
                .surface: (ink ? "#pragma arguments\nfloat4 arm;\ntexture2d<float> ink;\n" : dyes != nil ? "#pragma arguments\nfloat4 dye;\nfloat4 dye2;\n" + (logo ? "texture2d<float> logo;\n" : "") : "") + """
                #pragma declaration
                float ph(float3 p) { return fract(sin(dot(p, float3(127.1, 311.7, 74.7))) * 43758.5453); }
                float pn(float3 p) { float3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
                    return mix(mix(mix(ph(i), ph(i + float3(1,0,0)), f.x), mix(ph(i + float3(0,1,0)), ph(i + float3(1,1,0)), f.x), f.y), mix(mix(ph(i + float3(0,0,1)), ph(i + float3(1,0,1)), f.x), mix(ph(i + float3(0,1,1)), ph(i + float3(1,1,1)), f.x), f.y), f.z); }
                #pragma varyings
                float2 rm;
                float3 bp;
                #pragma body
                float r0 = in.rm.x; float skinK = 1.0 - smoothstep(0.02, 0.06, abs(r0 - 0.5)), hairK = 1.0 - smoothstep(0.03, 0.07, abs(r0 - 0.62)), clothK = smoothstep(0.8, 0.87, r0);
                float rough = r0, bump = 0.0; float px = length(fwidth(in.bp));
                \(dyes == nil ? "" : "float k1 = smoothstep(0.79, 0.86, r0), kd = smoothstep(0.705, 0.725, r0); _surface.diffuse.rgb *= mix(float3(1.0), mix(dye2.rgb, dye.rgb, k1), kd); rough = mix(rough, 0.42, kd * (1.0 - k1));")
                \(pack ? Logo.pack : logo ? Logo.shirt : "")
                if (hairK > 0.01) {
                    float a = atan2(in.bp.x, in.bp.z + 0.045), d = length(in.bp - float3(0.0, 0.236, -0.045));
                    float s1 = pn(float3(sin(a) * 34.0, cos(a) * 34.0, d * 16.0)), s2 = pn(float3(sin(a) * 95.0, cos(a) * 95.0, d * 22.0)), f2 = 1.0 - smoothstep(0.0006, 0.002, px);
                    float st = mix(s1, s2, 0.55 * f2); _surface.diffuse.rgb *= mix(1.0, 0.5 + 1.0 * st, hairK); bump += st * 0.0011 * hairK; rough = mix(rough, 0.42 + 0.2 * st, hairK);
                }
                if (clothK > 0.01) {
                    float f1 = 1.0 - smoothstep(0.0005, 0.0016, px); float3 c = in.bp * 1500.0; float wv = sin(c.x + c.z) * sin(c.y) * f1;
                    float w2 = pn(in.bp * 55.0); _surface.diffuse.rgb *= mix(1.0, 0.9 + 0.2 * w2 + 0.09 * wv, clothK); bump += (wv * 0.00012 + w2 * 0.0007) * clothK; rough = mix(rough, 0.93, clothK);
                }
                if (skinK > 0.01) { float po = pn(in.bp * 700.0) * (1.0 - smoothstep(0.0006, 0.0018, px)); bump += po * 0.00013 * skinK; rough = mix(rough, 0.46 + 0.1 * po, skinK); _surface.diffuse.rgb *= 1.0 - 0.06 * po * skinK; }
                \(tattoo)
                _surface.roughness = rough; _surface.metalness = in.rm.y;
                if (bump != 0.0) {
                    float3 N = _surface.normal, sx = dfdx(_surface.position), sy = dfdy(_surface.position), r1 = cross(sy, N), r2 = cross(N, sx); float dt = dot(sx, r1), hs = 1.236;
                    float3 g = sign(dt) * (dfdx(bump) * hs * r1 + dfdy(bump) * hs * r2); _surface.normal = normalize(abs(dt) * N - g);
                }
                // light bleeding through skin at the edges
                float rim = pow(1.0 - saturate(dot(_surface.normal, _surface.view)), 3.0); _surface.emission.rgb += _surface.diffuse.rgb * float3(0.42, 0.1, 0.06) * rim * 0.32 * skinK;
                """]
            if let d = dyes { for (k, c) in [("dye", d.0), ("dye2", d.1)] { let v = hex(c.hex); m.setValue(NSValue(scnVector4: SCNVector4(pow(v.x, 2.2), pow(v.y, 2.2), pow(v.z, 2.2), 1)), forKey: k) } }
            if ink { m.setValue(NSValue(scnVector4: SCNVector4(b.sx, b.sy, -0.012 * b.s, b.upper + b.fore)), forKey: "arm"); let t = SCNMaterialProperty(contents: image("tattoo_\(who)", "png") as Any); t.mipFilter = .linear; m.setValue(t, forKey: "ink") }
            if logo, let d = dyes { Logo.register(m, on: d.0) }
            return m
        }
    }
}

final class Noar {
    enum Mood { case idle, wave, run, walk, jump, slide, fly, cheer, stumble, talk, point, hug, pull, flex, proud, clap, sit, five }
    /// Tricks on the trampoline
    enum Trick: String, CaseIterable { case star, front, back, twist, seat, superman
        var title: String { switch self { case .star: "Star jump"; case .front: "Front flip"; case .back: "Back flip"; case .twist: "Spin"; case .seat: "Seat drop"; case .superman: "Superman" } }
        var icon: String { switch self { case .star: "⭐️"; case .front: "🤸"; case .back: "🙃"; case .twist: "🌀"; case .seat: "🪑"; case .superman: "🦸" } } }
    enum Who: String { case noar, kian, mum, dad, marta, sokol, astrit, gona, lulja, lona, agron, bekim, ndreca, zef, beni, besnik, burim, blerim, teodor, ferdinand, anton, kastriot, uka; var adult: Bool { self != .noar && self != .kian } }
    let root = SCNNode(), rig = SCNNode(), who: Who, bones: Bones
    let body = SCNNode(), chest = SCNNode(), head = SCNNode(), armL = SCNNode(), armR = SCNNode(), foreL = SCNNode(), foreR = SCNNode(), handL = SCNNode(), handR = SCNNode(), legL = SCNNode(), legR = SCNNode(), shinL = SCNNode(), shinR = SCNNode(), pack = SCNNode()
    private let skull = SCNNode(), jaw = SCNNode(), smileL = SCNNode(), smileR = SCNNode(), browL = SCNNode(), browR = SCNNode(), hatSlot = SCNNode()
    private var headMesh = SCNNode(), bodyMesh = SCNNode(), eyes: [(SCNNode, SCNNode)] = []
    var mood: Mood = .idle
    var speed: Float = 9
    var lean: Float = 0
    var phase: Float = 0
    var moodTime: Float = 0
    var seated = false // sits while idle, talking or waving
    var ride = Ride.foot, duck: Float = 0 // what he rides, and how low he crouches on it
    var pace: Float = 0 // how fast their feet are dragged along
    var strain: Float = 0 // how hard they pull on the rope, 0...1
    var carry: V3?, reach: V3?, bend: Float = 0 // the basket in his right hand, what the left hand goes for, and how far he bends down
    var trick: (Trick, Float)? // which trick, and how far he is in it: 0...1
    var deep = false // sits low, legs forward, as in a car
    var tool = false // holds something at `grip` while standing
    var grip: (V3, V3)? // where the hands hold the rope: right, left, in the root's space
    var high: V3? // where the right wrist goes for a high five, in the root's space
    var gaze: SIMD2<Float>? // look sideways and up
    private var hopped = false, palm: Float = 0
    private var last: Mood = .idle, wings: [SCNNode] = [], hatNode: SCNNode?, crown: SCNNode?, hat: Hat = .none, fist = false, blink: Float = 2, lid: Float = 0, squint: Float = 0, open: Float = 0, look = SIMD2<Float>(0, 0), k: Float, seed: Float

    init(hat: Hat = .none, who w: Who = .noar) {
        who = w; let b = Bones.all[w.rawValue]!; bones = b; k = b.hip / 0.6; seed = Float(w.rawValue.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 97) * 0.37
        root.addChildNode(rig); rig.simdScale = V3(repeating: Bones.unit)
        func put(_ n: SCNNode, _ p: SCNNode, _ v: V3) { n.simdPosition = v; p.addChildNode(n) }
        let up = V3(0, 0.25 * b.t, 0), hipP = V3(0, b.hip, 0), sh = b.shoulder - hipP - up
        put(body, rig, hipP); put(chest, body, up); put(head, chest, V3(0, b.neck - b.hip - 0.25 * b.t, -0.012))
        for (s, a, f, h, l, c) in [(Float(1), armL, foreL, handL, legL, shinL), (-1, armR, foreR, handR, legR, shinR)] {
            let m = V3(s, 1, 1); put(a, chest, sh * m); put(f, a, V3(0, -b.upper, 0)); put(h, f, V3(0, -b.fore, 0)); h.simdScale = V3(s * b.hand, b.hand, b.hand); put(l, body, (b.hipJoint - hipP) * m); put(c, l, b.knee * m)
            let g = SCNNode(geometry: Kit.geo("hand", Mats.sculpt(b.tint))); h.addChildNode(g)
        }
        // face
        put(skull, head, .zero); skull.simdScale = V3(repeating: b.head)
        put(jaw, skull, V3(0, 0.1, 0.005)); put(smileL, skull, V3(0.03, 0.062, 0.08)); put(smileR, skull, V3(-0.03, 0.062, 0.08)); put(browL, skull, V3(0.032, 0.144, 0.08)); put(browR, skull, V3(-0.032, 0.144, 0.08)); put(hatSlot, skull, .zero)
        for s in [Float(1), -1] {
            let e = SCNNode(), ball = Kit.node("eye_" + b.iris, shadow: false), cap = Kit.node("eyelid", mat: Mats.sculpt(b.tint * V3(0.97, 0.9, 0.88)), shadow: false)
            put(e, skull, V3(s * b.ex, 0.124, 0.0795 - b.eye)); e.simdScale = V3(repeating: b.eye); e.addChildNode(ball); e.addChildNode(cap); cap.simdEulerAngles.x = -0.75; eyes.append((ball, cap))
        }
        dress()
        if w == .noar || w == .kian {
            let n = w == .kian ? Kit.node("noar_pack", mat: Mats.sculpt(V3(0.32, 0.6, 1.6))) : Self.bag(fit.bag.dye, b); n.simdScale = V3(repeating: w == .noar ? 0.72 : 0.46); pack.addChildNode(n); put(pack, chest, V3(0, 0.1 * b.t, -0.118 * b.w))
        }
        if w == .noar { self.hat = hat; wear(hat) }
    }
    private static func bind(_ p: V3, _ z: Float = 0) -> simd_float4x4 { var m = simd_float4x4(simd_quatf(angle: z, axis: V3(0, 0, 1))); m.columns.3 = SIMD4(p, 1); return m }
    /// The bag, with his words across the top and embroidered flags inside the sewn borders
    static func bag(_ c: Fit.Dye, _ b: Bones) -> SCNNode {
        let n = Skins.plain("fit_pack", Mats.fit(b, c, c, pack: true))
        for (f, x, w) in [("flag_al", 0.0835, 0.081), ("flag_xk", -0.0115, 0.081), ("flag_ch", -0.095, 0.058)] as [(String, Float, CGFloat)] {
            let g = SCNPlane(width: w - 0.003, height: 0.055); g.cornerRadius = 0.004; g.materials = [Mats.patch(f)]
            let p = SCNNode(geometry: g); p.simdPosition = V3(x, -0.098, -0.2024); p.simdEulerAngles.y = .pi; n.addChildNode(p)
        }
        return n
    }
    private static let fitLock = NSLock(); private static var worn = Fit()
    /// The outfit from the wardrobe; every new Noar comes out wearing it
    static var fit: Fit { get { fitLock.withLock { worn } } set { fitLock.withLock { worn = newValue } } }
    private var fit = Noar.fit, extras: [SCNNode] = []
    /// Change clothes on the spot (render thread)
    func change(_ f: Fit, _ h: Hat) { fit = f; hat = h; wear(h, again: true) }
    private func dress(_ headName: String? = nil) {
        headMesh.removeFromParentNode(); bodyMesh.removeFromParentNode()
        let b = bones, n = who.rawValue, A = Bones.abduct, sh = b.shoulder, el = sh + b.arm * b.upper, wr = el + b.arm * b.fore, hj = b.hipJoint, kn = hj + b.knee, an = kn + V3(0, -b.shin, 0), mir = V3(-1, 1, 1)
        func seg(_ p: V3, _ a: V3, _ c: V3, _ r: Float) -> Float { let d = c - a, t = clamp01(simd_dot(p - a, d) / simd_dot(d, d)), q = simd_length(p - a - d * t) / r; return 1 / max(pow(q, 6), 1e-4) }
        let S = b.s, W = b.w
        let weigh: (V3) -> [(Int, Float)] = { p in
            var l: [(Int, Float)] = [(0, seg(p, V3(0, b.hip - 0.04 * S, 0), V3(0, b.hip + 0.12 * b.t, 0), 0.135 * W)), (1, seg(p, V3(0, b.hip + 0.28 * b.t, 0), V3(0, b.neck - 0.1 * b.t, -0.01), 0.14 * W)), (2, seg(p, V3(0, b.neck + 0.01, -0.012), V3(0, b.neck + 0.12, 0), 0.05 * W))]
            let m = p.x > 0 ? V3(1, 1, 1) : mir, q = p * m, o = p.x > 0 ? 0 : 2
            l.append((3 + o, seg(q, sh, el, 0.05 * W))); l.append((4 + o, seg(q, el, wr, 0.042 * W)))
            if p.y < b.hip + 0.05 { l.append((7 + o, seg(q, hj, kn, 0.082 * W))); l.append((8 + o, seg(q, kn, an, 0.062 * W))) }
            return l
        }
        let up = V3(0, 0.25 * b.t, 0)
        let parts: [(Skins.Skin, SCNMaterial)] = who == .noar ? [("fit_" + fit.top.rawValue, Mats.fit(b, fit.topC, fit.bag.dye, logo: true)), ("fit_" + fit.pants.rawValue, Mats.fit(b, fit.pantsC, fit.pantsC)), ("fit_" + fit.shoes.rawValue, Mats.fit(b, fit.shoesC, fit.soleC))].map { (Skins.load($0.0, $0.1, weigh), $0.1) } : [Mats.person(n, b, body: true)].map { (Skins.load(n + "_body", $0, weigh), $0) }
        bodyMesh = SCNNode(); for (bs, mat) in parts { let piece = Skins.node(bs, [body, chest, head, armL, foreL, armR, foreR, legL, shinL, legR, shinR], [Self.bind(V3(0, b.hip, 0)), Self.bind(V3(0, b.hip, 0) + up), Self.bind(V3(0, b.neck, -0.012)), Self.bind(sh, A), Self.bind(el, A), Self.bind(sh * mir, -A), Self.bind(el * mir, -A), Self.bind(hj), Self.bind(kn), Self.bind(hj * mir), Self.bind(kn * mir)]); piece.geometry!.materials = [mat]; bodyMesh.addChildNode(piece) }
        rig.addChildNode(bodyMesh)
        let mouth = 0.124 - 0.0615 * b.low
        let hs = Skins.load(headName ?? n + "_head", Mats.person(n, b, body: false)) { p in
            let x = abs(p.x), line = mouth + 0.0066 * min(1.4, pow(x / 0.026, 2)), side = ease((x - 0.022) / 0.022), soft = lerp(0.0007, 0.026, side)
            var j = p.z < -0.02 ? 0 : ease((line + soft - p.y) / (2 * soft)) * ease((p.z + 0.02) / 0.05) * ease((p.y + 0.012 + p.z * 0.35) / 0.02)
            if p.z > 0.05, x < 0.024, p.y > line - 0.0005, p.y < line + 0.03 { j = 0 }
            func g(_ c: V3, _ s: Float) -> Float { exp(-simd_length_squared(p - c) / (2 * s * s)) }
            let cs = V3(p.x > 0 ? 0.029 : -0.029, mouth + 0.005, 0.077), bw = V3(p.x > 0 ? 0.03 : -0.03, 0.1445, 0.078), sw = p.z > 0 ? g(cs, 0.0125) * 0.85 : 0, br = p.z > 0.02 ? g(bw, 0.0135) * 0.95 : 0, rest = max(0, 1 - sw - br)
            return [(0, rest * (1 - j)), (1, rest * j), (p.x > 0 ? 2 : 3, sw), (p.x > 0 ? 4 : 5, br)]
        }
        headMesh = Skins.node(hs, [skull, jaw, smileL, smileR, browL, browR], [Self.bind(.zero), Self.bind(jaw.simdPosition), Self.bind(smileL.simdPosition), Self.bind(smileR.simdPosition), Self.bind(browL.simdPosition), Self.bind(browR.simdPosition)])
        skull.addChildNode(headMesh)
    }
    func wear(_ h: Hat, again: Bool = false) {
        hatNode?.removeFromParentNode(); hatNode = nil; let cap: Fit.Cap = h == .none && crown == nil && !crowning ? fit.cap : .none
        let covers = (h != .none && h != .sun) || cap != .none; if covers != capped || again { capped = covers; dress(covers ? "noar_head_hat" : nil) }
        extras.forEach { $0.removeFromParentNode() }; extras = []
        func put(_ name: String, _ mat: SCNMaterial) { let n = Skins.node(Skins.load(name, mat) { _ in [(0, 1)] }, [skull], [Self.bind(.zero)]); n.geometry!.materials = [mat]; skull.addChildNode(n); extras.append(n) }
        if cap != .none { put("fit_" + cap.rawValue, Mats.fit(bones, fit.capC, fit.capC)) }
        if fit.glasses != .none { put("fit_" + fit.glasses.rawValue, Mats.fit(bones, fit.glassesC, fit.glassesC)) }
        pack.childNodes.first?.geometry?.materials = [Mats.fit(bones, fit.bag.dye, fit.bag.dye, pack: true)]
        if let m = h.model { let n = Kit.node(m), s: Float = h == .pharaoh ? 0.35 : 0.335; n.simdScale = V3(repeating: s); n.simdPosition = V3(0, 0.146 - 0.28 * s + (h == .sun ? 0.018 : 0), -0.01); hatSlot.addChildNode(n); hatNode = n }
    }
    /// Load every piece once, off the render thread, so trying things on is instant
    static func stock() { let n = Noar(); for t in 0..<3 { var f = Fit(); f.top = Fit.Top.allCases[t]; f.pants = Fit.Pants.allCases[t]; f.shoes = Fit.Shoes.allCases[t % 2]; f.cap = Fit.Cap.allCases[t + 1]; f.glasses = Fit.Glasses.allCases[t + 1]; n.change(f, .none) } }
    private var capped = false, crowning = false
    /// The crown for the king of the tug of war. It replaces the hat and floats down onto his head.
    func setCrown(_ on: Bool) {
        crown?.removeFromParentNode(); crown = nil; crowning = on; if who == .noar { wear(on ? .none : hat) }; guard on else { return }
        let c = SCNNode(), gold = Mats.solid(hex(0xffc62e), rough: 0.22, metal: 0.9), ruby = Mats.solid(hex(0xd8203a), rough: 0.12), lapis = Mats.solid(hex(0x2458d0), rough: 0.12), pearl = Mats.solid(hex(0xfff6e6), rough: 0.15)
        func add(_ g: SCNGeometry, _ m: SCNMaterial, _ p: V3) { g.materials = [m]; let n = SCNNode(geometry: g); n.simdPosition = p; c.addChildNode(n) }
        add(SCNTube(innerRadius: 0.192, outerRadius: 0.208, height: 0.085), gold, .zero); for y in [Float(-0.042), 0.042] { let g = SCNTorus(ringRadius: 0.202, pipeRadius: 0.013); add(g, gold, V3(0, y, 0)) }
        for i in 0..<8 { let a = Float(i) * .pi / 4, x = sin(a) * 0.2, z = cos(a) * 0.2; add(SCNCone(topRadius: 0.004, bottomRadius: 0.052, height: 0.15), gold, V3(x, 0.11, z)); add(SCNSphere(radius: 0.02), pearl, V3(x, 0.19, z)); add(SCNSphere(radius: 0.022), i % 2 == 0 ? ruby : lapis, V3(sin(a) * 0.208, 0, cos(a) * 0.208)) }
        c.simdScale = V3(0.47, 0.47, 0.52); c.simdPosition = V3(0, 0.7, -0.014); hatSlot.addChildNode(c); crown = c
    }
    func setWings(_ on: Bool) {
        if on, wings.isEmpty {
            for s in [Float(1), -1] { let n = Kit.node("wing", V3(0.045 * s, 0.13, -0.21), mat: { let m = Mats.named("wings") { let k = Mats.sculpt().copy() as! SCNMaterial; k.isDoubleSided = true; return k }; return m }()); n.simdScale = V3(1.05 * s, 1.05, 1.05); chest.addChildNode(n); wings.append(n) }
        } else if !on { wings.forEach { $0.removeFromParentNode() }; wings = [] }
    }

    func update(_ dt: Float, _ t0: Float) {
        let t = t0 + seed
        if mood != last { last = mood; moodTime = 0 }
        moodTime += dt; if let c = crown { c.simdPosition.y = damp(c.simdPosition.y, 0.222, 2.4, dt); c.simdEulerAngles = V3(-0.1, (c.simdPosition.y - 0.222) * 9, 0) }
        var aR = V3(0.02, 0, -0.13), aL = V3(0.02, 0, 0.13), fR = V3(-0.28, 0, 0), fL = V3(-0.28, 0, 0)
        var lR = V3(0, 0, -0.035), lL = V3(0, 0, 0.035), sR = V3(0.03, 0, 0), sL = V3(0.03, 0, 0), b = V3.zero, h = V3.zero, c = V3.zero, y: Float = 0, rate: Float = 14, wide: Float = 0.25, frown: Float = 0, talk: Float = 0, fists = false
        let kid: Float = who.adult ? 0 : 1
        switch mood {
        case .run, .stumble:
            phase += dt * (5.2 + speed * 0.78)
            let s = sin(phase), co = cos(phase)
            lR = V3(-s * 0.95 - 0.16, 0, 0); lL = V3(s * 0.95 - 0.16, 0, 0); sR = V3(max(0, co) * 1.6 + 0.14, 0, 0); sL = V3(max(0, -co) * 1.6 + 0.14, 0, 0)
            aR = V3(s * 0.95, 0, -0.16); aL = V3(-s * 0.95, 0, 0.16); fR = V3(-1.45 - s * 0.2, 0.1, 0); fL = V3(-1.45 + s * 0.2, -0.1, 0); fists = true
            b = V3(0.16, s * 0.1, lean * 0.5); c = V3(0.07, -s * 0.26, 0); h = V3(-0.14, s * 0.12, -lean * 0.25); y = abs(co) * 0.06 - 0.04; rate = 30; wide = 0.4
            if mood == .stumble { let q = max(0, 1 - moodTime * 1.6); b.x += 0.7 * q; aR = lerp(aR, V3(-2.2, 0, -0.9), q); aL = lerp(aL, V3(-2.2, 0, 0.9), q); h.x -= 0.5 * q; wide = -0.5; talk = 0.7 }
        case .walk: // a quiet stroll
            phase += dt * (3.4 + speed * 2.6); let s = sin(phase), co = cos(phase)
            lR = V3(-s * 0.5 - 0.04, 0, -0.02); lL = V3(s * 0.5 - 0.04, 0, 0.02); sR = V3(max(0, co) * 0.8 + 0.06, 0, 0); sL = V3(max(0, -co) * 0.8 + 0.06, 0, 0)
            aR = V3(s * 0.42, 0, -0.12); aL = V3(-s * 0.42, 0, 0.12); fR = V3(-0.35, 0, 0); fL = fR; b = V3(0.03, s * 0.05, 0); c = V3(0, -s * 0.09, 0); h.y = sin(t * 0.7) * 0.2; y = -0.015 - abs(s) * 0.02; rate = 16
        case .five: // the right hand follows `high`; a grown-up goes down on one knee
            let br = sin(t * 1.9); c = V3(br * 0.015, 0.1, 0); h = V3(-0.06, 0, 0.04); aL = V3(0.05, 0, 0.16); aR = V3(-0.3, 0, -0.2); fR = V3(-0.7, 0, 0); rate = 10; wide = 1; talk = 0.3
            if seated { lR = V3(-1.5, 0, -0.1); lL = V3(-1.5, 0, 0.1); sR = V3(1.5, 0, 0); sL = sR; y = (0.6 / Bones.unit - bones.hip) / k; h.x = 0.1 }
            else if who != .noar, who != .kian { let shin = abs(bones.knee.y); lR = V3(-1.5, 0, -0.06); sR = V3(1.5, 0, 0); lL = V3(0.05, 0, 0.05); sL = V3(1.56, 0, 0); y = (shin + 0.045 / Bones.unit - bones.hipJoint.y) / k; b.x = 0.06; aL = V3(-0.5, 0, 0.05); fL = V3(-0.12, 0, 0) }
        case .jump:
            lR = V3(-1.25, 0, 0); sR = V3(1.5, 0, 0); lL = V3(0.35, 0, 0); sL = V3(0.9, 0, 0)
            aR = V3(-2.6, 0, -0.5); aL = V3(-1.1, 0, 0.9); fR = V3(-0.4, 0, 0); fL = V3(-0.6, 0, 0); b = V3(0.08, 0, lean * 0.4); c.x = -0.1; h = V3(-0.15, 0, 0); wide = 1; talk = 0.5
        case .slide:
            lR = V3(-1.5, 0, -0.12); lL = V3(-1.25, 0, 0.12); sR = V3(0.12, 0, 0); sL = V3(0.7, 0, 0)
            aR = V3(0.9, 0, -0.7); aL = V3(-0.9, 0, 0.8); fR = V3(-0.3, 0, 0); fL = V3(-0.6, 0, 0); b = V3(-0.8, 0, lean * 0.3); c.x = 0.25; h = V3(0.4, 0, 0); y = -0.41; rate = 22; wide = 0.8; talk = 0.4
        case .fly:
            b = V3(1.12 + sin(t * 3) * 0.05, 0, lean * 0.8); c.x = -0.2; h = V3(-0.75, 0, 0); aR = V3(-2.7, 0, -0.5); aL = V3(-2.7, 0, 0.5); fR = V3(-0.1, 0, 0); fL = fR; wide = 1
            lR = V3(0.12 + sin(t * 6) * 0.12, 0, 0); lL = V3(0.12 - sin(t * 6) * 0.12, 0, 0); sR = V3(0.3, 0, 0); sL = V3(0.3, 0, 0)
        case .idle, .wave, .talk, .point, .proud, .clap:
            // weight shifts from one leg to the other, chest breathes
            let br = sin(t * 1.9), sw = sin(t * 0.45) ; b = V3(0, sin(t * 0.37) * 0.05, sw * 0.022); c = V3(-0.02 + br * 0.018, sin(t * 0.7) * 0.05, -sw * 0.03); h = V3(sin(t * 1.1) * 0.035, sin(t * 0.63) * 0.14, sin(t * 0.9) * 0.035); y = -0.006
            lR.z -= sw * 0.022; lL.z -= sw * 0.022; if !seated { lL.x = -0.05 - max(0, sw) * 0.08; sL.x = 0.08 + max(0, sw) * 0.16; lR.x = -0.03 - max(0, -sw) * 0.08; sR.x = 0.06 + max(0, -sw) * 0.16 }
            aR = V3(0.04 + br * 0.012, 0, -0.13); aL = V3(0.04 + br * 0.012, 0, 0.13); rate = 9
            if mood == .wave { aR = V3(-0.25, 0, -2.3); fR = V3(-0.2, 0, -0.45 + sin(t * 9) * 0.38); h.z += 0.07; c.z += 0.05; wide = 1; talk = 0.25 }
            if mood == .talk { aR = V3(-0.42 + sin(t * 2.7) * 0.2, 0.25, -0.2); fR = V3(-1.15 + sin(t * 3.9) * 0.3, 0, 0.2); aL = V3(-0.25 + sin(t * 2.1 + 1) * 0.16, -0.2, 0.2); fL = V3(-0.85 + sin(t * 3.3 + 1) * 0.28, 0, -0.15); h.x += sin(t * 4.1) * 0.045; h.y += sin(t * 1.7) * 0.06; talk = 0.25 + 0.75 * abs(sin(t * 9.3) * sin(t * 5.7 + 1)); wide = 0.45; frown = -0.5 * max(0, sin(t * 1.9)) }
            if mood == .proud { aR = V3(0.45, 0.2, -0.72); fR = V3(-1.75, 0, 0.35); aL = V3(0.45, -0.2, 0.72); fL = V3(-1.75, 0, -0.35); c.x = -0.1; h.x -= 0.06; wide = 0.9 }
            if mood == .clap { let q = abs(sin(t * 7)); aR = V3(-0.85, 0.1, -0.05); fR = V3(-1.0, 0, 0.46 - q * 0.36); aL = V3(-0.85, -0.1, 0.05); fL = V3(-1.0, 0, -0.46 + q * 0.36); wide = 0.9; talk = 0.2 }
            if seated { lR = V3(-1.5, 0, -0.1); lL = V3(-1.5, 0, 0.1); sR = V3(1.5, 0, 0); sL = V3(1.5, 0, 0); b.x = 0; y = (0.6 / Bones.unit - bones.hip) / k }
            if deep { lR = V3(-1.42, 0, -0.08); lL = V3(-1.42, 0, 0.08); sR = V3(0.62, 0, 0); sL = sR; b.x = -0.1; h.x += 0.08 }
            if mood == .point { aR = V3(-1.6, -0.25, -0.2); fR = V3(-0.08, 0, 0); h.y -= 0.25 }
        case .cheer:
            let j = pow(abs(sin(t * 4.6)), 1.3); y = j * 0.2 - 0.05; aR = V3(-0.25, 0, -2.65 + sin(t * 9.2) * 0.16); aL = V3(-0.25, 0, 2.65 - sin(t * 9.2) * 0.16); fR = V3(-0.45, 0, 0); fL = fR; fists = true
            lR = V3(-0.35 * (1 - j) , 0, -0.09); lL = V3(-0.35 * (1 - j), 0, 0.09); sR = V3(0.7 * (1 - j) + 0.25 * j, 0, 0); sL = sR; c.x = -0.12 * j; h = V3(-0.14, 0, sin(t * 4.6) * 0.08); rate = 20; wide = 1; talk = 0.85
        case .flex: // look at these arms!
            let q = sin(t * 2.6) * 0.5 + 0.5; aR = V3(-0.1, 0, -1.5 - q * 0.12); aL = V3(-0.1, 0, 1.5 + q * 0.12); fR = V3(-0.3, 0, -1.75 - q * 0.3); fL = V3(-0.3, 0, 1.75 + q * 0.3); fists = true; c = V3(-0.1, sin(t * 1.3) * 0.2, 0); h = V3(0.02, sin(t * 1.3) * 0.35, 0); lR.z = -0.14; lL.z = 0.14; y = -0.012; rate = 10; wide = 1; talk = who == .noar ? 0.6 * abs(sin(t * 9.3) * sin(t * 5.7)) : 0
        case .pull:
            let q = strain, w = sin(t * 11) * 0.02 * q; b = V3(-0.34 - q * 0.3, 0.12, w); c = V3(0.12 - q * 0.12, -0.05, 0); h = V3(0.2 + q * 0.2, -0.1, -w * 2); y = -(1 - cos(b.x)) * 0.6 - 0.05 - q * 0.05; rate = 13; fists = true
            phase += dt * (2.2 + min(pace, 1.2) * 11); let st = min(1, 0.22 + pace * 1.5), a1 = max(0, sin(phase)) * st, a2 = max(0, -sin(phase)) * st
            lR = V3(-0.12 + q * 0.16 - a1 * 0.45, 0, -0.08); lL = V3(-0.42 - q * 0.05 - a2 * 0.4, 0, 0.08); sR = V3(0.36 + q * 0.2 + a1 * 0.75, 0, 0); sL = V3(0.3 + q * 0.1 + a2 * 0.7, 0, 0); wide = -0.35 + 0.5 * (1 - q); frown = q; talk = 0.2 + q * 0.4
        case .sit: // flat on the grass, laughing
            y = (0.13 * bones.w - bones.hip) / k; lR = V3(-1.42, 0, -0.22); lL = V3(-1.3, 0, 0.25); sR = V3(0.12, 0, 0); sL = V3(0.5, 0, 0); b.x = -0.28; c.x = 0.06 + abs(sin(t * 7)) * 0.05; h = V3(-0.05 + sin(t * 7) * 0.05, sin(t * 0.8) * 0.2, 0); aR = V3(0.75, 0, -0.35); fR = V3(-0.15, 0, 0); aL = V3(0.7, 0, 0.35); fL = V3(-0.2, 0, 0); wide = 0.8; talk = 0.3 + 0.4 * abs(sin(t * 7)); rate = 10
        case .hug:
            let g = sin(t * 7) * 0.05; aR = V3(-0.9, 0.3, -0.12); aL = V3(-0.9, -0.3, 0.12); fR = V3(-1.35, 0, 0.35); fL = V3(-1.35, 0, -0.35); b = V3(0.05, 0, g); h = V3(-0.05, 0, -g * 2); rate = 12; wide = 1
        }
        if ride != .foot, mood != .hug { // on wheels
            var seat = V3.zero, turn: Float = 0; let w = lean * 0.5, q = duck; fists = ride != .skate; h = V3(-0.05, -lean * 0.3, 0); y = 0; rate = 18; wide = mood == .jump ? 1 : 0.4; frown = 0; talk = mood == .jump ? 0.5 : 0
            func leg(_ f: SIMD2<Float>) -> (Float, Float) { // reach a point (forward, down) from the hip, knee in front
                let a = bones.thigh, c = bones.shin + 0.05, l = min(max(simd_length(f), 0.16), (a + c) * 0.995), k = acos((a * a + c * c - l * l) / (2 * a * c)), u = acos((a * a + l * l - c * c) / (2 * a * l)); return (-(atan2(f.x, f.y) + u), .pi - k) }
            switch ride {
            case .skate: // sideways, knees soft, arms out for balance
                turn = 1.5; seat = V3(-0.02, 0.17 - q * 0.36 - (mood == .jump ? 0.05 : 0.03), 0); b = V3(0.1 + q * 0.5, 0, w); c = V3(0.08 + q * 0.35, -0.6, 0); h = V3(-0.1 - q * 0.6, -0.8, 0)
                let k = q * 0.75 + (mood == .jump ? 0.42 : 0.14); lR = V3(-k - 0.12 - b.x, 0, -0.34); lL = V3(-k - 0.12 - b.x, 0, 0.34); sR = V3(k * 2, 0, 0); sL = sR
                let u = mood == .jump ? Float(0.75) : sin(t * 2.2) * 0.1; aR = V3(-0.15, 0, -1.05 - u); aL = V3(-0.15, 0, 1.05 + u); fR = V3(-0.35, 0, 0); fL = V3(-0.35, 0, 0)
            case .bike:
                phase += dt * speed * 0.72; seat = V3(0, 0.02 + (mood == .jump ? 0.06 : 0) - q * 0.12, -0.26); b = V3(0.42 + q * 0.4, 0, w); c = V3(0.12, 0, 0); h = V3(-0.42 - q * 0.45, -lean * 0.3, 0)
                func pedal(_ a: Float) -> (Float, Float) { leg(SIMD2(0.23 + cos(a) * 0.085, 0.41 - sin(a) * 0.085)) }
                let r = pedal(-phase), l = pedal(-phase + .pi); lR = V3(r.0 - b.x, 0, -0.05); sR = V3(r.1, 0, 0); lL = V3(l.0 - b.x, 0, 0.05); sL = V3(l.1, 0, 0); rate = 40; grip = (V3(-0.25, 0.99, 0.31), V3(0.25, 0.99, 0.31))
            default: // sitting in the bucket
                seat = V3(0, -0.24 + (mood == .jump ? 0.07 : 0) - q * 0.36, -0.07); b = V3(-0.02 + q * 0.3, 0, w * 0.6); c = V3(0.05 + q * 0.4, 0, 0); h = V3(-q * 0.5, -lean * 0.3, 0); lR = V3(-1.45, 0, -0.16); lL = V3(-1.45, 0, 0.16); sR = V3(2.35, 0, 0); sL = sR; grip = (V3(-0.14, 0.81, 0.32), V3(0.14, 0.81, 0.32))
            }
            if mood == .stumble { let k = max(0, 1 - moodTime * 1.6); b.z += sin(moodTime * 22) * 0.2 * k; wide = -0.5; talk = 0.7 }
            rig.simdPosition = damp(rig.simdPosition, seat, 16, dt); rig.simdEulerAngles.y = turn
        } else if hopped { rig.simdPosition = .zero; rig.simdEulerAngles.y = 0; grip = nil }
        if let (k, u) = trick { // on the trampoline: the pose fills the middle of the jump
            let q = ease(min(1, min(u, 1 - u) * 4.5)); wide = 1; talk = 0.6; rate = 26; y = 0
            func to(_ a: V3, _ f: V3, _ l: V3, _ s: V3, _ bb: V3 = .zero, _ hh: V3 = .zero) { func m(_ v: V3) -> V3 { V3(v.x, -v.y, -v.z) }; aR = lerp(V3(-0.6, 0, -0.5), a, q); aL = lerp(V3(-0.6, 0, 0.5), m(a), q); fR = lerp(V3(-0.4, 0, 0), f, q); fL = lerp(V3(-0.4, 0, 0), m(f), q); lR = l * q; lL = m(l) * q; sR = s * q; sL = s * q; b = bb * q; c = V3(-0.05, 0, 0); h = hh * q }
            switch k {
            case .star: to(V3(-0.1, 0, -2.25), V3(-0.05, 0, 0), V3(0, 0, -0.75), .zero, .zero, V3(-0.2, 0, 0))
            case .front, .back: to(V3(-1.15, 0, -0.1), V3(-0.9, 0, 0.2), V3(-2.05, 0, -0.12), V3(2.1, 0, 0), V3(0.35, 0, 0), V3(0.35, 0, 0))
            case .twist: to(V3(-0.75, 0.5, 0.1), V3(-1.9, 0, 0.5), .zero, .zero)
            case .seat: to(V3(0.35, 0, -0.5), V3(-0.1, 0, 0), V3(-1.5, 0, -0.1), V3(0.05, 0, 0), V3(-0.08, 0, 0))
            case .superman: to(V3(-2.95, 0, -0.15), V3(-0.05, 0, 0), V3(0.12, 0, -0.06), V3(0.1, 0, 0), .zero, V3(-0.65, 0, 0)) }
        }
        if bend > 0.001 { b.x += 0.5 * bend; c.x += 0.42 * bend; h.x -= 0.25 * bend; y -= 0.13 * bend; lR.x = lerp(lR.x, -1.35, bend); lL.x = lerp(lL.x, -0.85, bend); sR.x = lerp(sR.x, 1.3, bend); sL.x = lerp(sL.x, 1.15, bend); rate = max(rate, 16) }
        if carry != nil { fists = true }
        hopped = ride != .foot && mood != .hug; let holds = (hopped && ride != .skate || tool && ride == .foot && [.idle, .talk].contains(mood)) && grip != nil
        func set(_ n: SCNNode, _ v: V3) { n.simdEulerAngles = damp(n.simdEulerAngles, v, rate, dt) }
        set(foreR, fR); set(foreL, fL); set(legR, lR); set(legL, lL); set(shinR, sR); set(shinL, sL); set(body, b); set(chest, c); set(head, h)
        if (mood != .pull && !holds) || grip == nil { set(armR, aR); set(armL, aL) }
        body.simdPosition.y = damp(body.simdPosition.y, bones.hip + y * k, 25, dt)
        if mood == .pull, let g = grip { hold(armR, foreR, g.0 / Bones.unit, -1); hold(armL, foreL, g.1 / Bones.unit, 1) }
        if holds, let g = grip { hold(armR, foreR, (g.0 - rig.simdPosition) / Bones.unit, -1); hold(armL, foreL, (g.1 - rig.simdPosition) / Bones.unit, 1) }
        if let g = carry { hold(armR, foreR, (g - rig.simdPosition) / Bones.unit, -1) }; if let g = reach { hold(armL, foreL, (g - rig.simdPosition) / Bones.unit, 1) }
        if mood == .five, let g = high { // fingers up, palm to the front
            hold(armR, foreR, (g - rig.simdPosition) / Bones.unit, -1, tip: 0)
            let up = simd_quatf(simd_float3x3(V3(0, 0, 1), V3(0, -1, 0), V3(1, 0, 0))), w = clamp01((g.y - rest.y) / 0.22); palm = damp(palm, w, 18, dt)
            handR.simdOrientation = simd_slerp(simd_quatf(angle: 0, axis: V3(0, 1, 0)), foreR.simdWorldOrientation.inverse * root.simdWorldOrientation * up, palm)
        } else if palm > 0 { palm = palm < 0.02 ? 0 : damp(palm, 0, 14, dt); handR.simdOrientation = simd_slerp(simd_quatf(angle: 0, axis: V3(0, 1, 0)), handR.simdOrientation, palm < 0.02 ? 0 : 0.8) }
        if fists != fist { fist = fists; for n in [handL, handR] { n.childNodes[0].geometry = Kit.geo(fists ? "fist" : "hand", Mats.sculpt(bones.tint)) } }
        pack.simdEulerAngles.x = mood == .run ? sin(phase * 2) * 0.06 : 0
        for (i, w) in wings.enumerated() { let f = sin(t * 9) * 0.45; w.simdEulerAngles = V3(0.1, (i == 0 ? -1 : 1) * (0.25 + f * 0.6), (i == 0 ? 1 : -1) * (0.25 + f)) }
        // face: blinking, looking about, talking, smiling
        blink -= dt; if blink < 0 { blink = Float.random(in: 1.8...4.8) }
        squint = damp(squint, frown > 0 ? frown * 0.55 : wide > 0.7 ? 0.22 : 0, 8, dt); lid = damp(lid, blink < 0.13 ? 1 : squint, blink < 0.16 ? 45 : 18, dt); open = damp(open, talk, 22, dt)
        look = SIMD2(damp(look.x, gaze?.x ?? sin((t * 0.41).rounded(.down) * 2.7) * 0.22, 14, dt), damp(look.y, gaze?.y ?? sin((t * 0.33).rounded(.down) * 4.1) * 0.07, 14, dt))
        for (ball, cap) in eyes { ball.simdEulerAngles = V3(-look.y, look.x, 0); cap.simdEulerAngles.x = -0.56 + lid * 1.1 - look.y * 0.4 }
        jaw.simdEulerAngles.x = open * (0.13 + 0.03 * kid); let up = wide * 0.0024
        for (n, s) in [(smileL, Float(1)), (smileR, -1)] { n.simdPosition = damp(n.simdPosition, V3(s * (0.03 + max(0, wide) * 0.0016), 0.062 + up, 0.08 - max(0, wide) * 0.0008), 10, dt) }
        for (n, s) in [(browL, Float(1)), (browR, -1)] { n.simdPosition = damp(n.simdPosition, V3(s * (0.032 - max(0, frown) * 0.002), 0.144 + (frown < 0 ? -frown * 0.0045 : -frown * 0.0032) + max(0, wide - 0.6) * 0.004, 0.08), 9, dt); n.simdEulerAngles.z = damp(n.simdEulerAngles.z, max(0, frown) * 0.28 * s, 9, dt) }
    }
    /// Two-bone reach: puts a hand on a point, elbow down and out
    /// Where the right wrist hangs, and how far the arm reaches, in metres
    var rest: V3 { let s = bones.shoulder * Bones.unit; return V3(-s.x - 0.03, s.y - arm * 0.94, 0.05) }
    var arm: Float { (bones.upper + bones.fore) * Bones.unit }
    var shoulder: Float { bones.shoulder.y * Bones.unit }
    private func hold(_ arm: SCNNode, _ fore: SCNNode, _ target: V3, _ side: Float, tip: Float = 0.055) {
        let toRoot = body.simdTransform * chest.simdTransform, p4 = toRoot.inverse * SIMD4(target, 1), s = arm.simdPosition, u = bones.upper, f = bones.fore + tip * bones.hand
        var d = V3(p4.x, p4.y, p4.z) - s; let l = min(max(simd_length(d), 0.12), (u + f) * 0.985); d = simd_normalize(d)
        let a = acos(min(max((u * u + l * l - f * f) / (2 * u * l), -1), 1)), pole = V3(side * 0.55, -1, -0.2), axis = simd_normalize(simd_cross(d, pole)), up = simd_quatf(angle: a, axis: axis).act(d), elbow = up * u, lo = simd_normalize(d * l - elbow), down = V3(0, -1, 0)
        let qa = simd_quatf(from: down, to: up); arm.simdOrientation = qa; fore.simdOrientation = simd_quatf(from: down, to: qa.inverse.act(lo))
    }
}
