// Renders the face portraits and the app icon from the baked models.
import SceneKit
import Metal
struct Bones: Decodable { let neck, head, eye, ex: CGFloat, iris: String, skin: String }
let folk = try! JSONDecoder().decode([String: Bones].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1] + "/people.json")))
let dir = CommandLine.arguments[1] + "/Models", tex = CommandLine.arguments[1] + "/Textures", icon = CommandLine.arguments[2]
func load(_ n: String) -> SCNGeometry {
    let d = try! (Data(contentsOf: URL(fileURLWithPath: "\(dir)/\(n).nmsh")) as NSData).decompressed(using: .lzfse) as Data
    return d.withUnsafeBytes { b in
        let vc = Int(b.loadUnaligned(fromByteOffset: 4, as: UInt32.self)), ic = Int(b.loadUnaligned(fromByteOffset: 8, as: UInt32.self))
        var p=[SCNVector3](), n=[SCNVector3](), c=[Float](), rm=[CGPoint]()
        for i in 0..<vc { let o = 12+i*24
            func f(_ k:Int)->Float{b.loadUnaligned(fromByteOffset:o+k,as:Float.self)}
            func s(_ k:Int)->Float{Float(b.loadUnaligned(fromByteOffset:o+k,as:Int8.self))/127}
            func u(_ k:Int)->Float{Float(b[o+k])/255}
            p.append(SCNVector3(f(0),f(4),f(8))); n.append(SCNVector3(s(12),s(13),s(14)))
            c += [pow(u(16),2.2),pow(u(17),2.2),pow(u(18),2.2),1]; rm.append(CGPoint(x:CGFloat(u(20)),y:CGFloat(u(21)))) }
        let io = 12+vc*24, w = vc<65536 ? 2:4
        let e = SCNGeometryElement(data: Data(b[io..<io+ic*w]), primitiveType:.triangles, primitiveCount: ic/3, bytesPerIndex:w)
        let cs = SCNGeometrySource(data: c.withUnsafeBytes{Data($0)}, semantic:.color, vectorCount:vc, usesFloatComponents:true, componentsPerVector:4, bytesPerComponent:4, dataOffset:0, dataStride:16)
        let g = SCNGeometry(sources:[SCNGeometrySource(vertices:p),SCNGeometrySource(normals:n),cs,SCNGeometrySource(textureCoordinates:rm)], elements:[e])
        let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = NSColor.white
        m.shaderModifiers = [.surface: "#pragma varyings\nfloat2 rm;\n#pragma body\n_surface.roughness = in.rm.x; _surface.metalness = in.rm.y;", .geometry: "#pragma varyings\nfloat2 rm;\n#pragma body\nout.rm = _geometry.texcoords[0];"]
        g.materials=[m]; return g }
}

let R = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
func N(_ n: String, _ p: SCNVector3 = SCNVector3Zero, _ s: CGFloat = 1, yaw: CGFloat = 0) -> SCNNode { let k = SCNNode(geometry: load(n)); k.position = p; k.scale = SCNVector3(s, s, s); k.eulerAngles.y = yaw; return k }
func eyes(_ h: SCNNode, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ s: SCNVector3) { for k in [CGFloat(-1), 1] { let e = N("eye", SCNVector3(k * x, y, z), yaw: k * 0.12); e.scale = s; h.addChildNode(e) } }
/// A person's head and shoulders, scaled so that every portrait has the same frame
func kin(_ w: String, _ head: String? = nil) -> SCNNode {
    let b = folk[w]!, n = SCNNode(), k = N(head ?? w + "_head"), v = Int(b.skin, radix: 16)!; k.scale = SCNVector3(b.head, b.head, b.head); n.addChildNode(k)
    let lid = NSColor(red: pow(CGFloat(v >> 16) / 255, 1) * 0.97, green: CGFloat((v >> 8) & 255) / 255 * 0.9, blue: CGFloat(v & 255) / 255 * 0.88, alpha: 1)
    for s in [CGFloat(1), -1] { let e = SCNNode(), c = N("eyelid"); e.position = SCNVector3(s * b.ex, 0.124, 0.0795 - b.eye); e.scale = SCNVector3(b.eye, b.eye, b.eye); e.addChildNode(N("eye_" + b.iris)); c.geometry!.firstMaterial!.multiply.contents = lid; c.eulerAngles.x = -0.6; e.addChildNode(c); k.addChildNode(e) }
    let t = N(w + "_body", SCNVector3(0, -b.neck, 0)); n.addChildNode(t); let z = 2.62 / b.head * (w == "kian" ? 0.95 : 1); n.scale = SCNVector3(z, z, z); return n
}
func noar() -> SCNNode { kin("noar") }
func mummy() -> SCNNode { let n = N("mummy_head"); eyes(n, 0.092, 0.292, 0.185, SCNVector3(0.062, 0.05, 0.05)); n.addChildNode(N("mummy_torso", SCNVector3(0, -0.49, 0))); return n }
func king() -> SCNNode { let n = N("pharaoh_head"); eyes(n, 0.085, 0.302, 0.172, SCNVector3(0.047, 0.05, 0.045)); n.addChildNode(N("pharaoh_body", SCNVector3(0, -1.03, 0))); return n }
func cat() -> SCNNode { let n = N("cat_body"); let h = N("cat_head", SCNVector3(0, 0.155, 0.235)); eyes(h, 0.056, 0.024, 0.092, SCNVector3(0.03, 0.034, 0.026)); n.addChildNode(h); return n }
func shoot(_ sc: SCNScene, _ eye: SCNVector3, _ at: SCNVector3, _ fov: CGFloat, _ px: Int, _ out: String, alpha: Bool) {
    sc.lightingEnvironment.contents = NSImage(contentsOfFile: tex + "/sky_giza.jpg"); sc.lightingEnvironment.intensity = 1.15
    let c = SCNNode(); c.camera = SCNCamera(); c.camera!.fieldOfView = fov; c.camera!.zNear = 0.05; c.camera!.zFar = 500; c.position = eye; c.look(at: at); sc.rootNode.addChildNode(c)
    if !alpha { c.camera!.wantsHDR = true; c.camera!.wantsExposureAdaptation = false; c.camera!.bloomIntensity = 0.4; c.camera!.bloomThreshold = 0.95; c.camera!.saturation = 1.15 }
    let l = SCNNode(); l.light = SCNLight(); l.light!.type = .directional; l.light!.intensity = 1300; l.light!.color = NSColor(red: 1, green: 0.94, blue: 0.82, alpha: 1); l.light!.castsShadow = true; l.light!.shadowMapSize = CGSize(width: 4096, height: 4096); l.light!.shadowRadius = 4; l.light!.shadowSampleCount = 16; l.light!.orthographicScale = alpha ? 1.2 : 7; l.position = SCNVector3(at.x + 5, at.y + 6, at.z + 9); l.look(at: at); sc.rootNode.addChildNode(l)
    R.scene = sc; R.pointOfView = c
    let i = R.snapshot(atTime: 0, with: CGSize(width: px, height: px), antialiasingMode: .multisampling4X)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep); i.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
    if alpha { try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out)) } else { // App Store icons must be opaque
        let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        c.draw(rep.cgImage!, in: CGRect(x: 0, y: 0, width: px, height: px)); try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out)) }
    print(out)
}
for (n, f, y) in folk.keys.sorted().map { ($0, kin($0), CGFloat(0.31)) } + [("mummy", mummy(), 0.24), ("king", king(), 0.24)] as [(String, SCNNode, CGFloat)] { let s = SCNScene(); s.background.contents = NSColor.clear; f.eulerAngles.y = 0.22; s.rootNode.addChildNode(f); shoot(s, SCNVector3(0, y + 0.06, 2.3), SCNVector3(0, y, 0), ["king", "mum", "marta", "gona", "lulja", "lona", "sokol"].contains(n) ? 25 : 21, 256, "\(tex)/face_\(n).png", alpha: true) }
do { // icon
    let s = SCNScene(); let g = NSImage(size: NSSize(width: 64, height: 64), flipped: false) { r in NSGradient(colors: [NSColor(red: 1, green: 0.82, blue: 0.45, alpha: 1), NSColor(red: 0.35, green: 0.75, blue: 0.95, alpha: 1), NSColor(red: 0.08, green: 0.42, blue: 0.82, alpha: 1)])!.draw(in: r, angle: 90); return true }; s.background.contents = g
    let p = kin("noar", "noar_head_hat"); let hat = N("hat_explorer", SCNVector3(0, 0.146 - 0.28 * 0.335, -0.01), 0.335); p.childNodes[0].addChildNode(hat); p.position = SCNVector3(0.02, 0, 0); p.eulerAngles = SCNVector3(0.02, -0.2, 0.05); s.rootNode.addChildNode(p)
    let m = mummy(); m.position = SCNVector3(-0.62, -0.02, -0.75); m.eulerAngles = SCNVector3(0, 0.35, 0.14); s.rootNode.addChildNode(m)
    let c = cat(); c.scale = SCNVector3(1.35, 1.35, 1.35); c.position = SCNVector3(0.4, -0.23, 0.1); c.eulerAngles.y = -0.3; s.rootNode.addChildNode(c)
    let layers = [9, 8, 7, 6, 5, 4, 3, 2]; for (y, n) in layers.enumerated() { for j in 0..<n { for i in 0..<n where i == 0 || j == 0 || i == n - 1 || j == n - 1 { let o = CGFloat(n - 1) / 2; s.rootNode.addChildNode(N("block_low", SCNVector3(0.35 + (CGFloat(i) - o) * 0.62, -2.3 + CGFloat(y) * 0.56, -12 + (CGFloat(j) - o) * 0.62), 0.6)) } } }
    s.rootNode.addChildNode(N("capstone", SCNVector3(0.35, 2.18, -12), 1.25))
    shoot(s, SCNVector3(0, 0.42, 3.4), SCNVector3(0.0, 0.33, 0), 24, 1024, icon, alpha: false)
}
