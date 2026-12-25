import SwiftUI
import SceneKit

struct Progress: Codable {
    var stars = [Int](repeating: 0, count: 7), scrolls = [Set<Int>](repeating: [], count: 7), listens = [Int](repeating: 0, count: 7)
    var unlocked = 0, coins = 0, best = 0, hats: Set<Hat> = [.none], hat: Hat = .none, taught = false, finale = false
    var designs: [PyramidDesign] = [], draft = PyramidDesign()
    var narration = true, music = true, effects = true, pace = 1
    static let paces: [Float] = [0.82, 1, 1.2]
    static func load() -> Progress {
        var p = (UserDefaults.standard.data(forKey: "progress").flatMap { try? JSONDecoder().decode(Progress.self, from: $0) }) ?? Progress()
        while p.stars.count < chapters.count { p.stars.append(0); p.scrolls.append([]); p.listens.append(0) } // saves from before the way home
        if p.finale { p.unlocked = max(p.unlocked, 6) }; return p
    }
    func save() { if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: "progress") } }
}

enum Screen: Equatable { case title, map, story, run, quiz, results, builder, book, wardrobe, grownups }

final class AppModel: ObservableObject {
    @Published var screen: Screen = .title
    @Published var p = Progress.load() { didSet { p.save(); applySettings() } }
    @Published var veil = true
    @Published var hud = HUD()
    @Published var paused = false { didSet { renderer.paused = paused } }
    @Published var caught = false
    @Published var toast: String?
    @Published var factCard: Fact?
    // story
    @Published var pages: [Page] = []
    @Published var page = 0
    @Published var outro = false
    @Published var chapter = 0
    // builder
    @Published var paint: PyramidDesign.Block = .sand
    @Published var built = 0
    // last run
    @Published var result = RunResult()
    struct RunResult { var stars = 0, coins = 0, total = 0, scrolls = 0, listens = 0, meters = 0, best = false, endless = false, quizRight = false }

    let narrator = Narrator()
    let renderer = StageRenderer()
    private(set) var config = RunConfig(chapter: 0)
    private var toastID = 0
    var back: Screen = .title

    init() { applySettings() }
    private func applySettings() { narrator.enabled = p.narration; let s = Sound.shared; if s.musicOn != p.music { s.musicOn = p.music }; s.fxOn = p.effects }

    // MARK: stages
    /// Cover the screen, build a 3D stage in the background, then reveal it
    func present(_ s: Screen, music: String, _ make: @escaping () -> Stage, then: (() -> Void)? = nil) {
        narrator.stop(); withAnimation(.easeIn(duration: 0.25)) { veil = true }
        Sound.shared.music(music)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [self] in
            renderer.clear(); caught = false; paused = false; toast = nil; factCard = nil
            DispatchQueue.global(qos: .userInitiated).async { [self] in
                let st = make(); SCNTransaction.flush()
                DispatchQueue.main.async { [self] in
                    screen = s
                    renderer.show(st) { [self] in withAnimation(.easeOut(duration: 0.45)) { veil = false }; then?() }
                }
            }
        }
    }
    func goTitle() { let h = p.hat, d = p.designs.last; present(.title, music: "map") { StoryStage(chapter: 2, inside: false, hat: h, title: true) }; _ = d }
    func goMap(_ sel: Int? = nil) {
        if let sel { chapter = sel }; chapter = min(chapter, p.unlocked); let c = chapter, u = p.unlocked, h = p.hat
        present(.map, music: "map") { MapStage(selected: c, unlocked: u, hat: h) }
    }
    func travel(to i: Int) { guard (0...swiss.id).contains(i) else { return }; chapter = i; (renderer.stage as? MapStage)?.target = i; Sound.shared.play("page") }

    // MARK: story
    func startChapter() { if chapter == swiss.id { tell(swiss.intro, outro: false); return }; tell(chapters[chapter].intro, outro: false) }
    private func tell(_ pg: [Page], outro o: Bool) {
        let c = chapter, h = p.hat; pages = pg; page = 0; outro = o
        present(.story, music: "story", { StoryStage(chapter: min(c, 6), inside: o && c < 6, hat: h) }) { [self] in readPage() }
    }
    func readPage() {
        guard pages.indices.contains(page) else { return }; let g = pages[page]
        if let s = renderer.stage as? StoryStage { s.shot = g.shot; s.speaker = g.who }
        if g.who == .mummy { Sound.shared.play("yawn", 0.5) } else if g.onRadio { Sound.shared.play("radio", 0.5) } else if g.shot == .cat { Sound.shared.play("meow", 0.4) }
        narrator.say(g.text, g.who)
    }
    func nextPage() { if page + 1 < pages.count { page += 1; Sound.shared.play("page"); readPage() } else { endStory() } }
    func prevPage() { if page > 0 { page -= 1; Sound.shared.play("page"); readPage() } }
    func endStory() { narrator.stop(); if chapter == swiss.id { goMap(swiss.id) } else if outro { screen = .quiz; narrator.say(chapters[chapter].quiz.ask, .narrator) } else { startRun(RunConfig(chapter: chapter, pace: Progress.paces[p.pace], hat: p.hat, tutorial: chapter == 0 && !p.taught, seed: 7)) } }

    // MARK: run
    func startEndless() { startRun(RunConfig(chapter: Int.random(in: 0...min(5, p.unlocked)), endless: true, pace: Progress.paces[p.pace], hat: p.hat, tutorial: !p.taught, seed: Int.random(in: 1...9999))) }
    func startCustom(_ d: PyramidDesign) { startRun(RunConfig(chapter: abs(d.id.hashValue) % (min(5, p.unlocked) + 1), endless: true, design: d, pace: Progress.paces[p.pace], hat: p.hat, tutorial: !p.taught, seed: Int.random(in: 1...9999))) }
    func startRun(_ c: RunConfig) {
        config = c; hud = HUD(); chapter = c.chapter
        present(.run, music: "run") { [weak self] in
            let g = RunGame(c); g.autopilot = Debug.auto
            g.emit = { e in DispatchQueue.main.async { self?.on(e) } }; return g
        }
    }
    func swipe(_ s: Swipe) { (renderer.stage as? RunGame)?.swipe(s) }
    private func on(_ e: RunGame.Event) {
        guard screen == .run else { return }
        switch e {
        case let .hud(h): if h != hud { hud = h }
        case let .sfx(n): Sound.shared.play(n); if n == "bump" { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() } else if n == "power" || n == "listen_ok" { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        case let .say(t, w): narrator.say(t, w)
        case let .toast(t): show(t)
        case let .scroll(k): let f = chapters[config.chapter].facts[k]; if !config.endless { p.scrolls[config.chapter].insert(k) }; withAnimation(.spring) { factCard = f }; narrator.say(f.short, .king); DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) { withAnimation { if self.factCard?.title == f.title { self.factCard = nil } } }
        case .inside: Sound.shared.music("inside"); show(config.design != nil ? "Inside your very own pyramid!" : "Into the pyramid!")
        case .caught: if config.endless { finish() } else { DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { [self] in if screen == .run { withAnimation(.spring) { caught = true } } }; narrator.say("Big mummy hug! Ready to try again?", .narrator) }
        case .finished: finish()
        }
    }
    func resumeRun() { caught = false; narrator.stop(); (renderer.stage as? RunGame)?.resume() }
    private func show(_ t: String) { toastID += 1; let id = toastID; withAnimation(.spring) { toast = t }; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { if id == self.toastID { withAnimation { self.toast = nil } } } }
    private func finish() {
        let total = max(1, (renderer.stage as? RunGame)?.level.coins ?? 1), c = config.chapter; p.taught = true
        result = RunResult(stars: 1 + (hud.scrolls >= 3 ? 1 : 0) + (hud.coins * 100 / total >= 60 ? 1 : 0), coins: hud.coins, total: total, scrolls: hud.scrolls, listens: hud.listens, meters: hud.meters, best: hud.meters > p.best, endless: config.endless)
        p.coins += hud.coins
        if config.endless { p.best = max(p.best, hud.meters); DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [self] in guard screen == .run else { return }; Sound.shared.play("win"); Sound.shared.music("map"); narrator.say("Mummy hug! You ran \(result.meters) metres!", .narrator); withAnimation(.spring) { screen = .results } } } else {
            p.stars[c] = max(p.stars[c], result.stars); p.listens[c] = max(p.listens[c], hud.listens); tell(chapters[c].outro, outro: true) }
    }
    func answered(_ right: Bool) { if right, !result.quizRight { result.quizRight = true; p.coins += 25 } }
    func afterQuiz() {
        p.unlocked = max(p.unlocked, min(swiss.id, chapter + 1)); if chapter == 5 { p.finale = true }
        (renderer.stage as? StoryStage)?.celebrate(); Sound.shared.play("win"); Sound.shared.music("map"); withAnimation(.spring) { screen = .results }; narrator.say(chapter == 6 ? "You made it home! What an adventure!" : chapter == 5 ? "You did it! The Sun Amulet is whole again! You are a true explorer!" : "You found the \(chapters[chapter].piece) piece! Well done, explorer!", .narrator)
    }
    func afterResults() {
        if result.endless { config.design != nil ? openBuilder(config.design) : goTitle() } else {
            let c = chapter; goMap(c); if c < swiss.id { DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [self] in if screen == .map, chapter == c { travel(to: c + 1) } } } }
    }

    // MARK: builder
    var builder: BuilderStage? { renderer.stage as? BuilderStage }
    func openBuilder(_ d: PyramidDesign? = nil) {
        if let d { p.draft = d }; let design = p.draft, h = p.hat; built = design.blocks.count
        present(.builder, music: "map") { let s = BuilderStage(design, hat: h); s.onLand = { Sound.shared.play("stone", 0.6) }; return s }
    }
    func addBlock() {
        guard let b = builder else { return }
        if b.add(paint) { Sound.shared.play("launch", 0.35); UIImpactFeedbackGenerator(style: .light).impactOccurred(); built = b.design.blocks.count
            if b.design.finished { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [self] in Sound.shared.play("win"); narrator.say("Wow! Your pyramid is finished! Do you want to run inside?", .king) }; saveDesign() } }
    }
    func saveDesign() {
        guard let b = builder else { return }; p.draft = b.design
        if b.design.finished { if let i = p.designs.firstIndex(where: { $0.id == b.design.id }) { p.designs[i] = b.design } else { p.designs.append(b.design); if p.designs.count > 12 { p.designs.removeFirst() } } }
    }
    func newDesign(_ s: PyramidDesign.Shape) { var d = PyramidDesign(); d.shape = s; d.name = "Pyramid \(p.designs.count + 1)"; p.draft = d; built = 0; builder?.load(d); Sound.shared.play("page") }

    func buy(_ h: Hat) {
        if p.hats.contains(h) { p.hat = h; Sound.shared.play("tap") } else if p.coins >= h.cost { p.coins -= h.cost; p.hats.insert(h); p.hat = h; Sound.shared.play("power"); narrator.say("You look amazing!", .mum) } else { Sound.shared.play("wrong"); narrator.say("Collect more golden scarabs first!", .narrator); return }
        (renderer.stage as? StoryStage)?.noar.wear(p.hat)
    }
}

/// Drives whichever stage is on screen
final class StageRenderer: NSObject, SCNSceneRendererDelegate {
    weak var view: SCNView?
    private(set) var stage: Stage?
    private var last: TimeInterval = 0, ready: (() -> Void)?, frames = 0
    var paused = false { didSet { stage?.scene.isPaused = paused } }
    func clear() { view?.isPlaying = false; stage = nil; view?.scene = nil }
    func show(_ s: Stage, _ done: @escaping () -> Void) {
        guard let v = view else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.show(s, done) }; return }
        v.prepare([s.scene]) { _ in DispatchQueue.main.async { [self] in last = 0; frames = 0; ready = done; stage = s; v.scene = s.scene; v.pointOfView = s.camera; v.isPlaying = true; v.rendersContinuously = true } }
    }
    func renderer(_ r: SCNSceneRenderer, updateAtTime t: TimeInterval) {
        let dt = last == 0 ? 1 / 60 : max(0, t - last); last = t; Debug.frame(dt) // SceneKit time can step back; a negative step would fling joints apart
        if frames < 4 { frames += 1; stage?.update(0.001); if frames == 4, let d = ready { ready = nil; DispatchQueue.main.async(execute: d) }; return }
        if !paused { stage?.update(Float(dt)) }
    }
}

struct StageView: UIViewRepresentable {
    let renderer: StageRenderer
    func makeUIView(context: Context) -> SCNView {
        let v = SCNView(); v.backgroundColor = hex(0x2b1b12).ui; v.antialiasingMode = .multisampling4X; v.preferredFramesPerSecond = 60; v.delegate = renderer; v.isUserInteractionEnabled = false; v.isJitteringEnabled = false
        renderer.view = v; return v
    }
    func updateUIView(_ v: SCNView, context: Context) {}
}
