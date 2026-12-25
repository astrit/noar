import SwiftUI

extension Color { init(_ v: UInt32) { self.init(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255) } }
// Pigments the Egyptians painted with: red ochre, faience, lapis, gold
let ink = Color(0x43240f), cream = Color(0xfff0c8), teal = Color(0x0d7d77), orange = Color(0xb5411c), gold = Color(0xffc02e), lapis = Color(0x1c469f), rose = Color(0xe8433c), clay = Color(0x7c4320), plum = Color(0x6b3893)
let goldGradient = LinearGradient(colors: [Color(0xfff3b0), Color(0xffc93c), Color(0xe8890c)], startPoint: .top, endPoint: .bottom)
let leafGradient = LinearGradient(colors: [Color(0xfffbe0), Color(0xffd873)], startPoint: .top, endPoint: .bottom)
let rimGradient = LinearGradient(colors: [Color(0xffeaa0), Color(0xd9951f), Color(0x9c5f0c)], startPoint: .topLeading, endPoint: .bottomTrailing)
/// Lettering. Heavy text is the game's own chiselled font (Tools/Font); reading text is Optima, which has the same flared strokes.
func rounded(_ s: CGFloat, _ w: Font.Weight = .bold) -> Font { [.heavy, .black].contains(w) ? .custom("NoarCarved", fixedSize: s) : .custom("Optima-Bold", fixedSize: s) }
func sym(_ s: CGFloat, _ w: Font.Weight = .black) -> Font { .system(size: s, weight: w) }

/// Stone grain and papyrus fibres, drawn once
enum Grain {
    private static func make(_ n: Int, _ f: (Int, Int) -> (Bool, Double)) -> UIImage {
        var b = [UInt8](repeating: 0, count: n * n * 4)
        for y in 0..<n { for x in 0..<n { let (light, a) = f(x, y), k = (y * n + x) * 4, v = UInt8(max(0, min(1, a)) * 255); b[k + 3] = v; if light { b[k] = v; b[k + 1] = v; b[k + 2] = UInt8(Double(v) * 0.85) } else { b[k] = UInt8(Double(v) * 0.24); b[k + 1] = UInt8(Double(v) * 0.12) } } }
        let c = CGContext(data: &b, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return UIImage(cgImage: c.makeImage()!, scale: 2, orientation: .up)
    }
    static func hash(_ x: Int, _ y: Int) -> Double { var h = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263); h = (h ^ (h >> 13)) &* 1274126177; return Double((h ^ (h >> 16)) & 0xffff) / 65535 }
    private static func soft(_ x: Double, _ y: Double, _ wrapX: Int, _ wrapY: Int) -> Double { let i = Int(x), j = Int(y), u = x - Double(i), v = y - Double(j); func h(_ a: Int, _ b: Int) -> Double { hash(a % wrapX, b % wrapY) }; let s = u * u * (3 - 2 * u), t = v * v * (3 - 2 * v); return (h(i, j) * (1 - s) + h(i + 1, j) * s) * (1 - t) + (h(i, j + 1) * (1 - s) + h(i + 1, j + 1) * s) * t }
    static let stone = make(256) { x, y in
        let X = Double(x), Y = Double(y), blotch = soft(X / 32, Y / 32, 8, 8) * 0.6 + soft(X / 8, Y / 8, 32, 32) * 0.4 - 0.5, pit = hash(x / 3, y / 3)
        if pit > 0.985 { return (false, 0.3) }
        let v = blotch * 0.42 + (hash(x, y) - 0.5) * 0.16; return (v > 0, abs(v)) }
    static let fibre = make(256) { x, y in
        let X = Double(x), Y = Double(y), a = soft(X / 64, Y / 2, 4, 128), b = soft(X / 2, Y / 64, 128, 4), v = (a - 0.5) * 0.34 + (b - 0.5) * 0.24 + (hash(x, y) - 0.5) * 0.05
        return (v > 0, abs(v) * (v > 0 ? 1.3 : 0.75)) }
    static func fill(_ i: UIImage) -> some View { Image(uiImage: i).resizable(resizingMode: .tile) }
}
/// A block cut by hand: corners knocked off, edges not quite straight
struct Slab: InsettableShape {
    var cut: CGFloat = 12, rough: CGFloat = 1.6, inset: CGFloat = 0
    func inset(by a: CGFloat) -> Slab { var s = self; s.inset += a; return s }
    func path(in r0: CGRect) -> Path {
        let r = r0.insetBy(dx: inset, dy: inset), c = min(max(3, cut - inset * 0.5), min(r.width, r.height) * 0.4)
        let p = [CGPoint(x: r.minX + c, y: r.minY), CGPoint(x: r.maxX - c * 0.8, y: r.minY), CGPoint(x: r.maxX, y: r.minY + c * 0.7), CGPoint(x: r.maxX, y: r.maxY - c), CGPoint(x: r.maxX - c, y: r.maxY), CGPoint(x: r.minX + c * 0.7, y: r.maxY), CGPoint(x: r.minX, y: r.maxY - c * 0.8), CGPoint(x: r.minX, y: r.minY + c)]
        var o = Path(); var first = true
        for i in p.indices { let a = p[i], b = p[(i + 1) % p.count], n = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 22))
            for k in 0..<n { let t = CGFloat(k) / CGFloat(n), j = k == 0 ? 0 : (Grain.hash(k + i * 37, i * 11) - 0.5) * 2 * rough, side = i % 4 == 0, q = CGPoint(x: a.x + (b.x - a.x) * t + (side ? 0 : j), y: a.y + (b.y - a.y) * t + (side ? j : 0)); if first { o.move(to: q); first = false } else { o.addLine(to: q) } } }
        o.closeSubpath(); return o
    }
}
/// Sandstone block, gold rim, painted inlay
struct StoneFace: View {
    var color: Color, radius: CGFloat = 14, depth: CGFloat = 7, frame: CGFloat = 5
    var body: some View {
        let s = Slab(cut: radius)
        ZStack {
            s.fill(Color(0x7a4c22)).overlay(Grain.fill(Grain.stone).clipShape(s)).offset(y: depth)
            s.fill(LinearGradient(colors: [Color(0xf6d9a0), Color(0xd9a75f)], startPoint: .top, endPoint: .bottom)); Grain.fill(Grain.stone).clipShape(s)
            s.strokeBorder(LinearGradient(colors: [.white.opacity(0.75), .clear, Color(0x5a3312).opacity(0.5)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
            let i = s.inset(by: frame)
            i.fill(color); i.fill(LinearGradient(colors: [.black.opacity(0.28), .clear, .white.opacity(0.12)], startPoint: .top, endPoint: .bottom)); Grain.fill(Grain.stone).opacity(0.75).clipShape(i)
            i.strokeBorder(rimGradient, lineWidth: 2.5)
            s.inset(by: frame + 2.5).strokeBorder(LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .top, endPoint: .center), lineWidth: 2)
        }.compositingGroup().shadow(color: .black.opacity(0.35), radius: 6, y: 6)
    }
}
extension View {
    /// Gold-leaf lettering cut into the stone
    func engraved() -> some View { foregroundStyle(leafGradient).shadow(color: .black.opacity(0.75), radius: 0.5, y: -1.2).shadow(color: .black.opacity(0.35), radius: 1.5, y: 2) }
    /// Royal name ring: dark stone, gold rope, and the little bar at the end
    func cartouche(_ h: CGFloat = 13, _ v: CGFloat = 6) -> some View {
        padding(.horizontal, h).padding(.vertical, v).background { ZStack { Capsule().fill(Color(0x2a180c).opacity(0.78)); Capsule().strokeBorder(rimGradient, lineWidth: 2.5) } }
            .overlay(alignment: .trailing) { Capsule().fill(rimGradient).frame(width: 4).padding(.vertical, 1).offset(x: 4) }
    }
    /// Small limestone tile for choices
    func tile(_ on: Bool, _ c: Color = teal, cut: CGFloat = 8) -> some View {
        background { let s = Slab(cut: cut, rough: 1); ZStack { s.fill(on ? Color(0xfff4d2) : Color(0xe3c389)); Grain.fill(Grain.stone).opacity(0.8).clipShape(s); s.strokeBorder(on ? c : Color(0x9a6a34).opacity(0.6), lineWidth: on ? 3.5 : 1.5) }.shadow(color: Color(0x5a3312).opacity(0.45), radius: 0, y: 2.5) }
    }
}
struct Chunky: ButtonStyle {
    var color = orange, radius: CGFloat = 14, depth: CGFloat = 7
    func makeBody(configuration c: Configuration) -> some View {
        c.label.background { StoneFace(color: color, radius: radius, depth: c.isPressed ? 2 : depth) }.offset(y: c.isPressed ? depth - 2 : 0).animation(.spring(duration: 0.15), value: c.isPressed)
    }
}
struct BigButton: View {
    var text: String, icon: String, color = orange, size: CGFloat = 26, glyphs = ""; var act: () -> Void
    var body: some View {
        Button { Sound.shared.play("tap"); act() } label: {
            HStack(spacing: 10) {
                if !glyphs.isEmpty { side }
                Spacer(minLength: 0); Image(systemName: icon).font(sym(size * 0.88)); Text(text).font(rounded(size * 1.12, .heavy)).minimumScaleFactor(0.5).lineLimit(1).layoutPriority(1); Spacer(minLength: 0)
                if !glyphs.isEmpty { side }
            }.engraved().padding(.vertical, size * 0.6).padding(.horizontal, 16).frame(maxWidth: .infinity)
        }.buttonStyle(Chunky(color: color))
    }
    private var side: some View { VStack(spacing: 1) { ForEach(Array(glyphs.enumerated()), id: \.0) { Text(String($0.1)).font(.system(size: size * 0.56)) } }.opacity(0.8).accessibilityHidden(true) }
}
struct RoundButton: View {
    var icon: String, label: String, color = teal, size: CGFloat = 60; var act: () -> Void
    var body: some View {
        Button { Sound.shared.play("tap"); act() } label: { Image(systemName: icon).font(sym(size * 0.38)).engraved().frame(width: size, height: size) }
            .buttonStyle(Chunky(color: color, radius: size * 0.2, depth: 5)).accessibilityLabel(label)
    }
}
/// Painted border: the block pattern that frames Egyptian wall paintings
struct Frieze: View {
    var body: some View { Canvas { g, z in
        let c: [Color] = [lapis, gold, orange, gold, teal, gold], w: CGFloat = 13, n = Int(z.width / w), x0 = (z.width - CGFloat(n) * w) / 2
        for i in 0..<n { let r = CGRect(x: x0 + CGFloat(i) * w, y: 0, width: w - 1.5, height: z.height); g.fill(Path(r), with: .color(c[i % 6])) }
        g.stroke(Path(CGRect(x: x0 - 1, y: 0, width: CGFloat(n) * w, height: z.height)), with: .color(ink.opacity(0.65)), lineWidth: 1.2)
    }.opacity(0.85).accessibilityHidden(true) }
}
/// Sheet of papyrus with worn edges
struct Papyrus: ViewModifier {
    var pad: CGFloat = 22
    func body(content: Content) -> some View {
        content.padding(pad).padding(.vertical, 9).background {
            let s = Slab(cut: 7, rough: 3)
            ZStack {
                s.fill(LinearGradient(colors: [Color(0xfbe9bd), Color(0xefd08f)], startPoint: .top, endPoint: .bottom)); Grain.fill(Grain.fibre).clipShape(s)
                s.stroke(Color(0x8a5522).opacity(0.5), lineWidth: 9).blur(radius: 5).clipShape(s); s.stroke(Color(0x7a4a1c), lineWidth: 1.5)
                VStack { Frieze().frame(height: 9); Spacer(); Frieze().frame(height: 9) }.padding(.horizontal, 13).padding(.vertical, 10)
            }.compositingGroup().shadow(color: .black.opacity(0.4), radius: 14, y: 9)
        }
    }
}
extension View { func papyrus(_ p: CGFloat = 22) -> some View { modifier(Papyrus(pad: p)) } }

struct Outlined: View { // gold lettering with a dark edge
    var text: String, size: CGFloat, edge = Color(0x5a2d08)
    var body: some View {
        let t = Text(text).font(rounded(size, .black)).multilineTextAlignment(.center).minimumScaleFactor(0.5)
        ZStack { ForEach(0..<12, id: \.self) { i in t.foregroundStyle(edge).offset(x: cos(Double(i) * .pi / 6) * size * 0.055, y: sin(Double(i) * .pi / 6) * size * 0.055 + size * 0.03) }.accessibilityHidden(true); t.foregroundStyle(goldGradient) }.compositingGroup().shadow(color: .black.opacity(0.35), radius: 8, y: 6)
    }
}
struct Pill: View {
    var icon: String, text: String
    var body: some View { HStack(spacing: 6) { Text(icon); Text(text).foregroundStyle(cream) }.font(rounded(21, .heavy)).cartouche() }
}
struct Stars: View { var n: Int, size: CGFloat = 24
    var body: some View { HStack(spacing: size * 0.12) { ForEach(0..<3, id: \.self) { i in Image(systemName: "star.fill").font(.system(size: size)).foregroundStyle(i < n ? AnyShapeStyle(goldGradient) : AnyShapeStyle(Color.black.opacity(0.18))).shadow(color: i < n ? .orange.opacity(0.6) : .clear, radius: 5) } }.accessibilityElement().accessibilityLabel("\(n) of 3 stars") } }
struct Coin: View { var size: CGFloat = 26
    var body: some View { ZStack { Circle().fill(goldGradient); Circle().strokeBorder(Color(0xb8700a), lineWidth: size * 0.07); Text("𓆣").font(.system(size: size * 0.6)).foregroundStyle(Color(0x8a4d05)) }.frame(width: size, height: size).accessibilityHidden(true) } }
/// Header for full-page panels
struct Header: View { var title: String; var close: () -> Void
    var body: some View { HStack { RoundButton(icon: "chevron.left", label: "Back", color: orange, size: 54, act: close); Spacer(); Outlined(text: title, size: 30); Spacer(); Color.clear.frame(width: 54, height: 54) }.padding(.horizontal, 16) } }

/// Portraits are rendered from the game's own models (Tools/Portraits)
struct Face: View { var who: Voice, size: CGFloat
    var body: some View {
        ZStack { Circle().fill(LinearGradient(colors: [Color(0x9fe0f0), Color(0x3aa8c8)], startPoint: .top, endPoint: .bottom))
            if let i = ["noar": "face_noar", "king": "face_king", "mummy": "face_mummy", "kian": "face_kian", "mum": "face_mum", "dad": "face_dad"][who.rawValue], let u = Mats.image(i, "png") { Image(uiImage: u).resizable().scaledToFit().padding(size * 0.03) } else { Text(who.icon).font(.system(size: size * 0.66)) }
        }.frame(width: size, height: size).clipShape(Circle()).overlay(Circle().strokeBorder(goldGradient, lineWidth: max(2, size * 0.05))).accessibilityHidden(true)
    } }
