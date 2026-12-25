import SwiftUI

/// The family tree. Everything on it comes from this list, so it is easy to add somebody or to move them.
enum FamilyTree {
    struct Spot { var who: Voice, x: CGFloat, y: CGFloat }
    /// Positions on a sheet 400 wide: grandparents, their children with husbands and wives, then the boys
    static let spots: [Spot] = [
        Spot(who: .sokol, x: 160, y: 52), Spot(who: .marta, x: 240, y: 52),
        Spot(who: .gona, x: 34, y: 186), Spot(who: .lulja, x: 100, y: 186), Spot(who: .dad, x: 168, y: 186), Spot(who: .mum, x: 234, y: 186), Spot(who: .astrit, x: 302, y: 186), Spot(who: .lona, x: 366, y: 186),
        Spot(who: .noar, x: 162, y: 322), Spot(who: .kian, x: 240, y: 322)]
    static let pairs: [(CGFloat, CGFloat)] = [(200, 52), (201, 186), (334, 186)]
    static let more: [Voice] = [.zef, .ndreca, .agron, .bekim]
    static let bibaj: [Voice] = [.burim, .beni, .besnik, .blerim, .teodor, .ferdinand, .anton, .kastriot, .uka]
    static func about(_ v: Voice) -> String {
        switch v {
        case .sokol: "Noar's grandfather. Sokol means falcon!"
        case .marta: "Noar's grandmother. She makes the best flija."
        case .gona: "The eldest child of Sokol and Marta. She lives in Switzerland."
        case .lulja: "Noar's aunt. She lives in Switzerland."
        case .dad: "Noar and Kian's dad. The son of Sokol and Marta."
        case .mum: "Noar and Kian's mum. She comes from familja Bibaj."
        case .astrit: "Noar's uncle. He lives in Sweden and built this game."
        case .lona: "She lives in Sweden with Uncle Astrit."
        case .noar: "That's you! Seven years old and the king of the rope."
        case .kian: "Noar's little brother. Two years old!"
        case .beni: "Mum Dina's brother. Daja means Mum's brother."
        case .zef, .ndreca, .agron, .bekim: "Familja Malsija. He pulls the rope on Noar's side!"
        default: "Familja Bibaj, the family of Mum Dina."
        }
    }
}

struct TreeView: View {
    @EnvironmentObject var m: AppModel
    @State private var pick: Voice?
    private let bark = LinearGradient(colors: [Color(0x9a6232), Color(0x5e3516)], startPoint: .leading, endPoint: .trailing), leaf = Color(0x2f7d3a)
    private func short(_ v: Voice) -> String { v.name.split(separator: " ").last.map(String.init) ?? v.name }
    private func face(_ v: Voice, _ s: CGFloat, _ c: Color) -> some View {
        Button { Sound.shared.play("tap"); withAnimation(.spring(duration: 0.3)) { pick = v }; m.narrator.say(short(v) + ". " + FamilyTree.about(v), .narrator) } label: {
            VStack(spacing: 2) { Face(who: v, size: s).overlay(Circle().strokeBorder(pick == v ? orange : c, lineWidth: pick == v ? 5 : 3)).scaleEffect(pick == v ? 1.1 : 1)
                Text(short(v)).font(rounded(16, .black)).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.6) }.frame(width: s + 12)
        }.buttonStyle(.plain).accessibilityLabel(v.name)
    }
    private var branches: some View {
        ZStack {
            Path { p in
                func limb(_ a: CGPoint, _ b: CGPoint) { let k = (a.y + b.y) / 2; p.move(to: a); p.addCurve(to: b, control1: CGPoint(x: a.x, y: k + 8), control2: CGPoint(x: b.x, y: k - 8)) }
                for x in [34, 100, 168, 302] as [CGFloat] { limb(CGPoint(x: 200, y: 98), CGPoint(x: x, y: 160)) }; p.move(to: CGPoint(x: 200, y: 58)); p.addLine(to: CGPoint(x: 200, y: 100))
                for x in [162, 240] as [CGFloat] { limb(CGPoint(x: 201, y: 236), CGPoint(x: x, y: 294)) }; p.move(to: CGPoint(x: 201, y: 190)); p.addLine(to: CGPoint(x: 201, y: 238))
            }.stroke(bark, style: StrokeStyle(lineWidth: 9, lineCap: .round))
            ForEach(0..<18, id: \.self) { i in let k = Double(i); Image(systemName: "leaf.fill").font(.system(size: 13)).foregroundStyle(i % 3 == 0 ? Color(0x5fae2c) : leaf).rotationEffect(.degrees(k * 67)).position(x: 200 + cos(k * 2.4) * (i < 12 ? 150 : 44), y: (i < 12 ? 136 : 270) + sin(k * 1.7) * 9) }
            ForEach(FamilyTree.pairs, id: \.0) { x, y in Path { p in p.move(to: CGPoint(x: x - 20, y: y)); p.addLine(to: CGPoint(x: x + 20, y: y)) }.stroke(Color(0xf2b531), lineWidth: 5); Text("❤️").font(.system(size: 17)).position(x: x, y: y) }
            ForEach(FamilyTree.spots, id: \.who) { s in face(s.who, s.y < 100 ? 66 : s.y > 300 ? 68 : 54, Color(0xf2b531)).position(x: s.x, y: s.y + 11) }
        }.frame(width: 400, height: 382)
    }
    private func clan(_ title: String, _ who: [Voice], _ c: Color) -> some View {
        VStack(spacing: 9) {
            Text(title).font(rounded(19, .black)).engraved().padding(.horizontal, 18).padding(.vertical, 6).background(StoneFace(color: c, radius: 9, depth: 3))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: who.count == 4 ? 4 : 5), spacing: 8) { ForEach(who, id: \.self) { face($0, 52, c) } }
        }
    }
    var body: some View {
        VStack(spacing: 10) {
            HStack { RoundButton(icon: "chevron.left", label: "Back", color: orange, size: 54) { m.narrator.stop(); m.screen = m.back }; Spacer(); Outlined(text: "Our Family Tree", size: 30); Spacer(); Color.clear.frame(width: 54, height: 54) }
            ScrollView { GeometryReader { g in let k = min(1, g.size.width / 400); branches.scaleEffect(k, anchor: .top).frame(width: g.size.width, height: 382 * k, alignment: .top) }.frame(height: 374)
                clan("Also familja Malsija", FamilyTree.more, orange).padding(.bottom, 12)
                clan("Familja Bibaj, Mum's family", FamilyTree.bibaj, leaf)
            }.scrollIndicators(.hidden).papyrus(12).frame(maxWidth: 480)
            if let v = pick { HStack(spacing: 12) { Face(who: v, size: 62); VStack(alignment: .leading, spacing: 2) { Text(v.name).font(rounded(20, .black)).foregroundStyle(orange); Text(FamilyTree.about(v)).font(rounded(18, .bold)).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0) }.papyrus(14).frame(maxWidth: 480).transition(.move(edge: .bottom).combined(with: .opacity)) }
            else { Text("Tap a face!").font(rounded(20, .heavy)).foregroundStyle(cream).cartouche() }
        }.padding(.horizontal, 12).padding(.vertical, 10)
        .onAppear { if let w = Debug.pick { pick = w } }
    }
}
