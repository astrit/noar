import Foundation

enum Swipe: String { case up, down, left, right
    var arrow: String { "arrow.\(rawValue)" }
    var call: String { switch self { case .up: "Jump!"; case .down: "Slide!"; case .left: "Go left!"; case .right: "Go right!" } }
}
enum Power: String, CaseIterable { case magnet, shield, wings
    var icon: String { switch self { case .magnet: "👁️"; case .shield: "🛡️"; case .wings: "🪽" } }
    var time: Float { switch self { case .magnet: 9; case .shield: 14; case .wings: 6.5 } }
    var say: String { switch self { case .magnet: "Eye of Horus! Treasure comes to you!"; case .shield: "Ankh shield! Nothing can bump you!"; case .wings: "Falcon wings! Fly, Noar, fly!" } }
}
struct Item {
    enum Kind { case coin, log, beam, block, statue, crate, mummy, coffin, pot, scroll(Int), power(Power), heart, listen(Swipe, mum: Bool), post; var isBlock: Bool { if case .block = self { true } else { false } } }
    var kind: Kind, z: Float, lane: Int, y: Float = 0, hint: Swipe? = nil
}

/// Lays out a whole run in advance, always leaving a fair way through
struct Level {
    var items: [Item] = [], outdoors: Float, length: Float, coins = 0, corners: [Road.Corner] = []
    init(chapter: Int, seed: Int, length L: Float, outdoors O: Float, tutorial: Bool, endless: Bool = false, from: Float = 0, hard h0: Float, turns: Bool = false, open: Bool = false, last way: Road.Corner? = nil, fast: (Float) -> Float = { _ in 8.6 }) {
        outdoors = O; length = L
        var r = Rand(seed), z: Float = from + 26, free = 1, n = 0, listenAt = 3, last = -1
        // real corners, left and right in turn, away from the doors and the big pyramid
        if turns {
            var q = Rand(seed + 5), right = way.map { !$0.right } ?? q.chance(0.5), k = Int(((way.map { max($0.z + 84, from + 24) } ?? (tutorial ? 132 : open ? 48 : O + 36)) / 12).rounded(.up))
            while Float(k) * 12 < from + L - (endless ? 24 : 72) {
                let c = Float(k) * 12; if from == 0, O > 0, c > O - 72, c < O + 36 || !open && c < O + 36 { k += 1; continue }
                corners.append(.init(z: c, right: right)); right.toggle(); k += 7 + q.int(h0 > 0.35 ? 3 : 5)
            }
        }
        /// No corner between here and `n` metres on
        func clear(_ z: Float, _ n: Float) -> Bool { !corners.contains { $0.end + 4 > z && $0.z - 10 < z + n } }
        let scrolls: [Float] = endless ? [] : [0.24, 0.5, 0.77].map { $0 * L }; var nextScroll = 0, nextPower = from + 130 + r.range(0, 40)
        func add(_ k: Item.Kind, _ z: Float, _ lane: Int, y: Float = 0, hint: Swipe? = nil) { items.append(Item(kind: k, z: z, lane: lane, y: y, hint: hint)) }
        func line(_ lane: Int, _ a: Float, _ k: Int, _ dz: Float = 1.5, arc: Bool = false) { for i in 0..<k { let u = Float(i) / Float(max(1, k - 1)); add(.coin, a + Float(i) * dz, lane, y: arc ? 0.4 + 1.55 * sin(u * .pi) : 0) } }
        let blocks: [Item.Kind] = [.block, .statue, .crate, .coffin]
        if tutorial {
            // four calm lessons, one move at a time
            line(1, 8, 6); add(.block, 34, 1, hint: .left); line(0, 28, 8); add(.block, 52, 0, hint: .right); add(.crate, 52, 2); line(1, 48, 7)
            for l in 0..<3 { add(.log, 72, l, hint: .up) }; line(1, 69, 5, 1.4, arc: true)
            for l in 0..<3 { add(.beam, 92, l, hint: .down) }; line(1, 89, 6, 1.2); z = 112
        }
        while z < from + L - 24 {
            if let c = corners.first(where: { $0.end + 4 > z && $0.z - 10 < z + 14 }) { // gold all the way round the corner
                line(1, max(z, c.z - 6), 13); z = c.end + 9; continue
            }
            if nextScroll < scrolls.count, z > scrolls[nextScroll], clear(z, 46) {
                line(1, z, 5); add(.scroll(nextScroll), z + 10, 1); for l in [0, 2] { line(l, z + 16, 8) }; line(1, z + 24, 6); nextScroll += 1; z += 44; continue
            }
            if z > nextPower { add(.power(r.pick(chapter == 0 ? [.magnet, .shield] : Power.allCases)), z + 2, r.int(3)); nextPower = z + 150 + r.range(0, 60); z += 9; continue }
            let hard = min(1, h0 + (z - from) / L * 0.3), v = fast(z), gap = max(lerp(17, 11, hard), v * 1.02)
            n += 1; if n == listenAt, !clear(z, 20) { listenAt += 1 }
            if n == listenAt { // Mum or Dad calls out what to do
                listenAt += endless ? 7 : 4
                let s: Swipe = r.pick([.up, .down, .left, .right]), mum = r.chance(0.5); z += 7
                add(.listen(s, mum: mum), z, 1)
                switch s {
                case .up: for l in 0..<3 { add(.log, z, l) }; line(1, z - 3, 5, 1.5, arc: true)
                case .down: for l in 0..<3 { add(.beam, z, l) }; line(1, z - 3, 6, 1.2)
                case .left: add(.statue, z, 1); add(.statue, z, 2); line(0, z - 3, 7)
                case .right: add(.statue, z, 1); add(.statue, z, 0); line(2, z - 3, 7)
                }
                z += gap + 5; continue
            }
            var p = r.int(hard < 0.2 ? 6 : 11); if p == last { p = (p + 1) % 6 }; if p > 6, !clear(z, gap * 2 + 12) { p = r.int(4) }; last = p
            let o = [(free + 1) % 3, (free + 2) % 3]
            switch p {
            case 0: add(r.pick(blocks), z, free); free = min(2, max(0, free + (free == 0 ? 1 : (free == 2 ? -1 : (r.chance(0.5) ? 1 : -1))))); line(free, z - 3, 7)
            case 1: free = min(2, max(0, free + r.int(3) - 1)); for l in 0..<3 where l != free { add(r.pick(blocks), z, l) }; line(free, z - 4, 8)
            case 2: for l in 0..<3 { add(.log, z, l) }; line(free, z - 3, 5, 1.5, arc: true)
            case 3: for l in 0..<3 { add(.beam, z, l) }; line(free, z - 3, 6, 1.2)
            case 4: add(.mummy, z + 3, o[0]); line(free, z - 3, 8); if hard > 0.3 { add(r.pick(blocks), z + 1, o[1]) }
            case 5: for l in 0..<3 { add(.pot, z, l) }; line(free, z + 3, 5)
            case 6: add(.log, z, free); add(.block, z, o[0]); add(.beam, z, o[1]); line(free, z - 3, 5, 1.5, arc: true)
            case 7: add(.mummy, z + 2, o[0]); add(.mummy, z + 7, o[1]); line(free, z - 2, 9)
            case 9: // zigzag: change lane, and change again
                for l in 0..<3 where l != free { add(r.pick(blocks), z, l) }; line(free, z - 3, 4); let to = free == 1 ? (r.chance(0.5) ? 0 : 2) : 1; z += gap * 0.95; for l in 0..<3 where l != to { add(r.pick(blocks), z, l) }; line(to, z - 3, 6); free = to
            case 10: for l in 0..<3 { add(.log, z, l) }; line(free, z - 3, 5, 1.5, arc: true); z += gap * 0.95; for l in 0..<3 { add(.beam, z, l) }; line(free, z - 2, 5, 1.2)
            default: add(.beam, z, free); add(.coffin, z, o[0]); add(.coffin, z, o[1]); line(free, z - 2, 6, 1.2); z += gap * 0.9; add(.log, z, free); add(.block, z, o[0]); line(free, z - 3, 5, 1.5, arc: true)
            }
            if r.chance(0.45), clear(z, gap + 4) { line((free + 1 + r.int(2)) % 3, z + 3.5, 5) } // something for the cat
            if r.chance(0.06) { add(.heart, z + gap * 0.5, r.int(3)) }
            z += gap
        }
        line(1, from + L - 20, 10); items.sort { $0.z < $1.z }
        coins = items.reduce(0) { if case .coin = $1.kind { $0 + 1 } else { $0 } }
    }
}
