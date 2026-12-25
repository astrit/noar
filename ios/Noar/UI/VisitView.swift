import SwiftUI

struct VisitHUD { var met: Set<Voice> = [], near: Voice?, metres: Int?, flowers = 0, lines: [Line] = [], line = 0, with: Voice?, photo = false, flash = false, done = false, free = false, babi = false, list: [Garden.Fruit: Int]?, hand: VisitStage.Hand?, reward = false, taught = false, bed: VisitStage.Plot?, told: Set<VisitStage.Plot> = [], ride = false, track = [0, 0], bounce = false
    var game = false, solo = false, pulling = false, won = false, card = false, intro: Int?, turn = 0, rope: Float = 0 // the tug of war
    var hosts: Int { Gurrakoc.hosts.filter(met.contains).count } }

struct VisitView: View {
    @EnvironmentObject var m: AppModel
    @EnvironmentObject var n: Narrator
    @State private var from: CGPoint?
    @State private var knob = CGSize.zero
    private func styled(_ s: String) -> AttributedString { var a = AttributedString(s); if let r = n.word, let sr = Range(r, in: s), let ar = Range(sr, in: a) { a[ar].foregroundColor = .white; a[ar].backgroundColor = orange }; return a }
    private var goal: (String, String) {
        let v = m.visit
        if v.free { return ("🏡", "Look around!") }
        if v.hosts < Gurrakoc.hosts.count { return ("👋", "Say hello  \(v.hosts)/\(Gurrakoc.hosts.count)") }
        if !v.met.contains(.dad) { return ("👨", "Find Dad John") }
        return ("🏡", v.metres.map { $0 > 12 ? "Dajt  \($0) m" : "Say hello!" } ?? "Walk to Dajt")
    }
    var body: some View {
        let v = m.visit
        ZStack {
            GeometryReader { g in
                Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { d in
                    let w = d.translation.width, h = d.translation.height, l = max(1, hypot(w, h)); if from == nil, l < 14 { return }
                    from = d.startLocation; let k = min(l, 58); knob = CGSize(width: w / l * k, height: h / l * k); m.visitStage?.send(.stick(SIMD2(Float(knob.width / 58), Float(knob.height / 58))))
                }.onEnded { d in
                    if v.pulling { m.pull() } else if let i = v.intro { m.introduce(i + 1) } else if from == nil { m.visitStage?.send(.tap(SIMD2(Float(d.location.x / g.size.width) * 2 - 1, 1 - Float(d.location.y / g.size.height) * 2), Float(g.size.width / g.size.height))) } else { m.visitStage?.send(.stick(.zero)) }
                    from = nil; knob = .zero })
                    .accessibilityLabel("Drag to walk, or tap where to go").accessibilityAddTraits(.allowsDirectInteraction)
                if let f = from, v.lines.isEmpty, !v.game { ZStack { Circle().fill(.black.opacity(0.22)); Circle().strokeBorder(goldGradient, lineWidth: 4); Circle().fill(goldGradient).frame(width: 54, height: 54).shadow(radius: 4).offset(knob) }.frame(width: 136, height: 136).position(f).allowsHitTesting(false) }
                Color.clear.allowsHitTesting(false).onAppear { m.visitStage?.screen = Float(g.size.width / max(g.size.height, 1)) }.onChange(of: g.size) { _, z in m.visitStage?.screen = Float(z.width / max(z.height, 1)) }
            }.ignoresSafeArea()
            VStack(spacing: 10) {
                HStack(alignment: .top) {
                    RoundButton(icon: "house.fill", label: "Home", color: orange, size: 50) { m.leaveVisit() }; Spacer()
                    if v.game { if !v.card, v.intro == nil, v.pulling || v.won && v.lines.isEmpty { ropeBar(v.rope) } } else if !v.photo, !v.met.isEmpty { Pill(icon: goal.0, text: goal.1).padding(.top, 5) }; Spacer()
                    if v.flowers > 0, !v.photo, !v.game { Pill(icon: "💐", text: "\(v.flowers)").padding(.top, 5) } else { Color.clear.frame(width: 50, height: 50) }
                }
                if let l = v.list, v.lines.isEmpty, !v.photo, !v.game { basket(l) }
                if let t = m.toast, !v.reward { Text(t).font(rounded(24, .black)).engraved().multilineTextAlignment(.center).padding(.horizontal, 24).padding(.vertical, 14).background(StoneFace(color: teal, radius: 12, depth: 4)).transition(.scale.combined(with: .opacity)) }
                if let s = m.aside { HStack(spacing: 12) { Face(who: s.who, size: 50); VStack(alignment: .leading, spacing: 2) { Text(s.who.name).font(rounded(17, .black)).foregroundStyle(orange); Text(s.text).font(rounded(20, .bold)).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0) }.papyrus(16).frame(maxWidth: 480).transition(.move(edge: .top).combined(with: .opacity)) }
                Spacer()
                if v.done { finale } else if v.reward { prize } else if v.card { crowned } else if let i = v.intro { player(Gurrakoc.intro[i], i) } else if v.pulling { pullButton } else if v.lines.indices.contains(v.line) { panel(v.lines[v.line]) }
                else if !v.photo, !v.game { if v.ride { dashboard } else if v.bounce { tricks } else if let b = v.bed { VStack(spacing: 12) { about(b); if let h = v.hand { hand(h) } } } else if let h = v.hand { hand(h) } else if let p = v.near { VStack(spacing: 10) { BigButton(text: "High five!", icon: "hand.raised.fill", color: orange, size: 20) { m.visitStage?.send(.five(p)) }; BigButton(text: "Talk to \(p.name)", icon: "bubble.left.fill", color: teal, size: 20) { m.visitStage?.send(.talk(p)) } }.frame(maxWidth: 420).transition(.move(edge: .bottom).combined(with: .opacity)) } else if v.met.count == 2 { Pill(icon: "👆", text: "Drag to walk") } }
            }.padding(.horizontal, 16).padding(.vertical, 10).animation(.spring(duration: 0.3), value: v.near).animation(.spring(duration: 0.25), value: v.hand).animation(.spring(duration: 0.3), value: v.bed).animation(.spring(duration: 0.3), value: v.line).animation(.spring(duration: 0.4), value: v.intro)
            Color.white.ignoresSafeArea().opacity(v.flash ? 1 : 0).allowsHitTesting(false)
        }
    }
    /// Grandfather Sokol's list: what is still to pick
    private func basket(_ l: [Garden.Fruit: Int]) -> some View {
        HStack(spacing: 7) { ForEach(Garden.Fruit.allCases, id: \.self) { f in let k = l[f, default: 0], ok = k >= f.wanted
            VStack(spacing: 1) { Text(f.icon).font(.system(size: 29)); if ok { Image(systemName: "checkmark").font(sym(16)).foregroundStyle(Color(0x2f7d3a)).frame(height: 21) } else { Text("\(k)/\(f.wanted)").font(rounded(17, .black)).foregroundStyle(ink).frame(height: 21) } }
                .frame(width: 58, height: 64).background(RoundedRectangle(cornerRadius: 10).fill(ok ? Color(0xbfe0a0) : Color(0xfff1cf)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(goldGradient, lineWidth: 2.5))).scaleEffect(ok ? 0.94 : 1).accessibilityElement(children: .ignore).accessibilityLabel("\(f.many): \(k) of \(f.wanted)") } }
            .animation(.spring(duration: 0.35, bounce: 0.5), value: l).transition(.move(edge: .top).combined(with: .opacity))
    }
    /// What grows in this bed: name, Albanian name, and something to know
    private func about(_ b: VisitStage.Plot) -> some View {
        let f: Garden.Fruit? = if case let .fruit(k) = b { k } else { nil }, l = m.visit.list, ok = f.map { (l?[$0] ?? 0) >= $0.wanted } ?? false
        return HStack(alignment: .top, spacing: 13) {
            Text(f?.icon ?? "🌱").font(.system(size: 52)).frame(width: 74, height: 78).background(RoundedRectangle(cornerRadius: 12).fill(Color(0xfff6dc)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(goldGradient, lineWidth: 3)))
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) { Text(f?.many.capitalized ?? "Your own bed").font(rounded(25, .black)).foregroundStyle(orange); if let f { Text(f.albanian).font(rounded(19, .bold)).foregroundStyle(teal).environment(\.locale, Locale(identifier: "sq")) } }.lineLimit(1).minimumScaleFactor(0.7)
                Text(f?.fact ?? Gurrakoc.ownBed).font(rounded(18, .semibold)).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
                if f != nil, l == nil, !m.visit.taught { Text("Take the basket to pick them 🧺").font(rounded(16, .heavy)).foregroundStyle(orange) } else if ok { Text("You have enough ✅").font(rounded(16, .heavy)).foregroundStyle(Color(0x2f7d3a)) }
            }; Spacer(minLength: 0)
        }.papyrus(15).frame(maxWidth: 480).id(b).transition(.move(edge: .bottom).combined(with: .opacity))
    }
    private func hand(_ h: VisitStage.Hand) -> some View {
        let (t, i): (String, String) = switch h { case .take: ("Take the basket", "basket.fill"); case .plant: ("Plant a tomato", "leaf.fill"); case .water: ("Give it water", "drop.fill"); case .drive: ("Drive the car", "car.fill"); case let .fetch(d): ("Throw the ball for \(d)", "tennisball.fill"); case let .pick(f): ("Pick the \(f.title)  \(f.icon)", "hand.raised.fill") }
        return BigButton(text: t, icon: i, color: h == .plant ? Color(0x2f7d3a) : h == .water ? teal : orange, size: 25) { m.visitStage?.send(.hand) }.frame(maxWidth: 420).padding(.bottom, 14).transition(.move(edge: .bottom).combined(with: .opacity))
    }
    /// In the car: horn, coins and laps, and out again
    private var dashboard: some View {
        HStack { RoundButton(icon: "speaker.wave.3.fill", label: "Horn", color: orange, size: 72) { m.visitStage?.send(.horn) }; Spacer()
            HStack(spacing: 14) { HStack(spacing: 5) { Coin(size: 26); Text("\(m.visit.track[0])") }; Text("🏁 \(m.visit.track[1])") }.font(rounded(23, .black)).foregroundStyle(ink).padding(.horizontal, 16).padding(.vertical, 11).papyrus(6); Spacer()
            RoundButton(icon: "figure.walk", label: "Get out", color: teal, size: 72) { m.visitStage?.send(.park) } }.frame(maxWidth: 480).padding(.bottom, 8).transition(.move(edge: .bottom).combined(with: .opacity))
    }
    /// On the trampoline: six tricks to choose from
    private var tricks: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3), spacing: 9) { ForEach(Noar.Trick.allCases, id: \.self) { k in
            Button { Sound.shared.play("tap"); UIImpactFeedbackGenerator(style: .medium).impactOccurred(); m.visitStage?.send(.trick(k)) } label: { VStack(spacing: 2) { Text(k.icon).font(.system(size: 34)); Text(k.title).font(rounded(17, .black)).engraved().lineLimit(1).minimumScaleFactor(0.7) }.frame(maxWidth: .infinity).padding(.vertical, 9) }
                .buttonStyle(Chunky(color: [.front, .twist, .superman].contains(k) ? orange : teal, radius: 14, depth: 5)).accessibilityLabel(k.title) } }.frame(maxWidth: 480).padding(.bottom, 6).transition(.move(edge: .bottom).combined(with: .opacity))
    }
    private var prize: some View {
        VStack(spacing: 10) {
            Outlined(text: "Super gardener!", size: 38)
            Photo(item: .hat(.prize)).frame(width: 190, height: 130).background(RadialGradient(colors: [Color(0xfff6dc), Color(0xffd36a).opacity(0)], center: .center, startRadius: 6, endRadius: 100))
            Text("Babi John gives you a gardener's hat!").font(rounded(21, .bold)).foregroundStyle(ink).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) { Coin(size: 32); Text("+50").font(rounded(30, .black)).foregroundStyle(orange) }
            BigButton(text: "Thank you, Babi!", icon: "heart.fill", color: teal, size: 22) { withAnimation(.spring) { m.visit.reward = false } }
        }.papyrus(20).frame(maxWidth: 480).transition(.scale(scale: 0.6).combined(with: .opacity))
    }
    /// Name card of a player, or the banner of a team
    @ViewBuilder private func player(_ p: Gurrakoc.Intro, _ i: Int) -> some View {
        VStack(spacing: 12) {
            switch p {
            case let .team(home):
                VStack(spacing: 8) { Outlined(text: home ? "Familja Malsija" : "Familja Bibaj", size: 42); Text(home ? "The champions" : "The challengers").font(rounded(24, .black)).engraved() }.frame(maxWidth: .infinity).padding(.vertical, 24).background(StoneFace(color: home ? orange : Color(0x2f7d3a), radius: 18, depth: 8))
            case let .player(v):
                let home = TugOfWar.malsija.contains(v), team = home ? 1 : 0, n = home ? i - 11 : i - 1
                HStack(spacing: 15) { Face(who: v, size: 92)
                    VStack(alignment: .leading, spacing: 4) { Text(home ? "Familja Malsija" : "Familja Bibaj").font(rounded(15, .black)).foregroundStyle(home ? orange : Color(0x2f7d3a)); Text(v.name).font(rounded(31, .black)).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.55); Text(Gurrakoc.nick(v)).font(rounded(20, .bold)).foregroundStyle(ink.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.7)
                        HStack(spacing: 5) { ForEach(0..<9, id: \.self) { k in Circle().fill(k <= n ? (team == 1 ? orange : Color(0x2f7d3a)) : ink.opacity(0.2)).frame(width: 9, height: 9) } }.padding(.top, 3) }; Spacer(minLength: 0) }.papyrus(18)
            }
            BigButton(text: "Start the game", icon: "forward.fill", color: teal, size: 19) { m.introduce(Gurrakoc.intro.count) }
        }.frame(maxWidth: 480).id(i).transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
    }
    /// Who is winning: the knot slides towards the stronger family
    private func ropeBar(_ r: Float) -> some View {
        HStack(spacing: 8) {
            Face(who: .beni, size: 42)
            GeometryReader { g in ZStack {
                Capsule().fill(.black.opacity(0.45)); Capsule().fill(LinearGradient(colors: [Color(0xe9c98a), Color(0xb98a4a)], startPoint: .top, endPoint: .bottom)).frame(height: 9).padding(.horizontal, 6)
                Capsule().fill(orange).overlay(Capsule().strokeBorder(goldGradient, lineWidth: 2.5)).frame(width: 18, height: 34).position(x: g.size.width * CGFloat(0.5 + 0.42 * r), y: g.size.height / 2) } }.frame(height: 26)
            Face(who: .noar, size: 42)
        }.frame(maxWidth: 300).padding(.top, 4).animation(.linear(duration: 0.08), value: r).accessibilityElement(children: .ignore).accessibilityLabel(r > 0 ? "Malsija is winning" : "Pull harder!")
    }
    private var pullButton: some View {
        VStack(spacing: 12) {
            Outlined(text: "Tap fast!", size: 38)
            Button { m.pull() } label: { Text("PULL!").font(rounded(44, .black)).engraved().frame(maxWidth: .infinity).padding(.vertical, 26).background(StoneFace(color: orange, radius: 20, depth: 8)) }.buttonStyle(.plain).frame(maxWidth: 420)
        }.padding(.bottom, 14)
    }
    private var crowned: some View {
        VStack(spacing: 11) {
            Outlined(text: "King Noar!", size: 40)
            Text("“We win because we have tattoos!”").font(rounded(21, .bold)).foregroundStyle(ink).multilineTextAlignment(.center)
            BigButton(text: m.visit.solo ? "Home" : m.visit.free ? "Look around" : "Family photo", icon: m.visit.solo ? "house.fill" : m.visit.free ? "figure.walk" : "camera.fill", color: teal, size: 22) { m.afterMatch() }
            BigButton(text: "Play again", icon: "arrow.counterclockwise", color: orange, size: 18) { m.playMatch(again: true) }
        }.papyrus(20).frame(maxWidth: 480)
    }
    private func panel(_ g: Line) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 9) { Face(who: g.who, size: 46); Text(m.visit.babi && g.who == .dad ? "Babi John" : g.who.name).font(rounded(21, .black)).foregroundStyle(orange).lineLimit(1).minimumScaleFactor(0.7); Spacer()
                Button { m.readLine() } label: { Image(systemName: "speaker.wave.2.fill").font(sym(21)).foregroundStyle(teal).frame(width: 46, height: 40) }.accessibilityLabel("Read again") }
            Text(styled(g.text)).font(rounded(23, .semibold)).foregroundStyle(ink).lineSpacing(4).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
            if let s = g.motto { Text("“\(s)”").font(rounded(23, .black)).engraved().multilineTextAlignment(.center).minimumScaleFactor(0.7).frame(maxWidth: .infinity).padding(.vertical, 11).padding(.horizontal, 12).background(StoneFace(color: orange, radius: 10, depth: 4)).environment(\.locale, Locale(identifier: "sq")) }
            BigButton(text: m.visit.line + 1 < m.visit.lines.count ? "Next" : m.visit.photo ? "Smile!" : "OK!", icon: m.visit.line + 1 < m.visit.lines.count ? "chevron.right" : m.visit.photo ? "camera.fill" : "heart.fill", color: teal, size: 22) { m.nextLine() }
        }.papyrus(20).frame(maxWidth: 560).transition(.move(edge: .bottom).combined(with: .opacity))
    }
    private var finale: some View {
        VStack(spacing: 11) {
            Outlined(text: "Familja Malsija", size: 34)
            Text("Sokol  •  Marta  •  Gona  •  Lulja\nJohn  •  Dina  •  Astrit  •  Lona\nNoar  •  Kian  •  Zef  •  Ndreca\nAgron  •  Bekim  •  Miu").font(rounded(18, .bold)).foregroundStyle(ink).multilineTextAlignment(.center).lineSpacing(3)
            BigButton(text: m.visitFromStory ? "Fly on!" : "Home", icon: m.visitFromStory ? "airplane" : "house.fill", color: teal, size: 22) { m.leaveVisit() }
            HStack(spacing: 12) { BigButton(text: "Look around", icon: "figure.walk", color: orange, size: 17) { m.lookAround() }; BigButton(text: "Our tree", icon: "tree.fill", color: Color(0x2f7d3a), size: 17) { m.back = .visit; m.screen = .tree } }
        }.papyrus(20).frame(maxWidth: 480)
    }
}
