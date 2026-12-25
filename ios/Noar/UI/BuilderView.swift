import SwiftUI
import SceneKit

struct BuilderView: View {
    @EnvironmentObject var m: AppModel
    @State private var tab = 0
    @State private var hold: Timer?
    @State private var dragStart: Float?
    @State private var tick = 0
    @State private var confirmNew: PyramidDesign.Shape?
    private var design: PyramidDesign { m.builder?.design ?? m.p.draft }
    var body: some View {
        let d = design, total = PyramidDesign.slots(d.shape).count, done = d.finished
        ZStack {
            Color.clear.contentShape(Rectangle()).ignoresSafeArea().gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).onChanged { v in
                guard let b = m.builder else { return }; if dragStart == nil { dragStart = b.turn }; if abs(v.translation.width) > 8 { b.turn = dragStart! - Float(v.translation.width) * 0.009 }
            }.onEnded { v in dragStart = nil; if hypot(v.translation.width, v.translation.height) < 9 { tapBlock(v.location) } })
            .accessibilityLabel("Your pyramid. Drag to turn it, tap a block to paint it")
            VStack(spacing: 10) {
                HStack { RoundButton(icon: "house.fill", label: "Home", color: orange, size: 52) { m.saveDesign(); m.goTitle() }; Spacer()
                    VStack(spacing: 0) { Outlined(text: "Build!", size: 31); Text(done ? "Finished! 🎉" : "\(m.built) of \(total)").font(rounded(19, .heavy)).foregroundStyle(cream).cartouche(12, 4) }
                    Spacer(); RoundButton(icon: "arrow.uturn.backward", label: "Undo", color: lapis, size: 52) { m.builder?.undo(); m.built = design.blocks.count; m.saveDesign() }.disabled(m.built == 0).opacity(m.built == 0 ? 0.4 : 1) }
                Spacer()
                VStack(spacing: 12) {
                    HStack(spacing: 8) { ForEach(Array(["Blocks", "Shape", "Decorate", "Mine"].enumerated()), id: \.0) { i, t in Button { tab = i; Sound.shared.play("tap") } label: { Text(t).font(rounded(16, .heavy)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(tab == i ? orange : ink).padding(.vertical, 11).padding(.horizontal, 3).frame(maxWidth: .infinity).tile(tab == i, orange) }.accessibilityAddTraits(tab == i ? .isSelected : []) } }
                    switch tab {
                    case 0: LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 8), spacing: 8) { ForEach(PyramidDesign.Block.allCases) { b in Button { m.paint = b; Sound.shared.play("tap") } label: { RoundedRectangle(cornerRadius: 10).fill(Color(uiColor: b.color.ui)).overlay(RoundedRectangle(cornerRadius: 10).fill(LinearGradient(colors: [.white.opacity(0.45), .clear, .black.opacity(0.15)], startPoint: .top, endPoint: .bottom))).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(m.paint == b ? ink : .white, lineWidth: m.paint == b ? 4 : 2)).aspectRatio(1, contentMode: .fit).scaleEffect(m.paint == b ? 1.14 : 1) }.accessibilityLabel(b.title).accessibilityAddTraits(m.paint == b ? .isSelected : []) } }
                        Text(done ? "Tap a block to paint it" : "\(m.paint.title). Hold the button to build fast!").font(rounded(15, .bold)).foregroundStyle(ink.opacity(0.75))
                    case 1: HStack(spacing: 10) { ForEach(PyramidDesign.Shape.allCases) { s in Button { if m.built > 0 && !done { confirmNew = s } else { m.newDesign(s); tab = 0 } } label: { VStack(spacing: 5) { ShapeIcon(s: s).frame(height: 44); Text(s.title).font(rounded(15, .heavy)).foregroundStyle(ink) }.padding(8).frame(maxWidth: .infinity).tile(d.shape == s, orange) } } }
                        Text("Pick a shape to start a new pyramid").font(rounded(15, .bold)).foregroundStyle(ink.opacity(0.75))
                    case 2: LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) { ForEach(PyramidDesign.Decor.allCases) { x in let on = d.decor.contains(x); Button { m.builder?.toggle(x); m.saveDesign(); tick += 1; Sound.shared.play("stone", 0.5) } label: { VStack(spacing: 1) { Text(x.icon).font(.system(size: 30)); Text(x.title).font(rounded(13, .heavy)).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.7) }.padding(.vertical, 6).frame(maxWidth: .infinity).tile(on) }.accessibilityAddTraits(on ? .isSelected : []) } }.id(tick)
                    default: if m.p.designs.isEmpty { Text("Finished pyramids are kept here.").font(rounded(17, .bold)).foregroundStyle(ink.opacity(0.75)).padding(.vertical, 22) } else { ScrollView(.horizontal) { HStack(spacing: 11) { ForEach(m.p.designs.reversed()) { x in Button { m.saveDesign(); m.p.draft = x; m.builder?.load(x); m.built = x.blocks.count; Sound.shared.play("page") } label: { VStack(spacing: 4) { ShapeIcon(s: x.shape, tint: Color(uiColor: x.blocks[x.blocks.count / 2].color.ui)).frame(width: 72, height: 46); Text(x.name).font(rounded(13, .heavy)).foregroundStyle(ink) }.padding(9).tile(x.id == d.id) } } } }.scrollIndicators(.hidden) }
                    }
                    if done { BigButton(text: "Run inside!", icon: "figure.run", color: teal, size: 26) { m.saveDesign(); m.startCustom(design) } } else { buildButton }
                }.papyrus(18).frame(maxWidth: 560)
            }.padding(.horizontal, 14).padding(.vertical, 10)
        }
        .onDisappear { stop() }
        .alert("Start a new pyramid?", isPresented: Binding(get: { confirmNew != nil }, set: { if !$0 { confirmNew = nil } })) { Button("Start new") { if let s = confirmNew { m.newDesign(s); tab = 0 } }; Button("Keep building", role: .cancel) {} } message: { Text("The pyramid you are building will go away.") }
    }
    private var buildButton: some View {
        HStack(spacing: 12) { Image(systemName: "hammer.fill").font(sym(24)); Text("Add a block") }.font(rounded(29, .black)).engraved().padding(.vertical, 17).frame(maxWidth: .infinity)
            .background { StoneFace(color: teal, depth: hold == nil ? 7 : 2) }.offset(y: hold == nil ? 0 : 5)
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in if hold == nil { m.addBlock(); hold = Timer.scheduledTimer(withTimeInterval: 0.13, repeats: true) { t in if Date().timeIntervalSince(started) > 0.35 { m.addBlock() }; if design.finished { stop() } }; started = Date() } }.onEnded { _ in stop() })
            .accessibilityElement().accessibilityLabel("Add a block").accessibilityAddTraits(.isButton).accessibilityAction { m.addBlock() }
    }
    @State private var started = Date()
    private func stop() { hold?.invalidate(); hold = nil; m.saveDesign() }
    private func tapBlock(_ p: CGPoint) {
        guard let v = m.renderer.view else { return }
        for h in v.hitTest(v.convert(p, from: nil), options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]) { if let n = h.node.name, n.hasPrefix("block"), let i = Int(n.dropFirst(5)) { m.builder?.paint(i, m.paint); Sound.shared.play("tap"); m.saveDesign(); return } }
    }
}
struct ShapeIcon: View { var s: PyramidDesign.Shape, tint = Color(0xe9a94a)
    var body: some View { GeometryReader { g in let L = s.layers, h = g.size.height / CGFloat(L.count), u = min(g.size.width / CGFloat(L[0]), h * (s == .tall ? 0.8 : 1.5)); VStack(spacing: 0) { ForEach(L.indices.reversed(), id: \.self) { i in RoundedRectangle(cornerRadius: 1.5).fill(i % 2 == 0 ? tint : tint.opacity(0.75)).frame(width: u * CGFloat(L[i]), height: h - 1).padding(.bottom, 1) } }.frame(maxWidth: .infinity) }.accessibilityHidden(true) } }
