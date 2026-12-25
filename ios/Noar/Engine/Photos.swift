import SceneKit
import SwiftUI

/// Takes small pictures of clothes and whole outfits for the wardrobe's cards
enum Photos {
    enum Item: Hashable {
        case top(Fit.Top, Fit.Dye, String), pants(Fit.Pants, Fit.Dye), shoes(Fit.Shoes, Fit.Dye, Fit.Dye), cap(Fit.Cap, Fit.Dye), glasses(Fit.Glasses, Fit.Dye), bag(Fit.Bag), hat(Hat), look(Int, String)
    }
    private static let queue = DispatchQueue(label: "photos", qos: .userInitiated), lock = NSLock()
    private static var done: [Item: UIImage] = [:]
    private static let gpu = MTLCreateSystemDefaultDevice()
    static func ready(_ i: Item) -> UIImage? { lock.withLock { done[i] } }
    static func take(_ i: Item) async -> UIImage? {
        if let p = ready(i) { return p }
        return await withCheckedContinuation { c in queue.async { let p = ready(i) ?? autoreleasepool { shoot(i) }; var keep = true; if case let .look(_, t) = i { keep = t == Logo.text }; if let p, keep { lock.withLock { if done.count > 160 { done.removeAll() }; done[i] = p } }; c.resume(returning: p) } }
    }
    /// Cut away the empty edges so that every picture fills its card
    private static func trim(_ i: UIImage) -> UIImage {
        guard let c = i.cgImage else { return i }; let w = c.width, h = c.height; var px = [UInt8](repeating: 0, count: w * h)
        guard let x = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return i }
        x.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h)); var l = w, r = -1, t = h, b = -1
        for y in 0..<h { for k in 0..<w where px[y * w + k] > 12 { l = min(l, k); r = max(r, k); t = min(t, y); b = max(b, y) } }
        guard r > l, b > t, let cut = c.cropping(to: CGRect(x: l, y: t, width: r - l + 1, height: b - t + 1)) else { return i }; return UIImage(cgImage: cut)
    }
    private static func shoot(_ i: Item) -> UIImage? {
        let b = Bones.all["noar"]!, n: SCNNode; var turn = V3(0.1, 0, 0), size = CGSize(width: 420, height: 420), box: (V3, V3)?
        func piece(_ name: String, _ a: Fit.Dye, _ c: Fit.Dye) -> SCNNode { Skins.plain("fit_" + name, Mats.fit(b, a, c)) }
        switch i {
        case let .top(t, c, text): n = Skins.plain("fit_" + t.rawValue, Mats.empty(b, c, c, socks: false, text: text)); turn = V3(0.06, 0, 0)
        case let .pants(p, c): n = Skins.plain("fit_" + p.rawValue, Mats.empty(b, c, c, socks: true)); turn = V3(0.06, 0.45, 0)
        case let .shoes(s, c, d): n = piece(s.rawValue, c, d); turn = V3(0.5, 0.95, 0)
        case let .cap(k, c): n = piece(k.rawValue, c, c); turn = k == .capback ? V3(0.2, 2.5, 0) : V3(0.2, 0.6, 0)
        case let .glasses(g, c): n = piece(g.rawValue, c, c); turn = V3(0.16, 0.5, 0)
        case let .bag(c): n = Noar.bag(c.dye, b); turn = V3(0.1, .pi - 0.3, 0)
        case let .hat(h): n = Kit.node(h.model ?? "hat_explorer", shadow: false); turn = V3(0.12, 0.45, 0)
        case let .look(k, _): let who = Noar(); who.change(Fit.looks[k].1, .none); who.update(0.016, 0.4); n = who.root; turn = V3(0, 0.3, 0); size = CGSize(width: 260, height: 420); box = (V3(-0.42, 0, -0.3), V3(0.42, 1.68, 0.3))
        }
        // turn it, and frame it exactly
        let tilt = SCNNode(), spin = SCNNode(), sc = SCNScene(); sc.rootNode.addChildNode(tilt); tilt.addChildNode(spin); spin.addChildNode(n); tilt.simdEulerAngles.x = turn.x; spin.simdEulerAngles.y = turn.y
        let (lo, hi) = box ?? { let q = n.boundingBox; return (V3(q.min), V3(q.max)) }()
        var a = SIMD2<Float>(repeating: 1e3), z = -a; for k in 0..<8 { let p = tilt.simdConvertPosition(spin.simdConvertPosition(V3(k & 1 == 0 ? lo.x : hi.x, k & 2 == 0 ? lo.y : hi.y, k & 4 == 0 ? lo.z : hi.z), to: tilt), to: nil), s = SIMD2(p.x, p.y); a = simd_min(a, s); z = simd_max(z, s) }
        let cam = SCNNode(), c = SCNCamera(), w = (z - a) / 2, asp = Float(size.width / size.height); c.usesOrthographicProjection = true; c.orthographicScale = Double(max(w.y, w.x / asp) * (box == nil ? 0.98 : 1.03)); c.zNear = 0.01; c.zFar = 20; c.wantsHDR = true; c.wantsExposureAdaptation = false; c.exposureOffset = 0.35
        cam.camera = c; cam.simdPosition = V3((a.x + z.x) / 2, (a.y + z.y) / 2, 8); sc.rootNode.addChildNode(cam)
        for (at, power) in [(V3(-3, 4, 5), 900), (V3(4, 2, -2), 1100), (V3(3, 1, 4), 260)] as [(V3, CGFloat)] { let l = SCNLight(); l.type = .directional; l.intensity = power; let ln = SCNNode(); ln.light = l; ln.simdPosition = at; ln.simdLook(at: .zero); sc.rootNode.addChildNode(ln) }
        sc.lightingEnvironment.contents = Mats.image(Theme.all[0].sky); sc.lightingEnvironment.intensity = 1.1; sc.background.contents = UIColor.clear
        let r = SCNRenderer(device: gpu); r.scene = sc; r.pointOfView = cam
        return trim(r.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X))
    }
}

/// Shows one picture; the old one stays until the new one is ready
struct Photo: View {
    let item: Photos.Item
    @State private var picture: UIImage?
    var body: some View { ZStack { if let p = picture ?? Photos.ready(item) { Image(uiImage: p).resizable().scaledToFit().shadow(color: .black.opacity(0.3), radius: 3, y: 3) } }.task(id: item) { picture = await Photos.take(item) }.accessibilityHidden(true) }
}
