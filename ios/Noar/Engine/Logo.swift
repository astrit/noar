import SceneKit

/// The words printed on Noar's shirt: on the chest, and on the back below the bag, where you see them while he runs
enum Logo {
    static let most = 16
    private static let lock = NSRecursiveLock()
    private static var now = "NOAR", shirts: [(SCNMaterial, Bool)] = [], pictures: [Bool: SCNMaterialProperty] = [:]
    static var text: String { lock.withLock { now } }

    // where the print sits on him, in metres: middle height, width, height. Together they fill a square picture.
    private static let chest = (y: Float(0.797), w: Float(0.13), h: Float(0.0853)), back = (y: Float(0.578), w: Float(0.2), h: Float(0.0687)), split: Float = 0.6562
    static let shader = """
    {
        float2 lu = in.bp.z > 0.0 ? float2(in.bp.x / \(chest.w) + 0.5, (\(chest.y) - in.bp.y) / \(chest.h) + 0.5) : float2(0.5 - in.bp.x / \(back.w), (\(back.y) - in.bp.y) / \(back.h) + 0.5);
        float2 lk = in.bp.z > 0.0 ? float2(1.0 / \(chest.w), \(split / chest.h)) : float2(1.0 / \(back.w), \((1 - split) / back.h)), lx = dfdx(in.bp.xy) * lk, ly = dfdy(in.bp.xy) * lk; // taken before the branch, so the edges stay clean
        if (all(lu > 0.0) && all(lu < 1.0)) {
            constexpr sampler ls(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(8));
            float4 lp = logo.sample(ls, float2(lu.x, in.bp.z > 0.0 ? lu.y * \(split) : \(split) + lu.y * \(1 - split)), gradient2d(lx, ly));
            _surface.diffuse.rgb = _surface.diffuse.rgb * (1.0 - lp.a * k1) + lp.rgb * k1;
        }
    }
    """
    /// Gold on dark cloth, black on light cloth
    private static func light(_ d: Fit.Dye) -> Bool { [.white, .sand, .grey, .orange].contains(d) }
    static func register(_ m: SCNMaterial, on d: Fit.Dye) { lock.withLock { shirts.append((m, light(d))); m.setValue(shared(light(d)), forKey: "logo") } }
    /// Change the words on every shirt at once
    static func write(_ t: String) { lock.withLock { guard t != now else { return }; now = t; pictures = [:]; for (m, l) in shirts { m.setValue(shared(l), forKey: "logo") } } }
    static func picture(_ t: String, on d: Fit.Dye) -> SCNMaterialProperty { lock.withLock { t == now ? shared(light(d)) : property(t, light(d)) } }
    private static func shared(_ l: Bool) -> SCNMaterialProperty { if let p = pictures[l] { return p }; let p = property(now, l); pictures[l] = p; return p }
    private static func property(_ t: String, _ l: Bool) -> SCNMaterialProperty { let p = SCNMaterialProperty(contents: draw(t, l)); p.mipFilter = .linear; return p }

    private static func draw(_ t: String, _ onLight: Bool) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard; let z: CGFloat = 1024, cut = z * CGFloat(split)
        let ink = onLight ? UIColor(red: 0.09, green: 0.08, blue: 0.1, alpha: 1) : UIColor(red: 1, green: 0.78, blue: 0.24, alpha: 1)
        return UIGraphicsImageRenderer(size: CGSize(width: z, height: z), format: f).image { _ in
            for r in [CGRect(x: 0, y: 0, width: z, height: cut), CGRect(x: 0, y: cut, width: z, height: z - cut)] { set(t, in: r.insetBy(dx: 22, dy: 16), ink) }
        }
    }
    /// One line, or two when that makes the letters bigger
    private static func set(_ t: String, in r: CGRect, _ ink: UIColor) {
        func font(_ s: CGFloat) -> UIFont { UIFont(name: "NoarCarved", size: s) ?? .boldSystemFont(ofSize: s) }
        func size(_ l: [String]) -> CGFloat { let w = l.map { ($0 as NSString).size(withAttributes: [.font: font(100)]).width }.max() ?? 1; return min(r.width / max(w, 1) * 100, r.height / CGFloat(l.count) / 0.98) }
        let words = t.split(separator: " ").map(String.init); var best = [words.joined(separator: " ")]
        if words.count > 1 { for k in 1..<words.count { let l = [words[..<k].joined(separator: " "), words[k...].joined(separator: " ")]; if size(l) > size(best) { best = l } } }
        let s = size(best), at: [NSAttributedString.Key: Any] = [.font: font(s), .foregroundColor: ink], step = s * 0.98, top = r.midY - step * CGFloat(best.count) / 2
        for (i, l) in best.enumerated() { let q = (l as NSString).size(withAttributes: at); (l as NSString).draw(at: CGPoint(x: r.midX - q.width / 2, y: top + step * (CGFloat(i) + 0.5) - q.height / 2), withAttributes: at) }
    }
}
