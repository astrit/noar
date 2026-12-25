import SwiftUI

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
                case .story: StoryView()
                case .run: RunView()
                case .quiz: QuizView()
                case .results: ResultsView()
                case .builder: BuilderView()
                case .book: BookView()
                case .wardrobe: WardrobeView()
                case .grownups: GrownupsView()
                }
            }.transition(.opacity)
            if m.veil { Veil().transition(.opacity).zIndex(10) }
        }
        .statusBarHidden().persistentSystemOverlays(.hidden).preferredColorScheme(.light)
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
        if args.bool(forKey: "rich") { m.p.coins = 950; m.p.unlocked = 7; m.p.stars = [3, 2, 3, 1, 0, 0, 0]; m.p.scrolls = [[0, 1, 2], [0, 2], [0, 1, 2], [1], [], [], []]; m.p.hats = [.none, .explorer, .pharaoh]; m.p.taught = true }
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
        case "sim": Thread.detachNewThread { var jobs = (0..<7).map { RunConfig(chapter: $0) } + (0..<3).map { RunConfig(chapter: $0, endless: true, seed: 11 * ($0 + 1)) }; jobs.append(RunConfig(chapter: 0, tutorial: true)); for p in [Float(0.82), 1.2] { jobs.append(RunConfig(chapter: 5, pace: p)) }
            DispatchQueue.concurrentPerform(iterations: jobs.count) { i in print(RunGame.simulate(jobs[i], limit: jobs[i].endless ? 100 : 240)) }; exit(0) }
        case "map": m.goMap(c)
        case "story": m.startChapter(); if args.integer(forKey: "page") > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { m.page = args.integer(forKey: "page"); m.readPage() } }
        case "outro": m.pages = chapters[c].outro; m.debugOutro(c, args.integer(forKey: "page"))
        case "run": m.startRun(RunConfig(chapter: c, endless: args.bool(forKey: "endless"), pace: 1, hat: m.p.hat, tutorial: args.bool(forKey: "tutorial"), seed: 7))
        case "builder": var d = PyramidDesign(); d.shape = PyramidDesign.Shape(rawValue: args.string(forKey: "shape") ?? "classic")!; let k = args.integer(forKey: "blocks"), all = PyramidDesign.slots(d.shape); d.blocks = all.prefix(k).map { [.sand, .lime, .sand, .blue, .sand, .gold, .red, .gold][Int($0.y) % 8] }; if args.bool(forKey: "decor") { d.decor = Set(PyramidDesign.Decor.allCases) }; m.openBuilder(d)
        case "custom": var d = PyramidDesign(); d.blocks = PyramidDesign.slots(.classic).map { [.sand, .blue, .gold, .red, .lime, .gold][Int($0.y)] }; m.startCustom(d)
        case let s: m.goTitle(); DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { m.screen = ["book": .book, "wardrobe": .wardrobe, "grownups": .grownups, "results": .results, "quiz": .quiz][s] ?? .title; if s == "results" { m.chapter = 5; m.p.finale = true; m.result = .init(stars: 3, coins: 214, total: 260, scrolls: 3, listens: 5) } }
        }
        if let dir = args.string(forKey: "shotdir"), let times = args.string(forKey: "shots") {
            for t in times.split(separator: ",").compactMap({ Double($0) }) { DispatchQueue.main.asyncAfter(deadline: .now() + t) { capture(m, "\(dir)/\(args.string(forKey: "name") ?? "s")_\(Int(t)).jpg") } }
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
    static let on = false, auto = false
    static func frame(_ dt: Double) {}
    static func start(_ m: AppModel) { m.goTitle() }
    #endif
}
#if DEBUG
extension AppModel { func debugOutro(_ c: Int, _ pg: Int) { chapter = c; pages = chapters[c].outro; outro = true; page = pg; let h = p.hat; present(.story, music: "story", { StoryStage(chapter: c, inside: c < 6, hat: h) }) { self.readPage() } } }
#endif
