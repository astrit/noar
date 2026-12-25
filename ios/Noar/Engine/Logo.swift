import SceneKit

extension Mats {
    /// A painted wooden board for a garden bed
    static func board(_ t: String) -> SCNMaterial {
        named("board " + t) {
            let z = CGSize(width: 768, height: 225), f = UIGraphicsImageRendererFormat(); f.scale = 1
            let img = UIGraphicsImageRenderer(size: z, format: f).image { c in
                UIColor(red: 0.98, green: 0.94, blue: 0.83, alpha: 1).setFill(); c.fill(CGRect(origin: .zero, size: z)); let p = UIBezierPath(roundedRect: CGRect(origin: .zero, size: z).insetBy(dx: 11, dy: 11), cornerRadius: 22); UIColor(red: 0.22, green: 0.48, blue: 0.2, alpha: 1).setStroke(); p.lineWidth = 13; p.stroke()
                Logo.set(t, in: CGRect(origin: .zero, size: z).insetBy(dx: 40, dy: 30), UIColor(red: 0.2, green: 0.3, blue: 0.12, alpha: 1), oneLine: true) }
            let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = img; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.roughness.contents = NSNumber(value: 0.8); m.isDoubleSided = true; return m }
    }
    /// A small name tag that floats in the air
    static func tag(_ t: String) -> SCNMaterial {
        named("tag " + t) {
            let z = CGSize(width: 520, height: 160), f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
            let img = UIGraphicsImageRenderer(size: z, format: f).image { _ in
                let r = CGRect(origin: .zero, size: z).insetBy(dx: 8, dy: 8), p = UIBezierPath(roundedRect: r, cornerRadius: 40); UIColor(red: 0.2, green: 0.12, blue: 0.06, alpha: 0.88).setFill(); p.fill(); UIColor(red: 1, green: 0.78, blue: 0.24, alpha: 1).setStroke(); p.lineWidth = 9; p.stroke()
                Logo.set(t, in: r.insetBy(dx: 30, dy: 20), UIColor(red: 1, green: 0.88, blue: 0.5, alpha: 1)) }
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = img; m.diffuse.mipFilter = .linear; m.writesToDepthBuffer = false; m.blendMode = .alpha; return m }
    }
}
/// Noar's words: printed on the chest of his shirt, and big across his bag, where you see them while he runs
enum Logo {
    static let most = 16
    private static let lock = NSRecursiveLock()
    private static var now = "NOAR", shirts: [(SCNMaterial, Bool)] = [], pictures: [Bool: SCNMaterialProperty] = [:]
    static var text: String { lock.withLock { now } }

    // where the print sits on him, in metres: middle height, width, height. Together they fill a square picture.
    private static let chest = (y: Float(0.797), w: Float(0.13), h: Float(0.0853)), bag = (y: Float(0.094), w: Float(0.272), h: Float(0.0935)), split: Float = 0.6562
    static let shirt = shader(chest.y, chest.w, chest.h, from: 0, part: split, side: 1, where: "in.bp.z > 0.0"), pack = shader(bag.y, bag.w, bag.h, from: split, part: 1 - split, side: -1, where: "in.bp.z < -0.125")
    private static func shader(_ y: Float, _ w: Float, _ h: Float, from: Float, part: Float, side: Float, where place: String) -> String { """
    {
        float2 lu = float2(in.bp.x * \(side / w) + 0.5, (\(y) - in.bp.y) / \(h) + 0.5), lk = float2(\(1 / w), \(part / h)), lx = dfdx(in.bp.xy) * lk, ly = dfdy(in.bp.xy) * lk; // taken before the branch, so the edges stay clean
        if (\(place) && all(lu > 0.0) && all(lu < 1.0)) {
            constexpr sampler ls(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(8));
            float4 lp = logo.sample(ls, float2(lu.x, \(from) + lu.y * \(part)), gradient2d(lx, ly));
            _surface.diffuse.rgb = _surface.diffuse.rgb * (1.0 - lp.a * k1) + lp.rgb * k1;
        }
    }
    """ }
    /// Gold on dark cloth, black on light cloth
    private static func light(_ d: Fit.Dye) -> Bool { [.white, .sand, .grey, .orange].contains(d) }
    static func register(_ m: SCNMaterial, on d: Fit.Dye) { lock.withLock { shirts.append((m, light(d))); m.setValue(shared(light(d)), forKey: "logo") } }
    /// Change the words on every shirt and bag at once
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
    static func set(_ t: String, in r: CGRect, _ ink: UIColor, oneLine: Bool = false) {
        func font(_ s: CGFloat) -> UIFont { UIFont(name: "NoarCarved", size: s) ?? .boldSystemFont(ofSize: s) }
        func size(_ l: [String]) -> CGFloat { let w = l.map { ($0 as NSString).size(withAttributes: [.font: font(100)]).width }.max() ?? 1; return min(r.width / max(w, 1) * 100, r.height / CGFloat(l.count) / 0.98) }
        let words = t.split(separator: " ").map(String.init); var best = [words.joined(separator: " ")]
        if words.count > 1, !oneLine { for k in 1..<words.count { let l = [words[..<k].joined(separator: " "), words[k...].joined(separator: " ")]; if size(l) > size(best) { best = l } } }
        let s = size(best), at: [NSAttributedString.Key: Any] = [.font: font(s), .foregroundColor: ink], step = s * 0.98, top = r.midY - step * CGFloat(best.count) / 2
        for (i, l) in best.enumerated() { let q = (l as NSString).size(withAttributes: at); (l as NSString).draw(at: CGPoint(x: r.midX - q.width / 2, y: top + step * (CGFloat(i) + 0.5) - q.height / 2), withAttributes: at) }
    }
}
