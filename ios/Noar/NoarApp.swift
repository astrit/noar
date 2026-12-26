import SwiftUI
import simd

@main struct NoarApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup { RootView().environmentObject(model).environmentObject(model.narrator).onAppear { Debug.start(model) } }
            .onChange(of: phase) { _, new in if new != .active, model.screen == .run, !model.caught, !Debug.on { model.paused = true } }
    }
}

struct RootView: View {
    @EnvironmentObject var m: AppModel
    var body: some View {
        ZStack {
            StageView(renderer: m.renderer).ignoresSafeArea()
            Group {
                switch m.screen {
                case .title: TitleView()
                case .map: MapView()
                case .setup: SetupView()
                case .story: StoryView()
                case .run: RunView()
                case .quiz: QuizView()
                case .results: ResultsView()
                case .builder: BuilderView()
                case .book: BookView()
                case .wardrobe: WardrobeView()
                case .grownups: GrownupsView()
                case .visit: VisitView()
                case .tree: TreeView()
                }
            }.transition(.opacity)
            if m.veil { Veil().transition(.opacity).zIndex(10) }
        }
        .environment(\.locale, Locale(identifier: "en_US")).statusBarHidden().persistentSystemOverlays(.hidden).preferredColorScheme(.light)
    }
}

/// Loading curtain
struct Veil: View {
    @State private var spin = false
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(0x3a2416), Color(0x1c100a)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            Text("𓂀").font(.system(size: 92)).foregroundStyle(goldGradient).scaleEffect(spin ? 1.08 : 0.94).opacity(spin ? 1 : 0.6)
                .onAppear { withAnimation(.easeInOut(duration: 0.8).repeatForever()) { spin = true } }
        }.accessibilityLabel("Loading")
    }
}

/// Test hooks: only active in debug builds with launch arguments
enum Debug {
    #if DEBUG
    static let args = UserDefaults.standard
    static var on: Bool { args.string(forKey: "screen") != nil }
    static var pick: Voice? { args.string(forKey: "pick").flatMap(Voice.init) }
    static var turn: Float? { args.object(forKey: "turn") == nil ? nil : args.float(forKey: "turn") }
    static var tab: String? { args.string(forKey: "tab") }
    static var quality: Int? { args.object(forKey: "quality") == nil ? nil : args.integer(forKey: "quality") }
    static var writing: Bool { args.bool(forKey: "writing") }
    static var auto: Bool { args.bool(forKey: "auto") }
    private static var acc = 0.0, n = 0, worst = 0.0
    static func frame(_ dt: Double) { acc += dt; n += 1; worst = max(worst, dt); if acc > 2 { if on { print(String(format: "FPS %.0f worst %.0fms", Double(n) / acc, worst * 1000)) }; acc = 0; n = 0; worst = 0 } }
    static func start(_ m: AppModel) {
        #if targetEnvironment(macCatalyst)
        for s in UIApplication.shared.connectedScenes { if let w = s as? UIWindowScene { let z = CGSize(width: args.double(forKey: "w") > 0 ? args.double(forKey: "w") : 430, height: args.double(forKey: "h") > 0 ? args.double(forKey: "h") : 932); w.sizeRestrictions?.minimumSize = z; w.sizeRestrictions?.maximumSize = z } }
        #endif
        guard on else { m.goTitle(); return }
        setbuf(stdout, nil)
        if args.bool(forKey: "fresh") { m.p = Progress() }
        if args.bool(forKey: "rich") { m.p.coins = 12950; m.p.rides = [.skate, .bike]; m.p.ride = .bike; m.p.bests = [1240, 0, 533, 0, 0, 0, 0]; m.p.unlocked = 7; m.p.stars = [3, 2, 3, 1, 0, 0, 0]; m.p.scrolls = [[0, 1, 2], [0, 2], [0, 1, 2], [1], [], [], []]; m.p.hats = [.none, .explorer, .pharaoh]; m.p.taught = true }
        if let f = args.string(forKey: "fit").flatMap({ n in Fit.looks.first { $0.0 == n } }) { m.p.outfit = f.1 }
        if let t = args.string(forKey: "write") { m.p.words = t }
        if let h = args.string(forKey: "hat").flatMap(Hat.init) { m.p.hat = h }
        let c = args.integer(forKey: "chapter"); m.chapter = c
        switch args.string(forKey: "screen")! {
        case "flow": // walks the whole chapter loop in the real app
            m.p.pace = 2; m.p.taught = true; m.startChapter()
            var step = 0
            Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
                switch (step, m.screen) {
                case (0, .story) where !m.veil && !m.outro: step = 1; DispatchQueue.main.asyncAfter(deadline: .now() + 1) { m.nextPage(); print("page", m.page); m.endStory() }
                case (1, .story) where !m.veil && m.outro: step = 2; print("ran: stars \(m.result.stars) coins \(m.result.coins)/\(m.result.total) scrolls \(m.result.scrolls)"); m.page = m.pages.count - 1; m.nextPage()
                case (2, .quiz): step = 3; m.answered(true); m.afterQuiz()
                case (3, .results): step = 4; print("results; unlocked", m.p.unlocked); m.afterResults()
                case (4, .map) where !m.veil && m.chapter == c + 1: print("FLOW OK: sailed to chapter", m.chapter + 1, "coins saved", m.p.coins); exit(0)
                default: break
                } }
        case "sim": Thread.detachNewThread { var jobs = (0..<7).map { RunConfig(chapter: $0) } + (0..<7).map { RunConfig(chapter: $0, endless: true, seed: 11 * ($0 + 1), ride: Ride.allCases[$0 % 4]) } + Ride.allCases.map { RunConfig(chapter: 2, endless: true, seed: 77, ride: $0) }; jobs.append(RunConfig(chapter: 0, tutorial: true)); for p in [Float(0.82), 1.2] { jobs.append(RunConfig(chapter: 5, pace: p)) }
            DispatchQueue.concurrentPerform(iterations: jobs.count) { i in print(RunGame.simulate(jobs[i], limit: jobs[i].endless ? 100 : 240)) }
            for m in ["", "_lo"] { _ = Mummy(lo: m != "") }; for w in Bones.all.keys.sorted() { if let k = Noar.Who(rawValue: w) { _ = Noar(who: k) } }; Noar.stock()
            print(Kit.missing.isEmpty ? "FILES OK" : "FILES MISSING \(Kit.missing.sorted())"); exit(Kit.missing.isEmpty ? 0 : 1) }
        case "tug": m.startMatch(); if auto { var seen = "", t0 = Date(); Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in let v = m.visit, s = "pulling \(v.pulling) won \(v.won) card \(v.card)"; if s != seen { seen = s; print("TUG", s, String(format: "%.1fs rope %.2f", Date().timeIntervalSince(t0), v.rope)); t0 = Date() } } }
        case "visit": m.startVisit(story: args.bool(forKey: "story")); if let a = args.string(forKey: "at") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { func go() { if let s = m.visitStage { s.debugSkip = a; if a == "photo" { m.visit.photo = true; m.visit.lines = Gurrakoc.photo; m.visit.line = args.integer(forKey: "page"); m.visit.done = args.bool(forKey: "done"); if args.bool(forKey: "look") { m.visit.lines = []; DispatchQueue.main.asyncAfter(deadline: .now() + 3) { m.lookAround() } } } } else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: go) } }; go() } }
            if args.bool(forKey: "log") { Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in if let s = m.visitStage { print("AT", s.where_, m.visit.way?.key ?? "-", "been", m.p.spots?.count ?? 0) } } }
            for k in ["stick", "tap"] { if let a = args.string(forKey: k) { let q = a.split(separator: ",").compactMap { Float($0) }; DispatchQueue.main.asyncAfter(deadline: .now() + 4) { guard let s = m.visitStage else { return }; print(k, q, "from", s.where_); s.send(k == "tap" ? .tap(SIMD2(q[0], q[1]), 430.0 / 932) : .stick(SIMD2(q[0], q[1]))); DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { print(k, "to", s.where_, "talking", m.visit.with?.rawValue ?? "-") } } } }
            if auto { var seen = ""; Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in let v = m.visit, s = "met \(v.met.count) metres \(v.metres.map { $0 / 50 * 50 } ?? -1) flowers \(v.flowers) won \(v.won) photo \(v.photo) done \(v.done) \(m.screen) stop \(m.chapter)"; if s != seen { seen = s; print("VISIT", s) }; if v.card, !m.veil { m.afterMatch() }; if v.done, m.screen == .visit { m.leaveVisit() } } }
        case "heights": // looks for cliffs and holes in the country, and for ways that cannot be driven
            Thread.detachNewThread { let m = RoadMap.shared; var lo: Float = 1e9, hi: Float = -1e9, steep: Float = 0, at = V3.zero
                for x in stride(from: Float(-4400), to: 420, by: 7) { for z in stride(from: Float(-1150), to: 600, by: 7) { let h = m.grass(x, z), d = max(abs(m.grass(x + 2, z) - h), abs(m.grass(x, z + 2) - h)) / 2; if h < lo { lo = h }; if h > hi { hi = h }; if d > steep { steep = d; at = V3(x, h, z) } } }
                var bad = 0, tight = 0; for r in m.roads { for k in r.p.indices { let p = r.p[k]; if simd_distance(m.keep(p, 0.95), p) > 0.01, p.z > 14 || p.x < -340 { bad += 1 }; for o in [Float(-1.6), 1.6] { let q = p + r.side[k] * o; if simd_distance(m.keep(q, 0.95), q) > 0.01, q.z > 14 || q.x < -340 { tight += 1; print("TIGHT", q, r.name) } } } }
                for v in [Float(0), 12, 25] { var tries = 0, none = 0, far = 0, onRoad = 0, sum: Float = 0, jump: Float = 0; for (i, r) in m.roads.enumerated() { for x in stride(from: Float(6), to: r.length - 4, by: 24) { for q in [Float(1), -1] { let a = m.point(i, x, dir: q, off: RoadMap.lane); guard a.p.z > 18 || a.p.x < -340 else { continue }; tries += 1
                    guard let b = m.bay(a.p, a.d, v) else { none += 1; continue }; sum += b.length; if b.length > 80 { far += 1 }; let e = m.along(b, b.length); if m.gap(e.x, e.z) < 0.95 { onRoad += 1 }; var l = a.p; for d in stride(from: Float(0), through: b.length, by: 0.5) { let n = m.along(b, d); jump = max(jump, simd_distance(V3(n.x, 0, n.z), V3(l.x, 0, l.z))); l = n } } } }
                    print("PARK at", v, "tries", tries, "no place", none, "further than 80 m", far, "on the road", onRoad, "average", sum / Float(max(1, tries - none)), "biggest step", jump) }
                var ways: [String] = []; for g in OpenRoad.goals where g.key != "home" { if let e = m.places[g.key] { let w = m.route(from: V3(8.8, 0, 20), to: e), l = zip(w, w.dropFirst()).reduce(Float(0)) { $0 + simd_distance($1.0, $1.1) }, jump = zip(w, w.dropFirst()).map { simd_distance($0, $1) }.max() ?? 0; ways.append("\(g.key) \(Int(l)) jump \(Int(jump))") } }
                print("HEIGHTS", lo, hi, "steepest", steep, "at", at, "blocked", bad, "tight", tight, ways.joined(separator: ", ")); exit(0) }
        case "clear": Thread.detachNewThread { let jobs = (0..<7).map { RunConfig(chapter: $0, endless: true, seed: 7) } + (0..<7).map { RunConfig(chapter: $0) }; DispatchQueue.concurrentPerform(iterations: jobs.count) { i in print(RunGame.clear(jobs[i])) }; print("CLEAR DONE"); exit(0) }
        case "clothes": // changes everything, all the time
            m.goTitle(); DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { m.screen = .wardrobe; var n = 0
                Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { t in n += 1; m.p.words = n % 7 == 0 ? nil : ["KIAN", "I love Kosovo", "7", "⚽️🐫", "Dajë Beni"].randomElement()! + "\(n)"
                    m.wear { f in f.top = .allCases.randomElement()!; f.topC = .allCases.randomElement()!; f.pants = .allCases.randomElement()!; f.pantsC = .allCases.randomElement()!; f.shoes = .allCases.randomElement()!; f.shoesC = .allCases.randomElement()!; f.soleC = .allCases.randomElement()!; f.cap = .allCases.randomElement()!; f.glasses = .allCases.randomElement()!; f.bag = .allCases.randomElement()! }
                    if n == 200 { t.invalidate(); let f = m.p.outfit; print("CLOTHES OK", n, "saved", Progress.load().outfit == f); exit(0) } } }
        case "map": m.goMap(c)
        case "story": m.startChapter(); if args.integer(forKey: "page") > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { m.page = args.integer(forKey: "page"); m.readPage() } }
        case "outro": m.pages = chapters[c].outro; m.debugOutro(c, args.integer(forKey: "page"))
        case "run": m.startRun(RunConfig(chapter: c, endless: args.bool(forKey: "endless"), pace: 1, hat: m.p.hat, tutorial: args.bool(forKey: "tutorial"), seed: 7, ride: args.string(forKey: "ride").flatMap(Ride.init) ?? .foot, teachTurn: args.bool(forKey: "teach")))
        case "builder": var d = PyramidDesign(); d.shape = PyramidDesign.Shape(rawValue: args.string(forKey: "shape") ?? "classic")!; let k = args.integer(forKey: "blocks"), all = PyramidDesign.slots(d.shape); d.blocks = all.prefix(k).map { [.sand, .lime, .sand, .blue, .sand, .gold, .red, .gold][Int($0.y) % 8] }; if args.bool(forKey: "decor") { d.decor = Set(PyramidDesign.Decor.allCases) }; m.openBuilder(d)
        case "custom": var d = PyramidDesign(); d.blocks = PyramidDesign.slots(.classic).map { [.sand, .blue, .gold, .red, .lime, .gold][Int($0.y)] }; m.startCustom(d)
        case let s: m.goTitle(); DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { m.screen = ["book": .book, "setup": .setup, "wardrobe": .wardrobe, "grownups": .grownups, "tree": .tree, "results": .results, "quiz": .quiz][s] ?? .title; if s == "results" { m.chapter = 5; m.p.finale = true; m.result = .init(stars: 3, coins: 214, total: 260, scrolls: 3, listens: 5) } }
        }
        if args.bool(forKey: "count") { DispatchQueue.main.asyncAfter(deadline: .now() + 12) { // what is being drawn, heaviest first
            var by: [String: (Int, Int, Int)] = [:]; m.renderer.stage?.scene.rootNode.enumerateHierarchy { n, _ in guard let g = n.geometry, !n.isHidden else { return }; let t = g.elements.reduce(0) { $0 + $1.primitiveCount }, k = g.name ?? "world"; let o = by[k] ?? (0, 0, 0); by[k] = (o.0 + 1, o.1 + t, o.2 + (n.castsShadow ? t : 0)) }
            print("TRIS total", by.values.reduce(0) { $0 + $1.1 }, "shadow", by.values.reduce(0) { $0 + $1.2 }, "nodes", by.values.reduce(0) { $0 + $1.0 }); for (k, v) in by.sorted(by: { $0.value.1 > $1.value.1 }).prefix(28) { print("TRI", k, v.0, v.1, v.2) }; exit(0) } }
        if let dir = args.string(forKey: "shotdir"), let times = args.string(forKey: "shots") {
            for t in times.split(separator: ",").compactMap({ Double($0) }) { DispatchQueue.main.asyncAfter(deadline: .now() + t) { capture(m, "\(dir)/\(args.string(forKey: "name") ?? "s")_\(t == t.rounded() ? "\(Int(t))" : "\(t)").jpg") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + (times.split(separator: ",").compactMap { Double($0) }.max() ?? 5) + 1.5) { exit(0) }
        }
    }
    static func capture(_ m: AppModel, _ path: String) {
        guard let v = m.renderer.view, let w = v.window else { print("no window"); return }
        let img = v.snapshot(); let root = w.rootViewController!.view!
        let out = UIGraphicsImageRenderer(bounds: root.bounds).image { c in
            img.draw(in: v.convert(v.bounds, to: root)); v.isHidden = true; root.backgroundColor = .clear; root.isOpaque = false; root.layer.render(in: c.cgContext); v.isHidden = false
        }
        try? out.jpegData(compressionQuality: 0.88)?.write(to: URL(fileURLWithPath: path)); print("shot", path)
    }
    #else
    static let on = false, auto = false, writing = false, quality: Int? = nil, pick: Voice? = nil, tab: String? = nil, turn: Float? = nil
    static func frame(_ dt: Double) {}
    static func start(_ m: AppModel) { m.goTitle() }
    #endif
}
#if DEBUG
extension AppModel { func debugOutro(_ c: Int, _ pg: Int) { chapter = c; pages = chapters[c].outro; outro = true; page = pg; let h = p.hat; present(.story, music: "story", { StoryStage(chapter: c, inside: c < 6, hat: h) }) { self.readPage() } } }
#endif
