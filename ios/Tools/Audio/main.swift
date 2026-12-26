// Synthesises the whole soundtrack and every sound effect. No samples, no licences.
import Foundation
let out = CommandLine.arguments[1]
let SR = 44100.0
var seed: UInt64 = 42
func rnd() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) * 2 - 1 }
struct Buf {
    var l: [Double], r: [Double]
    init(_ sec: Double) { l = .init(repeating: 0, count: Int(sec * SR)); r = l }
    mutating func mix(_ s: [Double], at t: Double, _ g: Double, pan: Double = 0, wrap: Bool = true) {
        let o = Int(t * SR), n = l.count, a = g * (1 - max(0, pan)), b = g * (1 + min(0, pan))
        for i in s.indices { var k = o + i; if k >= n { if wrap { k %= n } else { break } }; l[k] += s[i] * a; r[k] += s[i] * b }
    }
    mutating func reverb(_ wet: Double, loop: Bool) {
        for ch in 0..<2 {
            let x = ch == 0 ? l : r, n = x.count; var y = [Double](repeating: 0, count: n)
            for (d, fb) in [(1557, 0.78), (1617, 0.77), (1491, 0.79), (1422, 0.8), (1277, 0.81), (1933, 0.76)] {
                let D = d + ch * 23; var b = [Double](repeating: 0, count: D), p = 0, lp = 0.0
                for pass in 0..<(loop ? 2 : 1) { for i in 0..<n { let o = b[p]; lp = o * 0.62 + lp * 0.38; b[p] = x[i] + lp * fb; p = (p + 1) % D; if pass == (loop ? 1 : 0) { y[i] += o / 6 } } }
            }
            for d in [556, 341] { var b = [Double](repeating: 0, count: d), p = 0; for i in 0..<n { let o = b[p], v = y[i]; y[i] = o - v * 0.5; b[p] = v + o * 0.5; p = (p + 1) % d } }
            if ch == 0 { for i in 0..<n { l[i] = x[i] + y[i] * wet } } else { for i in 0..<n { r[i] = x[i] + y[i] * wet } }
        }
    }
    func save(_ name: String, peak: Double = 0.85, fade: Bool = true) {
        let m = max(l.map(abs).max()!, r.map(abs).max()!, 1e-6), n = l.count
        var d = Data()
        func u32(_ v: Int) { withUnsafeBytes(of: UInt32(v)) { d.append(contentsOf: $0) } }; func u16(_ v: Int) { withUnsafeBytes(of: UInt16(v)) { d.append(contentsOf: $0) } }
        d.append(Data("RIFF".utf8)); u32(36 + n * 4); d.append(Data("WAVEfmt ".utf8)); u32(16); u16(1); u16(2); u32(44100); u32(176400); u16(4); u16(16); d.append(Data("data".utf8)); u32(n * 4)
        for i in 0..<n { let f = fade ? min(1, Double(n - i) / 400) : 1.0; for v in [l[i], r[i]] { let s = tanh(v / m * 1.25) / tanh(1.25) * peak * f; withUnsafeBytes(of: Int16(s * 32767)) { d.append(contentsOf: $0) } } }
        try! d.write(to: URL(fileURLWithPath: "\(out)/\(name).wav")); print(name)
    }
}
func hz(_ m: Double) -> Double { 440 * pow(2, (m - 69) / 12) }
func env(_ t: Double, _ a: Double, _ d: Double) -> Double { t < a ? t / a : exp(-(t - a) / d) }
func gen(_ sec: Double, _ f: (Double) -> Double) -> [Double] { (0..<Int(sec * SR)).map { f(Double($0) / SR) } }
/// Karplus-Strong plucked string: our oud
func pluck(_ m: Double, _ sec: Double = 1.6, bright: Double = 0.5) -> [Double] {
    let p = SR / hz(m), n = Int(p), fr = p - Double(n); var b = (0..<n + 1).map { _ in rnd() }
    for _ in 0..<Int(3 - bright * 2) { for i in 1..<b.count { b[i] = (b[i] + b[i - 1]) / 2 } }
    var o = [Double](), i = 0, prev = 0.0
    for k in 0..<Int(sec * SR) { let a = b[i], c = b[(i + 1) % b.count], v = (a * (1 - fr * 0.5) + c * fr * 0.5); let w = (v + prev) * 0.4985; prev = v; b[i] = w; o.append(v * min(1, Double(k) / 40) * min(1, (sec - Double(k) / SR) * 8)); i = (i + 1) % n }
    return o
}
/// Breathy flute (nay)
func nay(_ m: Double, _ sec: Double, slide: Double = 0) -> [Double] {
    var ph = 0.0, lp = 0.0
    return gen(sec) { t in
        let vib = sin(t * 33) * 0.09 * min(1, t * 2.2); ph += hz(m + vib + slide * exp(-t * 14)) / SR
        lp += (rnd() - lp) * 0.22; let a = min(1, t / 0.07) * min(1, max(0, (sec - t) / 0.14))
        return (sin(ph * 2 * .pi) + 0.28 * sin(ph * 4 * .pi) + 0.1 * sin(ph * 6 * .pi) + lp * 0.3) * a * 0.5 }
}
func pad(_ m: Double, _ sec: Double) -> [Double] { var lp = 0.0; return gen(sec) { t in var s = 0.0; for d in [-0.07, 0, 0.06] { let x = t * hz(m + d); s += (x - floor(x)) * 2 - 1 }; lp += (s / 3 - lp) * 0.045; return lp * min(1, t / 0.9) * min(1, (sec - t) / 0.9) } }
func dum(_ g: Double = 1) -> [Double] { var p = 0.0; return gen(0.45) { t in p += (62 + 75 * exp(-t * 38)) / SR; return (sin(p * 2 * .pi) * exp(-t * 9) + rnd() * 0.12 * exp(-t * 140)) * g } }
func tek(_ f: Double = 1) -> [Double] { var h = 0.0, pr = 0.0; return gen(0.13) { t in let n = rnd(); h = 0.82 * (h + n - pr); pr = n; return (h * 0.6 + sin(t * 2 * .pi * 820 * f) * 0.45) * exp(-t * 46) } }
func shaker(_ g: Double = 1) -> [Double] { var pr = 0.0; return gen(0.08) { t in let n = rnd(), v = n - pr; pr = n; return v * 0.3 * g * min(1, t / 0.012) * exp(-t * 48) } }
func bell(_ m: Double, _ sec: Double = 1.4) -> [Double] { let f = hz(m); return gen(sec) { t in (sin(t * f * 2 * .pi) * exp(-t * 3.4) + 0.45 * sin(t * f * 2.76 * 2 * .pi) * exp(-t * 7) + 0.25 * sin(t * f * 5.4 * 2 * .pi) * exp(-t * 13)) * min(1, t / 0.003) } }
func bass(_ m: Double, _ sec: Double) -> [Double] { var p = 0.0; return gen(sec) { t in p += hz(m) / SR; return tanh(sin(p * 2 * .pi) * 1.7 + 0.3 * sin(p * 4 * .pi)) * env(t, 0.008, sec * 0.55) * min(1, (sec - t) * 30) } }
// Hijaz scale: the classic "desert adventure" colour
let H = [0.0, 1, 4, 5, 7, 8, 10]
func deg(_ d: Int, _ root: Double) -> Double { root + H[((d % 7) + 7) % 7] + 12 * floor(Double(d) / 7) }

func song(_ name: String, bpm: Double, bars: Int, root: Double, mel: [[(Double, Int, Double)]], chords: [Int], drums: Int, lead: String, arp: Bool, bassOn: Bool, wet: Double) {
    let b = 60 / bpm, total = Double(bars) * 4 * b; var s = Buf(total)
    for bar in 0..<bars {
        let t0 = Double(bar) * 4 * b, ch = chords[bar % chords.count]
        for (i, k) in [0, 2, 4].enumerated() { s.mix(pad(deg(ch + k, root), 4 * b + 0.8), at: t0, 0.16, pan: Double(i - 1) * 0.5) }
        for (o, d, len) in mel[bar % mel.count] {
            let m = deg(d, root + 12), t = t0 + o * b
            let q = bar >= bars / 2 && lead == "both"
            if lead == "nay" || q { s.mix(nay(m, len * b * 0.96, slide: -0.6), at: t, 0.2, pan: 0.15) }
            if lead != "nay" { s.mix(pluck(m, max(0.5, len * b * 1.5), bright: 0.7), at: t, q ? 0.24 : 0.4, pan: -0.2); if len >= 1.5 { for z in 1..<Int(len * 4) { s.mix(pluck(m, 0.3, bright: 0.6), at: t + Double(z) * b / 4, 0.13, pan: -0.2) } } }
        }
        if arp { for k in 0..<8 { s.mix(pluck(deg(ch + [0, 2, 4, 7, 4, 2, 4, 2][k], root), 0.7, bright: 0.4), at: t0 + Double(k) * b / 2, 0.17, pan: 0.4 * sin(Double(k))) } }
        if bassOn { for (o, l) in [(0.0, 1.0), (1.5, 0.5), (2.5, 0.5), (3, 0.9)] { s.mix(bass(deg(ch, root - 24) + (o == 2.5 ? 7 : 0), l * b), at: t0 + o * b, 0.34) } }
        if drums > 0 { // maqsum rhythm: dum tek - tek dum - tek -
            for (o, k) in [(0.0, 0), (0.5, 1), (1.5, 1), (2, 0), (3, 1)] { s.mix(k == 0 ? dum() : tek(), at: t0 + o * b, k == 0 ? 0.62 : 0.3, pan: k == 0 ? 0 : 0.2) }
            if drums > 1 { for k in 0..<16 { s.mix(shaker(k % 4 == 2 ? 1.3 : 0.7), at: t0 + Double(k) * b / 4, 0.3, pan: -0.35) }; for o in [1.0, 2.75, 3.5, 3.75] { s.mix(tek(1.5), at: t0 + o * b, 0.13, pan: 0.45) }; if bar % 4 == 3 { for k in 0..<4 { s.mix(dum(0.8), at: t0 + (3 + Double(k) / 4) * b, 0.4) } } }
        }
    }
    s.reverb(wet, loop: true); s.save(name, peak: 0.7, fade: false)
}
song("music_story", bpm: 76, bars: 8, root: 50, mel: [[(0, 4, 1.5), (1.5, 5, 0.5), (2, 4, 2)], [(0, 3, 1), (1, 2, 1), (2, 1, 2)], [(0, 2, 1.5), (1.5, 3, 0.5), (2, 4, 1), (3, 2, 1)], [(0, 1, 1), (1, 0, 3)], [(0, 7, 1.5), (1.5, 6, 0.5), (2, 5, 1), (3, 4, 1)], [(0, 5, 1), (1, 4, 1), (2, 3, 2)], [(0, 4, 1), (1, 3, 1), (2, 2, 1), (3, 1, 1)], [(0, 0, 4)]], chords: [0, 1, 0, 1, 3, 1, 1, 0], drums: 0, lead: "nay", arp: true, bassOn: false, wet: 0.75)
song("music_map", bpm: 98, bars: 8, root: 50, mel: [[(0, 0, 0.5), (0.5, 2, 0.5), (1, 4, 1), (2, 5, 0.5), (2.5, 4, 0.5), (3, 2, 1)], [(0, 3, 0.5), (0.5, 2, 0.5), (1, 1, 1), (2, 2, 2)], [(0, 4, 1), (1, 7, 1), (2, 6, 0.5), (2.5, 5, 0.5), (3, 4, 1)], [(0, 5, 0.5), (0.5, 4, 0.5), (1, 3, 1), (2, 4, 2)]], chords: [0, 1, 3, 0], drums: 1, lead: "both", arp: true, bassOn: true, wet: 0.45)
song("music_run", bpm: 132, bars: 16, root: 52, mel: [[(0, 4, 0.5), (0.5, 4, 0.5), (1, 5, 0.5), (1.5, 4, 0.5), (2, 3, 0.5), (2.5, 2, 0.5), (3, 1, 1)], [(0, 2, 0.5), (0.5, 3, 0.5), (1, 4, 1), (2, 2, 1), (3, 0, 1)], [(0, 7, 0.5), (0.5, 6, 0.5), (1, 5, 0.5), (1.5, 4, 0.5), (2, 5, 1), (3, 4, 1)], [(0, 3, 0.5), (0.5, 2, 0.5), (1, 1, 0.5), (1.5, 2, 0.5), (2, 0, 2)]], chords: [0, 0, 3, 1, 0, 5, 1, 0], drums: 2, lead: "both", arp: true, bassOn: true, wet: 0.25)
song("music_inside", bpm: 122, bars: 16, root: 47, mel: [[(0, 0, 0.75), (0.75, 1, 0.75), (1.5, 0, 0.5), (2, 2, 1), (3, 1, 1)], [(0, 0, 0.5), (1, 4, 1), (2, 3, 0.5), (2.5, 2, 0.5), (3, 1, 1)], [(0, 2, 0.75), (0.75, 3, 0.75), (1.5, 2, 0.5), (2, 5, 1), (3, 4, 1)], [(0, 3, 0.5), (0.5, 1, 0.5), (1, 2, 1), (2, 0, 2)]], chords: [0, 1, 0, 1, 5, 1, 3, 0], drums: 2, lead: "both", arp: false, bassOn: true, wet: 0.6)

func sfx(_ name: String, _ sec: Double, wet: Double = 0.18, peak: Double = 0.8, _ f: (inout Buf) -> Void) { var b = Buf(sec); f(&b); if wet > 0 { b.reverb(wet, loop: false) }; b.save(name, peak: peak) }
func noiseSweep(_ sec: Double, _ a: Double, _ z: Double, _ shape: @escaping (Double) -> Double) -> [Double] { var lp = 0.0, bp = 0.0; return gen(sec) { t in let u = t / sec, f = a * pow(z / a, u), g = 2 * sin(.pi * min(f, 9000) / SR); lp += g * bp; let hp = rnd() - lp - 0.5 * bp; bp += g * hp; return bp * shape(u) } }
sfx("coin", 0.5, peak: 0.5) { b in b.mix(bell(88, 0.4), at: 0, 0.5, wrap: false); b.mix(bell(93, 0.42), at: 0.055, 0.6, wrap: false) }
sfx("jump", 0.45, peak: 0.55) { b in b.mix(noiseSweep(0.35, 500, 3200) { sin(.pi * $0) }, at: 0, 0.4, wrap: false); var p = 0.0; b.mix(gen(0.26) { t in p += (300 + 1500 * t) / SR; return sin(p * 2 * .pi) * sin(.pi * t / 0.26) }, at: 0, 0.35, wrap: false) }
sfx("slide", 0.6, peak: 0.5) { b in b.mix(noiseSweep(0.55, 2600, 600) { sin(.pi * pow($0, 0.6)) }, at: 0, 0.6, wrap: false) }
sfx("swish", 0.28, peak: 0.32) { b in b.mix(noiseSweep(0.22, 1200, 2600) { sin(.pi * $0) }, at: 0, 0.5, wrap: false) }
sfx("bump", 0.6, peak: 0.8) { b in b.mix(dum(1.2), at: 0, 1, wrap: false); b.mix(noiseSweep(0.18, 900, 200) { 1 - $0 }, at: 0, 0.5, wrap: false); var p = 0.0; b.mix(gen(0.35) { t in p += (420 - 700 * t + 50 * sin(t * 70)) / SR; return sin(p * 2 * .pi) * exp(-t * 7) }, at: 0.06, 0.4, wrap: false) }
sfx("smash", 0.8, peak: 0.75) { b in b.mix(noiseSweep(0.3, 5000, 900) { pow(1 - $0, 2) }, at: 0, 0.9, wrap: false); for i in 0..<9 { b.mix(bell(78 + rnd() * 14, 0.14), at: 0.02 + Double(i) * 0.035, 0.2, pan: rnd(), wrap: false) }; b.mix(dum(), at: 0, 0.6, wrap: false) }
sfx("power", 1.1, wet: 0.4) { b in for (i, d) in [0, 2, 4, 7, 9, 11].enumerated() { b.mix(bell(deg(d, 74), 0.7), at: Double(i) * 0.065, 0.4, pan: Double(i) * 0.2 - 0.5, wrap: false) } }
sfx("scroll", 1.3, wet: 0.5) { b in b.mix(noiseSweep(0.4, 1500, 5000) { sin(.pi * $0) }, at: 0, 0.2, wrap: false); for (i, m) in [74.0, 78, 81, 86].enumerated() { b.mix(pluck(m, 0.9, bright: 0.9), at: 0.05 + Double(i) * 0.09, 0.6, wrap: false); b.mix(bell(m + 12, 0.8), at: 0.05 + Double(i) * 0.09, 0.2, wrap: false) } }
sfx("listen_ok", 1.0, wet: 0.35) { b in for (i, m) in [76.0, 80, 83, 88].enumerated() { b.mix(bell(m, 0.7), at: Double(i) * 0.075, 0.5, wrap: false) } }
sfx("radio", 0.35, wet: 0, peak: 0.4) { b in b.mix(noiseSweep(0.1, 3000, 3000) { 1 - $0 }, at: 0, 0.3, wrap: false); b.mix(gen(0.09) { sin($0 * 2 * .pi * 1250) * min(1, (0.09 - $0) * 80) }, at: 0.05, 0.35, wrap: false); b.mix(gen(0.12) { sin($0 * 2 * .pi * 1700) * min(1, (0.12 - $0) * 80) }, at: 0.16, 0.35, wrap: false) }
sfx("groan", 1.1, wet: 0.5, peak: 0.55) { b in var p = 0.0, lp = 0.0; b.mix(gen(1) { t in p += (118 - 32 * t + 6 * sin(t * 26)) / SR; let x = p - floor(p); lp += ((x * 2 - 1) - lp) * (0.05 + 0.1 * sin(.pi * t)); return lp * sin(.pi * t) }, at: 0, 1, wrap: false) }
sfx("yawn", 1.6, wet: 0.4, peak: 0.5) { b in var p = 0.0, lp = 0.0; b.mix(gen(1.5) { t in p += (190 + 130 * sin(.pi * min(1, t * 1.1)) - 60 * t) / SR; let x = p - floor(p); lp += ((x * 2 - 1) + rnd() * 0.25 - lp) * (0.04 + 0.12 * sin(.pi * t / 1.5)); return lp * sin(.pi * t / 1.5) }, at: 0, 1, wrap: false) }
sfx("meow", 0.7, wet: 0.15, peak: 0.45) { b in var p = 0.0, lp = 0.0; b.mix(gen(0.6) { t in let u = t / 0.6; p += (520 + 330 * sin(.pi * pow(u, 0.7)) - 100 * u) / SR; let x = p - floor(p); lp += ((x * 2 - 1) - lp) * (0.12 + 0.3 * sin(.pi * u)); return lp * sin(.pi * pow(u, 0.8)) }, at: 0, 1, wrap: false) }
sfx("tap", 0.22, wet: 0.05, peak: 0.45) { b in b.mix(bell(79, 0.18), at: 0, 0.5, wrap: false); b.mix(tek(), at: 0, 0.4, wrap: false) }
sfx("page", 0.4, wet: 0.1, peak: 0.35) { b in b.mix(noiseSweep(0.32, 2200, 5200) { sin(.pi * $0) * (0.7 + 0.3 * sin($0 * 60)) }, at: 0, 0.5, wrap: false) }
sfx("stone", 0.55, wet: 0.2, peak: 0.75) { b in b.mix(dum(1), at: 0, 0.9, wrap: false); b.mix(noiseSweep(0.12, 1800, 400) { pow(1 - $0, 2) }, at: 0, 0.7, wrap: false); b.mix(tek(0.5), at: 0.012, 0.6, wrap: false) }
sfx("launch", 0.5, wet: 0.1, peak: 0.45) { b in b.mix(noiseSweep(0.4, 400, 2200) { sin(.pi * $0) }, at: 0, 0.6, wrap: false); b.mix(pluck(45, 0.3, bright: 0.9), at: 0, 0.6, wrap: false) }
sfx("wrong", 0.55, wet: 0.15, peak: 0.45) { b in b.mix(pluck(57, 0.4), at: 0, 0.7, wrap: false); b.mix(pluck(56, 0.45), at: 0.14, 0.7, wrap: false) }
sfx("win", 3.2, wet: 0.5, peak: 0.85) { b in
    for (t, d, l) in [(0.0, 0, 0.2), (0.17, 2, 0.2), (0.34, 4, 0.2), (0.51, 7, 0.55), (0.95, 6, 0.2), (1.12, 7, 1.6)] { for k in [0, 2, 4] { b.mix(pluck(deg(d + k, 62), l * 2 + 0.3, bright: 0.9), at: t, 0.4, pan: Double(k) * 0.2 - 0.4, wrap: false) }; b.mix(nay(deg(d, 74), l + 0.1), at: t, 0.3, wrap: false); b.mix(dum(), at: t, 0.7, wrap: false) }
    for k in 0..<14 { b.mix(bell(deg(k, 74), 0.7), at: 1.15 + Double(k) * 0.05, 0.16, pan: sin(Double(k)), wrap: false); b.mix(tek(1.2), at: 1.12 + Double(k) * 0.075, 0.2, wrap: false) } }
sfx("bark", 0.6, wet: 0.12, peak: 0.5) { b in for (at, hi, g) in [(0.0, 470.0, 1.0), (0.24, 430.0, 0.8)] { var p = 0.0, lp = 0.0; b.mix(gen(0.15) { t in let u = t / 0.15; p += (hi * (0.62 + 0.6 * sin(.pi * pow(u, 0.6)))) / SR; let x = p - floor(p); lp += ((x * 2 - 1) + rnd() * 0.7 - lp) * (0.16 + 0.34 * sin(.pi * u)); return lp * pow(sin(.pi * pow(u, 0.55)), 1.3) }, at: at, g, wrap: false) } }
// the hens and the rooster
func fowl(_ sec: Double, _ q: Double, _ f: @escaping (Double) -> Double, _ a: @escaping (Double) -> Double) -> [Double] { var p = 0.0, lp = 0.0; return gen(sec) { t in let u = t / sec; p += f(u) / SR; let x = p - floor(p); lp += ((x * 2 - 1) + rnd() * q - lp) * (0.1 + 0.28 * a(u)); return lp * a(u) } }
sfx("cluck", 0.95, wet: 0.1, peak: 0.42) { b in for (at, l, f, g) in [(0.0, 0.07, 430.0, 0.6), (0.15, 0.07, 450.0, 0.65), (0.3, 0.07, 440.0, 0.6), (0.46, 0.3, 520.0, 1.0)] { b.mix(fowl(l, 0.35, { f * (0.8 + 0.55 * sin(.pi * pow($0, 0.6))) }, { pow(sin(.pi * pow($0, 0.5)), 1.2) }), at: at, g, wrap: false) } }
sfx("crow", 2.1, wet: 0.3, peak: 0.5) { b in for (at, l, f0, f1, g) in [(0.0, 0.2, 520.0, 640.0, 0.7), (0.25, 0.16, 700.0, 760.0, 0.8), (0.45, 0.34, 800.0, 930.0, 1.0), (0.84, 0.95, 960.0, 560.0, 1.0)] { b.mix(fowl(l, 0.3, { f0 + (f1 - f0) * $0 + 14 * sin($0 * l * 150) }, { min(1, $0 * 9) * min(1, (1 - $0) * 4) }), at: at, g, wrap: false) } }
// the trampoline, the ball, two hands, and the car
sfx("boing", 0.55, wet: 0.08, peak: 0.5) { b in var p = 0.0; b.mix(gen(0.5) { t in p += (150 + 260 * t + 60 * sin(t * 70) * exp(-t * 7)) / SR; return (sin(p * 2 * .pi) + 0.35 * sin(p * 4 * .pi)) * exp(-t * 6) }, at: 0, 1, wrap: false) }
sfx("kick", 0.35, wet: 0.08, peak: 0.7) { b in var p = 0.0; b.mix(gen(0.16) { t in p += (240 * exp(-t * 22) + 62) / SR; return sin(p * 2 * .pi) * exp(-t * 20) }, at: 0, 1, wrap: false); b.mix(noiseSweep(0.05, 2600, 700) { 1 - $0 }, at: 0, 0.4, wrap: false) }
sfx("clap", 0.4, wet: 0.2, peak: 0.75) { b in for (at, g) in [(0.0, 0.6), (0.011, 1.0)] { b.mix(noiseSweep(0.09, 2400, 1100) { pow(1 - $0, 3) }, at: at, g, wrap: false) } }
sfx("horn", 0.75, wet: 0.12, peak: 0.6) { b in for (at, l) in [(0.0, 0.16), (0.24, 0.36)] { for f in [415.0, 522.0] { b.mix(gen(l) { t in let x = t * f * 2 * .pi; return (sin(x) + 0.5 * sin(x * 2) + 0.35 * sin(x * 3) + 0.2 * sin(x * 5)) * min(1, t * 90) * min(1, (l - t) * 60) }, at: at, 0.5, wrap: false) } } }
sfx("door", 0.4, wet: 0.1, peak: 0.6) { b in var p = 0.0; b.mix(gen(0.2) { t in p += (105 - 160 * t) / SR; return sin(p * 2 * .pi) * exp(-t * 18) }, at: 0.02, 1, wrap: false); b.mix(noiseSweep(0.045, 1900, 500) { 1 - $0 }, at: 0, 0.5, wrap: false) }
sfx("ignition", 1.3, wet: 0.05, peak: 0.55) { b in var p = 0.0, lp = 0.0; b.mix(gen(1.25) { t in let on = t > 0.5, f = on ? 46 + 60 * exp(-(t - 0.5) * 4) : 22; p += f / SR; let x = p - floor(p), v = (x * 2 - 1) + rnd() * 0.3; lp += (v - lp) * (on ? 0.07 : 0.16); return lp * (on ? 1.3 * min(1, (1.25 - t) * 3) : 0.7 * abs(sin(t * 28))) }, at: 0, 1, wrap: false) }
sfx("skid", 0.55, wet: 0.05, peak: 0.34) { b in var p = 0.0, q = 0.0; b.mix(gen(0.5) { t in let f = 930 + 60 * sin(t * 41) - 120 * t; p += f / SR; q += f * 1.47 / SR; return (sin(p * 2 * .pi) + 0.6 * sin(q * 2 * .pi) + 0.5 * rnd()) * min(1, t * 22) * min(1, (0.5 - t) * 8) }, at: 0, 0.5, wrap: false); b.mix(noiseSweep(0.48, 1500, 900) { sin(.pi * $0) }, at: 0, 0.7, wrap: false) }
do { // the engine, a loop: whole numbers of turns fit into it
    var b = Buf(1), lp = 0.0; let two = gen(2) { t in let x = sin(2 * .pi * 48 * t) + 0.6 * sin(2 * .pi * 96 * t + 0.4) + 0.35 * sin(2 * .pi * 72 * t) + 0.25 * sin(2 * .pi * 144 * t) + 0.15 * sin(2 * .pi * 24 * t); lp += (tanh(x * 1.4) - lp) * 0.12; return lp }
    b.mix(Array(two[Int(SR)..<Int(SR) * 2]), at: 0, 1); b.save("engine", peak: 0.5, fade: false) }
