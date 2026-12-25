import AVFoundation
import Combine

/// Reads the story aloud and reports which word is being spoken
final class Narrator: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var word: NSRange?
    @Published var speaking = false
    var enabled = true
    var onDone: (() -> Void)?
    private let synth = AVSpeechSynthesizer()
    private var voices: [String: AVSpeechSynthesisVoice] = [:]
    private var current: AVSpeechUtterance?

    override init() { super.init(); synth.delegate = self; synth.usesApplicationAudioSession = true; pick() }
    private func pick() {
        let bad = ["Albert", "Bad News", "Bahh", "Bells", "Boing", "Bubbles", "Cellos", "Good News", "Jester", "Organ", "Superstar", "Trinoids", "Whisper", "Wobble", "Zarvox", "Fred", "Junior", "Ralph", "Kathy", "Eddy", "Flo", "Grandma", "Grandpa", "Reed", "Rocko", "Sandy", "Shelley"]
        let all = AVSpeechSynthesisVoice.speechVoices().filter { v in v.language.hasPrefix("en") && !bad.contains { v.name.hasPrefix($0) } }
        func best(_ g: AVSpeechSynthesisVoiceGender, _ langs: [String], not: AVSpeechSynthesisVoice? = nil) -> AVSpeechSynthesisVoice? {
            all.filter { $0.gender == g && $0.identifier != not?.identifier }.max { a, b in
                func s(_ v: AVSpeechSynthesisVoice) -> Int { v.quality.rawValue * 10 + (langs.firstIndex(of: v.language).map { 5 - $0 } ?? 0) }; return s(a) < s(b) }
        }
        let f = best(.female, ["en-US", "en-GB"]), m = best(.male, ["en-GB", "en-US"]), fallback = AVSpeechSynthesisVoice(language: "en-US")
        voices["f"] = f ?? fallback; voices["f2"] = best(.female, ["en-GB", "en-IE", "en-AU"], not: f) ?? f ?? fallback; voices["m"] = m ?? fallback
    }
    func say(_ text: String, _ who: Voice, then: (() -> Void)? = nil) {
        stop(); onDone = then
        guard enabled else { return }
        let u = AVSpeechUtterance(string: text)
        let (v, pitch, rate): (String, Float, Float) = { switch who { case .narrator: ("f", 1.02, 0.45); case .noar: ("f", 1.42, 0.49); case .mum: ("f2", 1.08, 0.47); case .dad: ("m", 0.95, 0.47); case .king: ("m", 0.72, 0.44); case .mummy: ("m", 0.55, 0.38); case .kian: ("f2", 1.36, 0.49); case .marta: ("f2", 0.86, 0.43); case .sokol: ("m", 0.8, 0.42); case .astrit: ("m", 1.08, 0.48); case .beni: ("m", 1.0, 0.48); case .besnik: ("m", 0.86, 0.46); case .burim: ("m", 1.16, 0.49); case .gona: ("f", 1.12, 0.48); case .lona: ("f", 1.0, 0.47); case .lulja: ("f2", 1.2, 0.48); case .zef: ("m", 0.76, 0.42); case .ndreca, .kastriot: ("m", 0.88, 0.46); case .agron, .anton: ("m", 0.82, 0.46); case .bekim, .ferdinand: ("m", 1.06, 0.48); case .uka: ("m", 0.78, 0.43); case .blerim: ("m", 1.18, 0.49); case .teodor: ("m", 0.94, 0.45) } }()
        u.voice = voices[v]; u.pitchMultiplier = pitch; u.rate = rate; u.postUtteranceDelay = 0.1
        current = u; speaking = true; synth.speak(u)
    }
    func stop() { onDone = nil; current = nil; word = nil; speaking = false; if synth.isSpeaking { synth.stopSpeaking(at: .immediate) } }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, willSpeakRangeOfSpeechString r: NSRange, utterance u: AVSpeechUtterance) { DispatchQueue.main.async { if u === self.current { self.word = r } } }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { DispatchQueue.main.async { guard u === self.current else { return }; self.word = nil; self.speaking = false; self.current = nil; let d = self.onDone; self.onDone = nil; d?() } }
}

/// Music with cross-fades, and a small pool of players per effect
final class Sound {
    static let shared = Sound()
    var musicOn = true { didSet { musicOn ? (track.map { let t = $0; track = nil; music(t) }) : fadeOut() } }
    var fxOn = true
    private var track: String?, player: AVAudioPlayer?, pool: [String: [AVAudioPlayer]] = [:], coinStep = 0, lastCoin = Date.distantPast
    private let q = DispatchQueue(label: "sfx")
    private init() { try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers]); try? AVAudioSession.sharedInstance().setActive(true) }
    private func url(_ n: String) -> URL? { Bundle.main.url(forResource: n, withExtension: "caf") }
    private func fadeOut() { let p = player; player = nil; p?.setVolume(0, fadeDuration: 0.8); DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { p?.stop() } }
    func music(_ n: String) {
        guard n != track else { return }; track = n; fadeOut(); guard musicOn, let u = url("music_" + n), let p = try? AVAudioPlayer(contentsOf: u) else { return }
        p.numberOfLoops = -1; p.volume = 0; p.prepareToPlay(); p.play(); p.setVolume(n == "story" ? 0.3 : 0.42, fadeDuration: 1); player = p
    }
    /// Lower the music while someone is talking
    func duck(_ on: Bool) { player?.setVolume(on ? 0.12 : (track == "story" ? 0.3 : 0.42), fadeDuration: 0.3) }
    /// The engine of the car: it hums higher the faster he drives. Nil switches it off.
    private var engine: AVAudioPlayer?
    func motor(_ v: Float?) {
        q.async { [self] in
            guard fxOn, let v else { engine?.stop(); return }
            if engine == nil, let u = url("engine"), let p = try? AVAudioPlayer(contentsOf: u) { p.enableRate = true; p.numberOfLoops = -1; engine = p }
            engine?.rate = 0.75 + min(abs(v), 11) * 0.085; engine?.volume = 0.13 + min(abs(v), 11) * 0.012; if engine?.isPlaying == false { engine?.currentTime = 0; engine?.play() }
        }
    }
    func play(_ n: String, _ vol: Float = 0.8) {
        guard fxOn else { return }
        q.async { [self] in
            var ps = pool[n] ?? []; var rate: Float = 1
            if n == "coin" { let now = Date(); coinStep = now.timeIntervalSince(lastCoin) < 0.6 ? min(coinStep + 1, 12) : 0; lastCoin = now; rate = pow(2, Float([0, 0, 2, 2, 4, 4, 5, 7, 7, 9, 9, 11, 12][coinStep]) / 12) }
            let p: AVAudioPlayer
            if let f = ps.first(where: { !$0.isPlaying }) { p = f } else if ps.count < 5, let u = url(n), let f = try? AVAudioPlayer(contentsOf: u) { f.enableRate = true; p = f; ps.append(f); pool[n] = ps } else { return }
            p.volume = n == "coin" ? vol * 0.5 : vol; p.rate = rate; p.currentTime = 0; p.play()
        }
    }
}
