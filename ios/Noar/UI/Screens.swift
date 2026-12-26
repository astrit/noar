import SwiftUI
import SceneKit

struct TitleView: View {
    @EnvironmentObject var m: AppModel
    @State private var bob = false
    var body: some View {
        VStack(spacing: 0) {
            HStack { HStack(spacing: 7) { Coin(size: 27); Text(m.p.coins.nice).font(rounded(21, .heavy)).foregroundStyle(.white) }.cartouche(); Spacer(); RoundButton(icon: "gearshape.fill", label: "For grown-ups", color: lapis, size: 50) { m.screen = .grownups } }
            VStack(spacing: -8) { Outlined(text: "N\u{e000}AR'S", size: 88); Outlined(text: "Pyramid Adventures", size: 35).lineLimit(1) }.scaleEffect(bob ? 1.02 : 0.985).padding(.top, 6)
                .accessibilityElement(children: .ignore).accessibilityLabel("Noar's Pyramid Adventures").accessibilityAddTraits(.isHeader)
                .onAppear { withAnimation(.easeInOut(duration: 1.8).repeatForever()) { bob = true } }
            Spacer()
            VStack(spacing: 12) {
                FamilyButton { m.startVisit() }
                BigButton(text: "Story", icon: "book.fill", color: orange, size: 32, glyphs: "𓂀𓆣") { m.goMap(m.p.unlocked) }
                HStack(spacing: 12) { BigButton(text: "Run", icon: "figure.run", color: teal, size: 19) { m.screen = .setup }; BigButton(text: "Build", icon: "pyramid.fill", color: lapis, size: 19) { m.openBuilder() } }
                HStack(spacing: 12) { BigButton(text: "Tug of war", icon: "trophy.fill", color: Color(0x2f7d3a), size: 16) { m.startMatch() }; BigButton(text: "Family tree", icon: "tree.fill", color: Color(0x2f7d3a), size: 16) { m.back = .title; m.screen = .tree } }
                HStack(spacing: 12) { BigButton(text: "My Scrolls", icon: "scroll.fill", color: clay, size: 16) { m.back = .title; m.screen = .book }; BigButton(text: "Style", icon: "tshirt.fill", color: plum, size: 16) { m.screen = .wardrobe } }
            }.frame(maxWidth: 480)
        }.padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 16)
    }
}

/// The first and biggest thing on the title screen: familja Malsija at home in Gurrakoc
struct FamilyButton: View {
    var act: () -> Void
    private let faces: [Voice] = [.sokol, .marta, .dad, .noar, .mum, .kian]
    var body: some View {
        Button { Sound.shared.play("tap"); act() } label: {
            VStack(spacing: 4) {
                HStack(spacing: -7) { ForEach(faces, id: \.self) { v in Face(who: v, size: v == .noar ? 62 : 50).zIndex(v == .noar ? 1 : 0) } }
                Text("Familja Malsija").font(rounded(43, .black)).lineLimit(1).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true).engraved()
                HStack(spacing: 7) { Image(systemName: "house.fill").font(sym(16)); Text("Visit the family in Gurrakoc").font(rounded(18, .heavy)).lineLimit(1).minimumScaleFactor(0.6) }.engraved()
            }.padding(.vertical, 11).padding(.horizontal, 12).frame(maxWidth: .infinity)
        }.buttonStyle(Chunky(color: Color(0x2f7d3a))).accessibilityElement(children: .ignore).accessibilityLabel("Familja Malsija. Visit the family in Gurrakoc").accessibilityAddTraits(.isButton)
    }
}

struct MapView: View {
    @EnvironmentObject var m: AppModel
    var body: some View {
        let c = stop(m.chapter), locked = m.chapter > m.p.unlocked
        VStack {
            HStack { RoundButton(icon: "house.fill", label: "Home", color: orange, size: 54) { m.goTitle() }; Spacer(); Outlined(text: m.chapter < 6 ? "The Nile" : "The Way Home", size: 32); Spacer(); RoundButton(icon: "scroll.fill", label: "My scrolls", color: clay, size: 54) { m.back = .map; m.screen = .book } }
            Spacer()
            HStack(alignment: .center, spacing: 10) {
                RoundButton(icon: "chevron.left", label: "Previous chapter", size: 52) { m.travel(to: m.chapter - 1) }.opacity(m.chapter > 0 ? 1 : 0.25).disabled(m.chapter == 0)
                Spacer()
                RoundButton(icon: "chevron.right", label: "Next chapter", size: 52) { m.travel(to: m.chapter + 1) }.opacity(m.chapter < swiss.id ? 1 : 0.25).disabled(m.chapter == swiss.id)
            }.padding(.bottom, 6)
            VStack(spacing: 9) {
                Text(c.id == swiss.id ? "The last stop" : "Chapter \(c.id + 1)").font(rounded(17, .heavy)).foregroundStyle(orange)
                Text(c.title).font(rounded(28, .black)).foregroundStyle(ink).multilineTextAlignment(.center).minimumScaleFactor(0.7).lineLimit(2)
                Text("\(c.place)  •  \(c.date)").font(rounded(15, .semibold)).foregroundStyle(ink.opacity(0.7)).multilineTextAlignment(.center)
                if c.id < swiss.id { HStack(spacing: 18) { Stars(n: m.p.stars[c.id], size: 26); HStack(spacing: 4) { Text("📜"); Text("\(m.p.scrolls[c.id].count)/3") }.font(rounded(19, .heavy)).foregroundStyle(ink) }.padding(.vertical, 2) }
                if locked { HStack { Image(systemName: "lock.fill"); Text("Finish chapter \(m.p.unlocked + 1) first") }.font(rounded(19, .heavy)).foregroundStyle(ink.opacity(0.6)).padding(.vertical, 17) } else { BigButton(text: c.id == swiss.id ? "Visit" : "Play", icon: "play.fill", color: teal, size: 28) { m.startChapter() }; if c.id == 6 { BigButton(text: "Visit the family", icon: "figure.walk", color: orange, size: 20) { m.startVisit() } } }
            }.papyrus().frame(maxWidth: 480).id(m.chapter).transition(.scale(scale: 0.95).combined(with: .opacity)).animation(.spring(duration: 0.3), value: m.chapter)
        }.padding(.horizontal, 18).padding(.vertical, 10)
        .contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 30).onEnded { v in if abs(v.translation.width) > 40 { m.travel(to: m.chapter + (v.translation.width < 0 ? 1 : -1)) } })
    }
}

struct StoryView: View {
    @EnvironmentObject var m: AppModel
    @EnvironmentObject var n: Narrator
    private func styled(_ s: String) -> AttributedString {
        var a = AttributedString(s)
        if let r = n.word, let sr = Range(r, in: s), let ar = Range(sr, in: a) { a[ar].foregroundColor = .white; a[ar].backgroundColor = orange }
        return a
    }
    var body: some View {
        if m.pages.indices.contains(m.page) {
            let g = m.pages[m.page]
            VStack {
                HStack { RoundButton(icon: "map.fill", label: "Back to the map", color: orange, size: 50) { m.goMap(m.chapter) }; Spacer()
                    HStack(spacing: 7) { ForEach(m.pages.indices, id: \.self) { i in Capsule().fill(i == m.page ? gold : .white.opacity(i < m.page ? 0.9 : 0.4)).frame(width: i == m.page ? 24 : 10, height: 10) } }.cartouche(12, 9).accessibilityLabel("Page \(m.page + 1) of \(m.pages.count)")
                    Spacer(); RoundButton(icon: "forward.fill", label: "Skip the story", color: lapis, size: 50) { m.endStory() } }
                Spacer()
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 9) { Face(who: g.who, size: 46); Text(g.who.name).font(rounded(21, .black)).foregroundStyle(orange); if g.onRadio { Image(systemName: "antenna.radiowaves.left.and.right").foregroundStyle(teal).font(sym(18)) }; Spacer()
                        Button { m.readPage() } label: { Image(systemName: "speaker.wave.2.fill").font(sym(21)).foregroundStyle(teal).frame(width: 46, height: 40) }.accessibilityLabel("Read again") }
                    Text(styled(g.text)).font(rounded(25, .semibold)).foregroundStyle(ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
                    HStack(spacing: 14) { RoundButton(icon: "chevron.left", label: "Previous page", color: clay, size: 58) { m.prevPage() }.opacity(m.page == 0 ? 0.3 : 1).disabled(m.page == 0)
                        BigButton(text: m.page + 1 == m.pages.count ? (m.chapter == swiss.id ? "The end" : m.outro ? "Quiz!" : "Let's run!") : "Next", icon: m.page + 1 == m.pages.count ? "sparkles" : "chevron.right", color: teal, size: 23) { m.nextPage() } }
                }.papyrus().frame(maxWidth: 560).animation(.spring(duration: 0.25), value: m.page)
            }.padding(.horizontal, 16).padding(.vertical, 10)
        }
    }
}

struct RunView: View {
    @EnvironmentObject var m: AppModel
    @State private var used = false
    var body: some View {
        ZStack {
            Color.clear.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                    guard !used else { return }; let w = v.translation.width, h = v.translation.height; guard max(abs(w), abs(h)) > 22 else { return }
                    used = true; m.swipe(abs(w) > abs(h) ? (w > 0 ? .right : .left) : (h > 0 ? .down : .up))
                }.onEnded { v in if !used, max(abs(v.translation.width), abs(v.translation.height)) < 12 { m.swipe(.up) }; used = false }).ignoresSafeArea()
                .accessibilityLabel("Swipe to move, jump and slide").accessibilityAddTraits(.allowsDirectInteraction)
            VStack(spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 5) { ForEach(0..<3, id: \.self) { i in Image(systemName: "heart.fill").font(.system(size: 27)).foregroundStyle(i < m.hud.hearts ? rose : .black.opacity(0.35)).shadow(color: .black.opacity(0.35), radius: 2, y: 2).scaleEffect(i < m.hud.hearts ? 1 : 0.82).animation(.spring, value: m.hud.hearts) } }.accessibilityElement().accessibilityLabel("\(m.hud.hearts) hearts")
                        HStack(spacing: 7) { Coin(size: 27); Text(m.hud.coins.nice).font(rounded(23, .black)).foregroundStyle(.white).monospacedDigit().contentTransition(.numericText()) }.cartouche(11, 5)
                        HStack(spacing: 6) { Text("🐱").font(.system(size: 21)); Capsule().fill(.white.opacity(0.28)).frame(width: 58, height: 9).overlay(alignment: .leading) { Capsule().fill(goldGradient).frame(width: 58 * CGFloat(m.hud.cat)) }; Text("🎁").font(.system(size: 15)) }.cartouche(9, 4).accessibilityElement().accessibilityLabel("The cat's bag is \(Int(m.hud.cat * 100)) percent full")
                    }
                    Spacer()
                    if m.config.endless { VStack(spacing: 6) { Pill(icon: "🏃", text: "\(m.hud.meters.nice) m"); Pill(icon: "⚡️", text: "Speed \(m.hud.gear)") } } else { HStack(spacing: 4) { ForEach(0..<3, id: \.self) { i in Text("📜").font(.system(size: 25)).opacity(i < m.hud.scrolls ? 1 : 0.35).grayscale(i < m.hud.scrolls ? 0 : 1) } }.cartouche(10, 5) }
                    Spacer(); RoundButton(icon: "pause.fill", label: "Pause", color: orange, size: 50) { m.paused = true }
                }
                if !m.config.endless { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(.black.opacity(0.36)); Capsule().fill(goldGradient).frame(width: max(12, g.size.width * CGFloat(m.hud.progress))); Face(who: .noar, size: 28).offset(x: max(0, (g.size.width - 24) * CGFloat(m.hud.progress))); Text(chapters[m.chapter].icon).font(.system(size: 19)).frame(maxWidth: .infinity, alignment: .trailing).offset(x: 6) } }.frame(height: 12).accessibilityLabel("\(Int(m.hud.progress * 100)) percent of the way") }
                if let p = m.hud.power { HStack(spacing: 8) { Text(p.icon).font(.system(size: 26)); Capsule().fill(.white.opacity(0.3)).frame(width: 120, height: 11).overlay(alignment: .leading) { Capsule().fill(teal).frame(width: 120 * CGFloat(max(0, m.hud.powerLeft))) } }.cartouche(10, 7).transition(.scale) }
                if let c = m.hud.caller { CallerView(c: c).transition(.move(edge: .top).combined(with: .opacity)) }
                if let f = m.factCard { HStack(alignment: .top, spacing: 12) { Text("📜").font(.system(size: 38)); VStack(alignment: .leading, spacing: 3) { Text(f.title).font(rounded(17, .black)).foregroundStyle(orange); Text(f.short).font(rounded(21, .bold)).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0) }.papyrus(16).frame(maxWidth: 480).transition(.move(edge: .top).combined(with: .opacity)) }
                if let t = m.toast { Text(t).font(rounded(24, .black)).engraved().multilineTextAlignment(.center).padding(.horizontal, 24).padding(.vertical, 14).background(StoneFace(color: teal, radius: 12, depth: 4)).transition(.scale.combined(with: .opacity)) }
                Spacer()
            }.padding(.horizontal, 16).padding(.vertical, 10).allowsHitTesting(true).animation(.spring(duration: 0.3), value: m.hud.caller).animation(.spring(duration: 0.3), value: m.hud.power)
            if let t = m.hud.turn, m.hud.hint == nil { TurnArrow(s: t).id(t).allowsHitTesting(false).transition(.opacity) }
            if let h = m.hud.hint { HintView(s: h).allowsHitTesting(false).transition(.opacity) }
            if m.caught { Popup(low: true) { Outlined(text: "Mummy Hug!", size: 38); Text("The mummies only want a cuddle.").font(rounded(20, .semibold)).foregroundStyle(ink).multilineTextAlignment(.center); BigButton(text: "Keep running!", icon: "figure.run", color: teal) { m.resumeRun() } } }
            if m.paused { Popup { Outlined(text: "Pause", size: 40); BigButton(text: "Keep going", icon: "play.fill", color: teal) { m.paused = false }; BigButton(text: "Start again", icon: "arrow.counterclockwise", color: orange, size: 21) { m.startRun(m.config) }; BigButton(text: m.config.endless ? "Home" : "Map", icon: m.config.endless ? "house.fill" : "map.fill", color: lapis, size: 21) { m.config.endless ? m.goTitle() : m.goMap(m.chapter) } } }
        }.animation(.easeOut(duration: 0.2), value: m.hud.hint)
    }
}
/// A big golden arrow just before a corner
struct TurnArrow: View { var s: Swipe
    @State private var go = false
    var body: some View {
        HStack(spacing: 4) { ForEach(0..<3, id: \.self) { k in Image(systemName: s == .right ? "chevron.right" : "chevron.left").font(.system(size: 74, weight: .black)).foregroundStyle(goldGradient).shadow(color: .black.opacity(0.55), radius: 3, y: 3).opacity(go ? 1 : 0.35).animation(.easeInOut(duration: 0.28).repeatForever().delay(Double(s == .right ? k : 2 - k) * 0.09), value: go) } }
            .offset(y: -40).onAppear { go = true }.accessibilityLabel(s == .right ? "Corner: swipe right" : "Corner: swipe left")
    }
}
struct CallerView: View { var c: HUD.Caller
    var body: some View {
        HStack(spacing: 13) {
            Face(who: c.mum ? .mum : .dad, size: 58).overlay(Circle().strokeBorder(c.good == true ? .green : gold, lineWidth: 4))
            VStack(alignment: .leading, spacing: 0) { Text((c.mum ? Voice.mum : .dad).name + " says").font(rounded(18, .heavy)).foregroundStyle(cream); Text(c.swipe.call).font(rounded(36, .black)).engraved() }
            Image(systemName: c.good == true ? "checkmark.circle.fill" : c.swipe.arrow).font(.system(size: 42, weight: .black)).foregroundStyle(c.good == true ? .green : gold).symbolEffect(.pulse)
        }.padding(.horizontal, 19).padding(.vertical, 13).background(StoneFace(color: lapis, radius: 14, depth: 5))
    } }
struct HintView: View { var s: Swipe; @State private var go = false
    var body: some View {
        let d: CGSize = switch s { case .up: .init(width: 0, height: -110); case .down: .init(width: 0, height: 110); case .left: .init(width: -110, height: 0); case .right: .init(width: 110, height: 0) }
        VStack(spacing: 40) { Spacer(); ZStack { Image(systemName: s.arrow).font(.system(size: 110, weight: .black)).foregroundStyle(goldGradient).shadow(color: .black.opacity(0.5), radius: 8).offset(x: d.width * 0.5, y: d.height * 0.5); Text("👆").font(.system(size: 78)).offset(go ? d : .init(width: -d.width * 0.35, height: -d.height * 0.35)).opacity(go ? 0.3 : 1) }.frame(height: 260)
            Outlined(text: ["up": "Swipe up to jump!", "down": "Swipe down to slide!", "left": "Swipe left!", "right": "Swipe right!"][s.rawValue]!, size: 32); Spacer().frame(height: 50) }
        .id(s).onAppear { go = false; withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: false)) { go = true } }
    } }
struct Popup<C: View>: View { var low = false; @ViewBuilder var content: C
    var body: some View { ZStack { Color.black.opacity(low ? 0.001 : 0.45).ignoresSafeArea(); VStack { if low { Spacer() }; VStack(spacing: low ? 11 : 17) { content }.papyrus(low ? 20 : 26).frame(maxWidth: 400).padding(26) } }.transition(.opacity) } }

struct QuizView: View {
    @EnvironmentObject var m: AppModel
    @State private var picked: Int?
    var body: some View {
        let q = chapters[m.chapter].quiz, right = picked == q.right
        VStack { Spacer()
            VStack(spacing: 15) {
                Outlined(text: "Quiz Time!", size: 34)
                Text(q.ask).font(rounded(24, .bold)).foregroundStyle(ink).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                ForEach(q.options.indices, id: \.self) { i in
                    Button { guard !right else { return }; picked = i; m.answered(i == q.right); if i == q.right { Sound.shared.play("listen_ok"); m.narrator.say(q.why, .narrator) } else { Sound.shared.play("wrong"); m.narrator.say("Good try! Pick another one.", .narrator) } } label: { HStack(spacing: 14) { Text(q.options[i].0).font(.system(size: 34)); Text(q.options[i].1).font(rounded(23, .heavy)); Spacer(); if picked == i { Image(systemName: right ? "checkmark.circle.fill" : "arrow.uturn.left.circle.fill").font(.system(size: 28)) } }.foregroundStyle(cream).padding(.horizontal, 18).padding(.vertical, 12) }
                        .buttonStyle(Chunky(color: picked == i ? (right ? Color(0x2f7d3a) : clay) : lapis, radius: 11, depth: 5))
                }
                if right { HStack { Text(q.why).font(rounded(19, .bold)).foregroundStyle(ink); Pill(icon: "🪙", text: "+25") }; BigButton(text: "Hooray!", icon: "star.fill", color: teal) { m.afterQuiz() } } else { Button("Skip") { m.afterQuiz() }.font(rounded(18, .bold)).foregroundStyle(ink.opacity(0.6)).padding(6) }
            }.papyrus().frame(maxWidth: 480).animation(.spring, value: picked)
        }.padding(16)
    }
}

struct ResultsView: View {
    @EnvironmentObject var m: AppModel
    @State private var shown = 0
    var body: some View {
        let r = m.result
        VStack { Spacer()
            VStack(spacing: 14) {
                Outlined(text: r.endless ? "Great Run!" : (m.chapter == 6 ? "Welcome Home!" : m.chapter == 5 ? "The Amulet is Whole!" : "Well Done!"), size: 36)
                if r.endless { Text("\(r.meters.nice) m").font(rounded(56, .black)).foregroundStyle(teal); Text(r.best ? "New best! 🎉" : "Best: \((m.config.design == nil ? m.p.best(on: m.config.chapter) : m.p.best).nice) m").font(rounded(21, .bold)).foregroundStyle(ink) } else {
                    HStack(spacing: 10) { ForEach(0..<3, id: \.self) { i in Image(systemName: "star.fill").font(.system(size: i == 1 ? 68 : 54)).foregroundStyle(i < min(shown, r.stars) ? AnyShapeStyle(goldGradient) : AnyShapeStyle(Color.black.opacity(0.15))).shadow(color: .orange.opacity(i < min(shown, r.stars) ? 0.7 : 0), radius: 9).scaleEffect(i < shown ? 1 : 0.6) } }
                    AmuletView(count: min(6, max(m.p.unlocked, m.chapter + 1))).frame(width: 96, height: 96)
                    Text("⭐️ " + chapters[m.chapter].lesson).font(rounded(20, .bold)).foregroundStyle(ink).multilineTextAlignment(.center)
                }
                HStack(spacing: 10) { stat("𓆣", r.coins.nice); if !r.endless { stat("📜", "\(r.scrolls)/3") }; stat("👂", "\(r.listens)") }
                BigButton(text: !r.endless && m.chapter >= 5 ? (m.chapter == 5 ? "Time to go home" : "Meet the family!") : r.endless ? (m.config.design != nil ? "My pyramid" : "Choose again") : "Sail on!", icon: r.endless ? "map.fill" : m.chapter == 6 ? "figure.walk" : "sailboat.fill", color: teal) { m.afterResults() }
                BigButton(text: "Again", icon: "arrow.counterclockwise", color: orange, size: 20) { r.endless ? m.startRun(m.config) : m.startChapter() }
            }.papyrus().frame(maxWidth: 480)
        }.padding(16).onAppear { for i in 1...3 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4 * Double(i)) { withAnimation(.spring(duration: 0.5, bounce: 0.5)) { shown = i }; if i <= r.stars, !r.endless { Sound.shared.play("coin") } } } }
    }
    private func stat(_ i: String, _ t: String) -> some View { HStack(spacing: 6) { Text(i).foregroundStyle(orange); Text(t).foregroundStyle(ink) }.font(rounded(22, .black)).padding(.horizontal, 14).padding(.vertical, 8).tile(false) }
}
/// The six coloured pieces found so far
struct AmuletView: View { var count: Int
    static let colors: [Color] = [Color(0x23b5d3), Color(0xe8542f), Color(0xf2c230), Color(0x8a4fd0), Color(0x2f6fe0), Color(0x36b56a)]
    var body: some View { GeometryReader { g in let s = min(g.size.width, g.size.height); ZStack { ForEach(0..<12, id: \.self) { i in Capsule().fill(goldGradient).frame(width: s * 0.1, height: s).rotationEffect(.degrees(Double(i) * 15)) }; Circle().fill(goldGradient).padding(s * 0.07)
        ForEach(0..<6, id: \.self) { i in Path { p in p.move(to: CGPoint(x: s / 2, y: s / 2)); p.addArc(center: CGPoint(x: s / 2, y: s / 2), radius: s * 0.37, startAngle: .degrees(Double(i) * 60 - 88), endAngle: .degrees(Double(i) * 60 - 32), clockwise: false) }.fill(i < count ? Self.colors[i] : Color(0x8a6a3a).opacity(0.5)) }
        Circle().fill(Color(0xfff3b0)).frame(width: s * 0.24).shadow(color: .orange, radius: count >= 6 ? 12 : 2) }.frame(width: s, height: s) }.accessibilityLabel("\(count) of 6 amulet pieces") } }

struct BookView: View {
    @EnvironmentObject var m: AppModel
    @EnvironmentObject var n: Narrator
    @State private var open: String?
    var body: some View {
        VStack(spacing: 12) {
            Header(title: "My Scrolls") { n.stop(); m.screen = m.back }
            ScrollView { VStack(spacing: 16) {
                VStack(spacing: 8) { AmuletView(count: min(6, m.p.unlocked)).frame(width: 110, height: 110); Text(m.p.unlocked >= 6 ? "The Sun Amulet is whole!" : "\(m.p.unlocked) of 6 pieces found").font(rounded(19, .heavy)).foregroundStyle(ink) }.frame(maxWidth: .infinity).papyrus()
                ForEach(chapters) { c in VStack(alignment: .leading, spacing: 10) {
                    HStack { Text(c.icon).font(.system(size: 30)); VStack(alignment: .leading, spacing: 0) { Text(c.title).font(rounded(21, .black)).foregroundStyle(ink); Text(c.place).font(rounded(14, .semibold)).foregroundStyle(ink.opacity(0.65)) }; Spacer() }
                    ForEach(c.facts.indices, id: \.self) { i in let f = c.facts[i], got = m.p.scrolls[c.id].contains(i), key = "\(c.id)-\(i)"
                        Button { guard got else { Sound.shared.play("wrong"); return }; Sound.shared.play("page"); withAnimation(.spring(duration: 0.3)) { open = open == key ? nil : key }; if open == key { n.say(f.long, .king) } else { n.stop() } } label: {
                            VStack(alignment: .leading, spacing: 8) { HStack { Text(got ? "📜" : "❔").font(.system(size: 24)); Text(got ? f.title : "Find this scroll!").font(rounded(18, .heavy)); Spacer(); if got { Image(systemName: open == key ? "chevron.up" : "speaker.wave.2.fill") } }; if open == key { Text(f.long).font(rounded(19, .medium)).multilineTextAlignment(.leading).lineSpacing(3).fixedSize(horizontal: false, vertical: true) } }
                                .foregroundStyle(got ? ink : ink.opacity(0.45)).padding(13).frame(maxWidth: .infinity, alignment: .leading).tile(false).opacity(got ? 1 : 0.6) }.buttonStyle(.plain)
                    } }.papyrus(18) }
            }.frame(maxWidth: 600).padding(.horizontal, 16).padding(.bottom, 30).frame(maxWidth: .infinity) }.scrollIndicators(.hidden)
        }.padding(.top, 10).background(LinearGradient(colors: [Color(0x1d3f7a).opacity(0.75), Color(0x2b1b12).opacity(0.85)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()).safeAreaPadding(.horizontal, 0).overlay(alignment: .top) { EmptyView() }
    }
}

struct WardrobeView: View {
    enum Tab: String, CaseIterable { case looks = "Looks", tops = "Tops", pants = "Pants", shoes = "Shoes", caps = "Caps", glasses = "Glasses", bag = "Bag", hats = "Hats"
        var focus: StoryStage.Focus { switch self { case .looks: .all; case .tops, .bag: .top; case .pants: .legs; case .shoes: .feet; case .caps, .glasses, .hats: .head } } }
    @EnvironmentObject var m: AppModel
    @State private var tab = Tab(rawValue: Debug.tab ?? "") ?? .looks
    @State private var last: CGFloat = 0
    @State private var writing = Debug.writing
    @FocusState private var typing: Bool
    private var stage: StoryStage? { m.renderer.stage as? StoryStage }
    var body: some View {
        VStack(spacing: 0) {
            HStack { RoundButton(icon: "chevron.left", label: "Back", color: orange, size: 54) { m.narrator.stop(); m.screen = .title }; Spacer(); if tab == .hats { HStack(spacing: 7) { Coin(size: 28); Text(m.p.coins.nice).font(rounded(22, .heavy)).foregroundStyle(.white) }.cartouche() } }
            Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 2).onChanged { g in stage?.turn(Float(g.translation.width - last) * 0.013); last = g.translation.width }.onEnded { _ in last = 0 }).accessibilityLabel("Drag to turn Noar round")
                .overlay(alignment: .bottom) { if tab == .tops, !writing { Button { Sound.shared.play("tap"); look(); writing = true } label: { HStack(spacing: 9) { Image(systemName: "pencil").font(sym(21)); Text(m.p.writing).font(rounded(23, .heavy)).lineLimit(1).minimumScaleFactor(0.6) }.engraved().padding(.horizontal, 20).frame(minWidth: 150, minHeight: 50) }.buttonStyle(Chunky(color: orange, radius: 13, depth: 6)).frame(maxWidth: 300).accessibilityLabel("Write on the shirt. It says \(m.p.writing)").padding(.bottom, 14) } }
            if writing { writer } else { VStack(spacing: 10) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 4), spacing: 11) { ForEach(Tab.allCases, id: \.self) { t in Button { tab = t; Sound.shared.play("tap"); look() } label: { Text(t.rawValue).font(rounded(17, .heavy)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).frame(height: 40) }.buttonStyle(Chunky(color: tab == t ? plum : clay, radius: 11, depth: 5)).accessibilityAddTraits(tab == t ? .isSelected : []) } }
                choices.frame(height: 194)
            }.papyrus(14).frame(maxWidth: 680) }
        }.padding(14).onAppear { stage?.title = false; stage?.speaker = .narrator; stage?.face(0); stage?.shot = .dress; look(); DispatchQueue.global(qos: .utility).async { Noar.stock() } }
            .onDisappear { if m.screen == .title { stage?.title = true; stage?.shot = .wide } }
    }
    /// Write anything on the shirt. An empty one says NOAR again.
    private var writer: some View {
        VStack(spacing: 12) {
            TextField("", text: Binding(get: { m.p.words ?? "" }, set: { m.p.words = $0.isEmpty ? nil : String($0.prefix(Logo.most)) }), prompt: Text("NOAR").foregroundStyle(Color(0x4a2c12).opacity(0.35)))
                .font(rounded(30, .heavy)).foregroundStyle(Color(0x4a2c12)).multilineTextAlignment(.center).textFieldStyle(.plain).autocorrectionDisabled().textInputAutocapitalization(.characters).submitLabel(.done)
                .focused($typing).onSubmit(finish).padding(.horizontal, 12).frame(height: 56).tile(true).accessibilityLabel("Words on the shirt and the bag")
            HStack(spacing: 12) {
                Button { m.p.words = nil; Sound.shared.play("tap") } label: { Text("NOAR").font(rounded(21, .heavy)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 46) }.buttonStyle(Chunky(color: clay, radius: 12, depth: 5)).accessibilityLabel("Write NOAR again")
                Button(action: finish) { HStack { Image(systemName: "checkmark").font(sym(19)); Text("Done").font(rounded(21, .heavy)) }.foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 46) }.buttonStyle(Chunky(color: teal, radius: 12, depth: 5))
            }
        }.papyrus(14).frame(maxWidth: 680).onAppear { typing = true }
    }
    private func finish() { typing = false; writing = false; Sound.shared.play("power") }
    private func look() { stage?.focus(tab.focus); stage?.face(Debug.turn ?? (tab == .bag ? 2.5 : tab == .shoes ? 0.6 : 0)) }
    @ViewBuilder private var choices: some View { let f = m.p.outfit
        switch tab {
        case .looks: strip { ForEach(Array(Fit.looks.enumerated()), id: \.offset) { k, l in card(l.0, .look(k, m.p.writing), f == l.1 && m.p.hat == .none, width: 104, height: 170) { m.wear { $0 = l.1 }; if k == 0 { m.narrator.say("Black on black. So cool!", .noar) } } } }
        case .tops: pick(Fit.Top.allCases, f.top, \.title, { .top($0, f.topC, m.p.writing) }, { v in m.wear { $0.top = v } }) { colours(f.topC) { c in m.wear { $0.topC = c } } }
        case .pants: pick(Fit.Pants.allCases, f.pants, \.title, { .pants($0, f.pantsC) }, { v in m.wear { $0.pants = v } }) { colours(f.pantsC) { c in m.wear { $0.pantsC = c } } }
        case .shoes: pick(Fit.Shoes.allCases, f.shoes, \.title, { .shoes($0, f.shoesC, f.soleC) }, { v in m.wear { $0.shoes = v } }, height: 96) { VStack(spacing: 0) { colours(f.shoesC, "Shoe", 32) { c in m.wear { $0.shoesC = c } }; colours(f.soleC, "Sole", 32) { c in m.wear { $0.soleC = c } } } }
        case .caps: pick(Fit.Cap.allCases, m.p.hat == .none ? f.cap : nil, \.title, { $0 == .none ? nil : .cap($0, f.capC) }, { v in m.wear { $0.cap = v } }) { colours(f.capC) { c in m.wear { $0.capC = c } }.opacity(f.cap == .none ? 0.4 : 1).disabled(f.cap == .none) }
        case .glasses: pick(Fit.Glasses.allCases, f.glasses, \.title, { $0 == .none ? nil : .glasses($0, f.glassesC) }, { v in m.wear { $0.glasses = v } }) { colours(f.glassesC) { c in m.wear { $0.glassesC = c } }.opacity(f.glasses == .none ? 0.4 : 1).disabled(f.glasses == .none) }
        case .bag: strip { ForEach(Fit.Bag.allCases, id: \.self) { v in card(v.rawValue.capitalized, .bag(v, m.p.writing), f.bag == v, width: 104, height: 150) { m.wear { $0.bag = v } } } }
        case .hats: strip { ForEach(Hat.allCases) { h in let own = m.p.hats.contains(h), on = m.p.hat == h
            card(h.title, h == .none ? nil : .hat(h), on, width: 104, height: 150, price: own || h == .prize ? nil : h.cost) { m.buy(h) }.opacity(own || h != .prize ? 1 : 0.6) } }
        }
    }
    private func card(_ t: String, _ item: Photos.Item?, _ on: Bool, width: CGFloat = 104, height: CGFloat = 122, price: Int? = nil, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { VStack(spacing: 3) {
            ZStack { RoundedRectangle(cornerRadius: 10).fill(RadialGradient(colors: [Color(0xfff6dc), Color(0xd9b57c)], center: .center, startRadius: 4, endRadius: height * 0.62))
                if let item { Photo(item: item).padding(5) } else { Image(systemName: "nosign").font(.system(size: 34, weight: .bold)).foregroundStyle(Color(0x8a5a2c).opacity(0.6)) } }
            HStack(spacing: 4) { if let price { Coin(size: 17); Text(price.nice).font(rounded(15, .black)) } else { Text(t).font(rounded(15, .heavy)).lineLimit(1).minimumScaleFactor(0.7) } }.foregroundStyle(.white).frame(height: 19)
        }.padding(7).frame(width: width, height: height) }.buttonStyle(Chunky(color: on ? teal : lapis, radius: 13, depth: 6)).accessibilityLabel(price.map { "\(t), \($0) scarabs" } ?? t).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func strip<C: View>(@ViewBuilder _ c: () -> C) -> some View { ScrollView(.horizontal) { HStack(spacing: 11) { c() }.padding(.vertical, 8).padding(.horizontal, 4) }.scrollIndicators(.hidden) }
    private func pick<V: Hashable, C: View>(_ all: [V], _ now: V?, _ title: @escaping (V) -> String, _ item: @escaping (V) -> Photos.Item?, _ act: @escaping (V) -> Void, height: CGFloat = 122, @ViewBuilder _ under: () -> C) -> some View { VStack(spacing: 2) { strip { ForEach(all, id: \.self) { v in card(title(v), item(v), v == now, height: height) { act(v) } } }; under(); Spacer(minLength: 0) } }
    private func colours(_ now: Fit.Dye, _ name: String? = nil, _ size: CGFloat = 46, _ act: @escaping (Fit.Dye) -> Void) -> some View {
        HStack(spacing: 8) { if let name { Text(name).font(rounded(16, .heavy)).foregroundStyle(Color(0x4a2c12)).frame(width: 46, alignment: .leading) }
            ScrollView(.horizontal) { HStack(spacing: 10) { ForEach(Fit.Dye.allCases, id: \.self) { c in Button { act(c) } label: { Circle().fill(Color(c.hex)).overlay(Circle().stroke(c == now ? Color(0xffc93c) : .white.opacity(0.8), lineWidth: c == now ? 5 : 2)).frame(width: size, height: size).shadow(color: .black.opacity(0.35), radius: 2, y: 2) }.buttonStyle(.plain).accessibilityLabel(c.rawValue).accessibilityAddTraits(c == now ? .isSelected : []) } }.padding(5) }.scrollIndicators(.hidden) }
    }
}

struct GrownupsView: View {
    @EnvironmentObject var m: AppModel
    @State private var ask = false
    var body: some View {
        VStack(spacing: 12) { Header(title: "Grown-ups") { m.screen = .title }
            ScrollView { VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 14) {
                    Toggle("Read the story aloud", isOn: $m.p.narration); Text("Turn this off to read the story to your child yourself.").font(rounded(14, .medium)).foregroundStyle(ink.opacity(0.7))
                    Toggle("Music", isOn: $m.p.music); Toggle("Sound effects", isOn: $m.p.effects)
                    Text("Running speed"); HStack(spacing: 9) { ForEach(0..<3, id: \.self) { i in Button { m.p.pace = i; Sound.shared.play("tap") } label: { Text(["Gentle", "Normal", "Fast"][i]).font(rounded(17, .heavy)).lineLimit(1).minimumScaleFactor(0.7).padding(.vertical, 11).frame(maxWidth: .infinity).tile(m.p.pace == i, orange) }.buttonStyle(.plain).accessibilityAddTraits(m.p.pace == i ? .isSelected : []) } }
                }.font(rounded(19, .bold)).foregroundStyle(ink).tint(teal).papyrus()
                VStack(alignment: .leading, spacing: 10) { Text("About the game").font(rounded(21, .black)); Text("Six chapters visit real pyramids, and the seventh brings the family home to Gurrakoc, where Noar can walk around, meet his relatives, visit Dajt and play tug of war. Familja Malsija always wins that game, however slowly you tap. Albanian sayings are shown on screen for you to read together, because the reading voice speaks English. Along the way, Noar finds three history scrolls and hears Mum Dina or Dad John on the radio. Doing what they say earns extra treasure, and every chapter ends with a small lesson about listening.\n\nDates are approximate. Talking pharaohs, sleepy mummies and the Sun Amulet are make-believe, and the villages are drawn from imagination.\n\nNo ads, no purchases, no accounts, and nothing is collected. Progress stays on this device. The roads around Gurrakoc and Istog follow the real map: © OpenStreetMap contributors, openstreetmap.org/copyright.").font(rounded(16, .medium)).lineSpacing(3); Text("For a more natural reading voice, add an Enhanced or Premium English voice in the device's Accessibility settings, under Spoken Content.").font(rounded(15, .medium)).foregroundStyle(ink.opacity(0.75)) }.foregroundStyle(ink).papyrus()
                Button("Erase all progress", role: .destructive) { ask = true }.font(rounded(17, .bold)).frame(maxWidth: .infinity).padding(14).tile(false)
            }.frame(maxWidth: 600).padding(.horizontal, 16).padding(.bottom, 30).frame(maxWidth: .infinity) }.scrollIndicators(.hidden)
        }.padding(.top, 10).background(LinearGradient(colors: [Color(0x1d3f7a).opacity(0.75), Color(0x2b1b12).opacity(0.85)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .alert("Erase all stars, scrolls, hats and pyramids?", isPresented: $ask) { Button("Erase", role: .destructive) { m.p = Progress(); m.goTitle() }; Button("Cancel", role: .cancel) {} } message: { Text("This can't be undone.") }
    }
}
