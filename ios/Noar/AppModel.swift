import SwiftUI
import SceneKit

struct Progress: Codable {
    var stars = [Int](repeating: 0, count: 7), scrolls = [Set<Int>](repeating: [], count: 7), listens = [Int](repeating: 0, count: 7)
    var unlocked = 0, coins = 0, best = 0, hats: Set<Hat> = [.none], hat: Hat = .none, taught = false, finale = false
    var designs: [PyramidDesign] = [], draft = PyramidDesign()
    var narration = true, music = true, effects = true, pace = 1
    var fit: Fit? // from the wardrobe; optional so that older saves still open
    var outfit: Fit { get { fit ?? Fit() } set { fit = newValue } }
    var map: Int?, ride: Ride?, rides: Set<Ride>?, bests: [Int]?, turned: Bool? // the free run
    var place: Int { map ?? 0 }
    var wheels: Ride { ride ?? .foot }
    func owns(_ r: Ride) -> Bool { r == .foot || rides?.contains(r) == true }
    func best(on k: Int) -> Int { bests.flatMap { $0.indices.contains(k) ? $0[k] : nil } ?? 0 }
    var spots: Set<String>? // places he has driven to
    var words: String? // written on his shirt; NOAR until he changes it
    var writing: String { let w = (words ?? "").trimmingCharacters(in: .whitespacesAndNewlines); return w.isEmpty ? "NOAR" : w }
    static let paces: [Float] = [0.82, 1, 1.2]
    static func load() -> Progress {
        var p = (UserDefaults.standard.data(forKey: "progress").flatMap { try? JSONDecoder().decode(Progress.self, from: $0) }) ?? Progress()
        while p.stars.count < chapters.count { p.stars.append(0); p.scrolls.append([]); p.listens.append(0) } // saves from before the way home
        if let s = p.spots { p.spots = s.filter { k in OpenRoad.goals.contains { $0.key == k } } } // places that are no longer in the game
        if p.finale { p.unlocked = max(p.unlocked, 6) }; return p
    }
    func save() { if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: "progress") } }
}

enum Screen: Equatable { case title, map, setup, story, run, quiz, results, builder, book, wardrobe, grownups, visit, tree }

final class AppModel: ObservableObject {
    @Published var screen: Screen = .title { didSet { Quality.shared.action = [.run, .visit].contains(screen) } }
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
    // the visit to Gurrakoc
    @Published var visit = VisitHUD()
    let dash = Dash()
    @Published var aside: Line?
    private(set) var visitFromStory = false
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
    private func applySettings() { Noar.fit = p.outfit; Logo.write(p.writing); narrator.enabled = p.narration; let s = Sound.shared; if s.musicOn != p.music { s.musicOn = p.music }; s.fxOn = p.effects }

    // MARK: stages
    /// Cover the screen, build a 3D stage in the background, then reveal it
    func present(_ s: Screen, music: String, _ make: @escaping () -> Stage, then: (() -> Void)? = nil) {
        narrator.stop(); withAnimation(.easeIn(duration: 0.25)) { veil = true }
        Sound.shared.music(music)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [self] in
            renderer.clear(); caught = false; paused = false; toast = nil; aside = nil; factCard = nil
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
    func endStory() { narrator.stop(); if chapter == swiss.id { goMap(swiss.id) } else if outro { screen = .quiz; narrator.say(chapters[chapter].quiz.ask, .narrator) } else { startRun(RunConfig(chapter: chapter, pace: Progress.paces[p.pace], hat: p.hat, tutorial: chapter == 0 && !p.taught, seed: 7, teachTurn: p.turned != true)) } }

    // MARK: run
    func startEndless() { startRun(RunConfig(chapter: p.place, endless: true, pace: Progress.paces[p.pace], hat: p.hat, tutorial: !p.taught, seed: Int.random(in: 1...9999), ride: p.wheels, teachTurn: p.turned != true)) }
    func startCustom(_ d: PyramidDesign) { startRun(RunConfig(chapter: abs(d.id.hashValue) % (min(5, p.unlocked) + 1), endless: true, design: d, pace: Progress.paces[p.pace], hat: p.hat, tutorial: !p.taught, seed: Int.random(in: 1...9999), ride: p.wheels, teachTurn: p.turned != true)) }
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
        case .turned: if p.turned != true { p.turned = true }
        case .finished: finish()
        }
    }
    func resumeRun() { caught = false; narrator.stop(); (renderer.stage as? RunGame)?.resume() }
    private func show(_ t: String) { toastID += 1; let id = toastID; withAnimation(.spring) { toast = t }; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { if id == self.toastID { withAnimation { self.toast = nil } } } }
    private func finish() {
        let total = max(1, (renderer.stage as? RunGame)?.level.coins ?? 1), c = config.chapter; p.taught = true
        result = RunResult(stars: 1 + (hud.scrolls >= 3 ? 1 : 0) + (hud.coins * 100 / total >= 60 ? 1 : 0), coins: hud.coins, total: total, scrolls: hud.scrolls, listens: hud.listens, meters: hud.meters, best: hud.meters > (config.design == nil ? p.best(on: c) : p.best), endless: config.endless)
        p.coins += hud.coins
        if config.endless { p.best = max(p.best, hud.meters); if config.design == nil { var b = p.bests ?? Array(repeating: 0, count: 7); b[c] = max(b[c], hud.meters); p.bests = b }; DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [self] in guard screen == .run else { return }; Sound.shared.play("win"); Sound.shared.music("map"); narrator.say("Mummy hug! You ran \(result.meters.nice) metres!", .narrator); withAnimation(.spring) { screen = .results } } } else {
            p.stars[c] = max(p.stars[c], result.stars); p.listens[c] = max(p.listens[c], hud.listens); tell(chapters[c].outro, outro: true) }
    }
    func answered(_ right: Bool) { if right, !result.quizRight { result.quizRight = true; p.coins += 25 } }
    func afterQuiz() {
        p.unlocked = max(p.unlocked, min(swiss.id, chapter + 1)); if chapter == 5 { p.finale = true }
        (renderer.stage as? StoryStage)?.celebrate(); Sound.shared.play("win"); Sound.shared.music("map"); withAnimation(.spring) { screen = .results }; narrator.say(chapter == 6 ? "You made it home! What an adventure!" : chapter == 5 ? "You did it! The Sun Amulet is whole again! You are a true explorer!" : "You found the \(chapters[chapter].piece) piece! Well done, explorer!", .narrator)
    }
    func afterResults() {
        if result.endless { config.design != nil ? openBuilder(config.design) : { goTitle(); screen = .setup }() } else {
            let c = chapter; if c == 6 { startVisit(story: true); return }; goMap(c); if c < swiss.id { DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [self] in if screen == .map, chapter == c { travel(to: c + 1) } } } }
    }

    // MARK: the visit
    var visitStage: VisitStage? { renderer.stage as? VisitStage }
    func startVisit(story: Bool = false) {
        visitFromStory = story; visit = VisitHUD(); let h = p.hat
        present(.visit, music: "map") { [weak self] in let s = VisitStage(hat: h); s.autopilot = Debug.auto; s.emit = { e in DispatchQueue.main.async { self?.on(e) } }; return s }
    }
    private func on(_ e: VisitStage.Event) {
        guard screen == .visit || veil else { return }
        switch e {
        case let .talk(v, f): aside = nil; visit.babi = false; visit.with = v; visit.lines = v == .marta && visit.met.isEmpty ? Gurrakoc.welcome : Gurrakoc.talk(v, flowers: f); visit.line = 0; if v == .lulja { Sound.shared.play("meow", 0.3) }; readLine()
        case .garden: aside = nil; visit.with = .dad; visit.lines = Gurrakoc.garden; visit.line = 0; visit.babi = true; readLine()
        case let .list(l): withAnimation(.spring) { visit.list = l }
        case let .hand(h): visit.hand = h
        case let .ride(on): visit.near = nil; withAnimation(.spring) { visit.ride = on }
        case let .motor(v): Sound.shared.motor(v)
        case let .dash(f): dash.f = f
        case let .way(g): visit.way = g
        case let .arrived(g): var s = p.spots ?? []; let new = s.insert(g.key).inserted; p.spots = s; show(new ? "\(g.icon) \(g.name)! ⭐️ \(s.count)/\(OpenRoad.goals.count)" : "\(g.icon) \(g.name)!")
        case let .bounce(on): withAnimation(.spring) { visit.bounce = on }
        case let .bed(b): visit.bed = b
            if let b, !visit.told.contains(b) { visit.told.insert(b); switch b { case let .fruit(f): narrator.say("\(f.many.capitalized)! \(f.fact)", .sokol); case .own: narrator.say(Gurrakoc.ownBed, .sokol) } }
        case .reward: // the prize for a full basket
            visit.taught = true
            p.coins += 50; p.hats.insert(.prize); p.hat = .prize; p.outfit.cap = .none; visitStage?.send(.reward(p.outfit, .prize)); Sound.shared.play("win"); narrator.say("You are a real gardener now, Noar! This hat is for you.", .dad); withAnimation(.spring) { visit.reward = true }
            if Debug.auto { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.visit.reward = false } }
        case let .near(v): visit.near = v
        case let .met(s): if s.count > visit.met.count, s.count > 1 { p.coins += 10; Sound.shared.play("listen_ok") }; visit.met = s
        case let .metres(d): visit.metres = d
        case let .coins(k): p.coins += k
        case let .flowers(k): visit.flowers = k; p.coins += 5
        case let .toast(t): if t.contains("+10") { p.coins += 10 }; show(t)
        case let .say(t, w): let l = Line(w, t); withAnimation(.spring) { aside = l }; narrator.say(t, w); DispatchQueue.main.asyncAfter(deadline: .now() + 6) { if self.aside?.text == t { withAnimation { self.aside = nil } } }
        case let .sfx(n): Sound.shared.play(n); if n == "bump", visit.ride { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
        case let .rope(r): visit.rope = r
        case .won: wonMatch()
        }
    }
    func readLine() {
        guard visit.lines.indices.contains(visit.line) else { return }; let l = visit.lines[visit.line]; if visit.with == .marta, visit.met.isEmpty { if l.text.hasPrefix("We have chickens") { Sound.shared.play("cluck", 0.7) } else if l.text.hasPrefix("We have two dogs") { Sound.shared.play("bark", 0.6) } }; visitStage?.send(.speaker(l.who)); if l.flag, visit.game { visitStage?.send(.crown); Sound.shared.play("win"); p.coins += 100 } else if l.flag, let w = visit.with { visitStage?.send(.flag(w)); Sound.shared.play("swish", 0.6) }; if l.ink { visitStage?.send(.tattoos); Sound.shared.play("win") }; narrator.say(l.text, l.who)
        if Debug.auto { let k = visit.line, w = visit.with, ph = visit.photo, t0 = visit.lines.first?.text; DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [self] in if screen == .visit, visit.line == k, visit.with == w, visit.photo == ph, visit.lines.first?.text == t0, !visit.lines.isEmpty { nextLine() } } }
    }
    func nextLine() {
        guard !visit.lines.isEmpty else { return }
        if visit.line + 1 < visit.lines.count { visit.line += 1; Sound.shared.play("page"); readLine(); return }
        narrator.stop(); let v = visit.with; visit.lines = []; visit.line = 0
        if visit.photo { snap() } else if visit.game { if visit.won { visit.card = true; Sound.shared.play("win") } else { visit.pulling = true; visitStage?.send(.go); Sound.shared.play("launch") } } else { visitStage?.send(.endTalk); if v == .beni { playMatch() } }
    }

    // MARK: tug of war, Malsija against Bibaj
    /// Straight from the title screen
    func startMatch() {
        visitFromStory = false; visit = VisitHUD(); visit.game = true; visit.solo = true; let h = p.hat
        present(.visit, music: "run") { [weak self] in let s = VisitStage(hat: h); s.autopilot = Debug.auto; s.emit = { e in DispatchQueue.main.async { self?.on(e) } }; s.send(.tug); return s } then: { [weak self] in guard let self, screen == .visit else { return }; introduce(0) }
    }
    /// Presents both teams, one player after the other
    func introduce(_ i: Int) {
        guard screen == .visit, visit.game, !visit.pulling, !visit.won else { return }
        guard Gurrakoc.intro.indices.contains(i) else { visit.intro = nil; narrator.stop(); curtain { [self] in visitStage?.send(.ropes) } then: { [self] in visit.lines = Gurrakoc.ready; visit.line = 0; readLine() }; return }
        visit.intro = i; var wait = 2.3
        switch Gurrakoc.intro[i] {
        case let .team(home): visitStage?.send(.present(nil, home)); Sound.shared.play("win"); narrator.say(home ? "And now, familja Malsija!" : "Welcome, familja Bibaj!", .narrator); wait = 3
        case let .player(v): visitStage?.send(.present(v, TugOfWar.malsija.contains(v))); Sound.shared.play("swish", 0.5); narrator.say(v.name + "! " + Gurrakoc.nick(v) + "!", .narrator); if v == .noar { Sound.shared.play("win"); wait = 3.4 }
        }
        let turn = visit.turn + 1; visit.turn = turn
        DispatchQueue.main.asyncAfter(deadline: .now() + (Debug.auto ? 1.1 : wait)) { [self] in if visit.intro == i, visit.turn == turn { introduce(i + 1) } }
    }
    func playMatch(again: Bool = false) {
        let free = visit.free, solo = visit.solo
        curtain { [self] in Sound.shared.music("run"); var v = VisitHUD(); v.met = visit.met; v.flowers = visit.flowers; v.free = free; v.solo = solo; v.game = true; visit = v; visitStage?.send(.tug); if again { visitStage?.send(.ropes) } } then: { [self] in if again { visit.lines = Gurrakoc.ready; readLine() } else { introduce(0) } }
    }
    func pull() { guard visit.pulling else { return }; visitStage?.send(.pull); Sound.shared.play("jump", 0.35); UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    private func wonMatch() {
        visit.pulling = false; visit.won = true; Sound.shared.play("win"); show("Familja Malsija wins!")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [self] in guard screen == .visit, visit.game, visit.won else { return }
            curtain { [self] in visitStage?.send(.crowning) } then: { [self] in visit.lines = Gurrakoc.won; visit.line = 0; readLine() } }
    }
    func afterMatch() { // on to the photo, or back to wandering
        if visit.solo { leaveVisit() } else if visit.free { curtain { [self] in Sound.shared.music("map"); visit.game = false; visit.card = false; visit.won = false; visitStage?.send(.look) } then: {} } else { gather() }
    }
    private func curtain(_ change: @escaping () -> Void, then: @escaping () -> Void) {
        withAnimation(.easeIn(duration: 0.3)) { veil = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [self] in guard screen == .visit else { return }; change() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [self] in guard screen == .visit else { return }; withAnimation(.easeOut(duration: 0.5)) { veil = false }; then() }
    }
    /// Everybody walks back to the Malsija house for the photo
    private func gather() {
        withAnimation(.easeIn(duration: 0.3)) { veil = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in guard screen == .visit else { return }; Sound.shared.music("map"); visit.game = false; visit.card = false; visit.photo = true; visit.near = nil; visit.with = nil; visitStage?.send(.photo) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { [self] in guard screen == .visit else { return }; withAnimation(.easeOut(duration: 0.5)) { veil = false }; visit.lines = Gurrakoc.photo; visit.line = 0; readLine() }
    }
    private func snap() {
        Sound.shared.play("tap"); withAnimation(.easeOut(duration: 0.08)) { visit.flash = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [self] in withAnimation(.easeOut(duration: 0.9)) { visit.flash = false; visit.done = true }; Sound.shared.play("win"); p.coins += 50 }
    }
    func lookAround() { visit.done = false; visit.photo = false; visit.free = true; visitStage?.send(.look) }
    func leaveVisit() { Sound.shared.motor(nil)
        guard visitFromStory else { goTitle(); return }
        goMap(6); DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [self] in if screen == .map, chapter == 6 { travel(to: swiss.id) } }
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
        if h == .prize, !p.hats.contains(h) { Sound.shared.play("wrong"); narrator.say("Fill the basket in Grandfather Sokol's garden, and this hat is yours!", .narrator); return }
        if h != .none, p.hats.contains(h) || p.coins >= h.cost { p.outfit.cap = .none }
        if p.hats.contains(h) { p.hat = h; Sound.shared.play("tap") } else if p.coins >= h.cost { p.coins -= h.cost; p.hats.insert(h); p.hat = h; Sound.shared.play("power"); narrator.say("You look amazing!", .mum) } else { Sound.shared.play("wrong"); narrator.say("Collect more golden scarabs first!", .narrator); return }
        (renderer.stage as? StoryStage)?.dress(p.outfit, p.hat)
    }
    /// Choose something to ride, or buy it first
    func take(_ r: Ride) {
        if p.owns(r) { p.ride = r; Sound.shared.play("tap") } else if p.coins >= r.cost { p.coins -= r.cost; p.rides = (p.rides ?? []).union([r]); p.ride = r; Sound.shared.play("win"); narrator.say("A \(r.title.lowercased())! Let's ride!", .noar) } else { Sound.shared.play("wrong"); narrator.say("Collect \((r.cost - p.coins).nice) more golden scarabs first!", .narrator) }
    }
    /// Put something on from the wardrobe
    func wear(_ change: (inout Fit) -> Void) {
        var f = p.outfit; change(&f); if f.cap != .none { p.hat = .none }; p.outfit = f; Sound.shared.play("tap"); (renderer.stage as? StoryStage)?.dress(f, p.hat)
    }
}

/// Drives whichever stage is on screen
final class StageRenderer: NSObject, SCNSceneRendererDelegate {
    weak var view: SCNView?
    private(set) var stage: Stage?
    private var last: TimeInterval = 0, ready: (() -> Void)?, frames = 0
    var paused = false { didSet { stage?.scene.isPaused = paused; Quality.shared.still = paused } }
    func clear() { view?.isPlaying = false; stage = nil; view?.scene = nil }
    func show(_ s: Stage, _ done: @escaping () -> Void) {
        guard let v = view else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.show(s, done) }; return }
        v.prepare([s.scene]) { _ in DispatchQueue.main.async { [self] in last = 0; frames = 0; ready = done; stage = s; Quality.shared.apply(to: v, s); v.scene = s.scene; v.pointOfView = s.camera; v.isPlaying = true; v.rendersContinuously = true } }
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
        renderer.view = v; Quality.shared.changed = { [weak renderer] in Quality.shared.apply(to: renderer?.view, renderer?.stage) }; Quality.shared.changed(); return v
    }
    func updateUIView(_ v: SCNView, context: Context) {}
}
