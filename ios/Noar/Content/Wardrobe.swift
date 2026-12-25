import Foundation

/// What Noar wears. Everything is free: mixing is the fun part.
struct Fit: Codable, Equatable {
    enum Dye: String, Codable, CaseIterable { case black, white, grey, sand, red, orange, green, blue, navy, purple
        var hex: UInt32 { switch self { case .black: 0x1b1b20; case .white: 0xf3f1ec; case .grey: 0x7d8088; case .sand: 0xc9a878; case .red: 0xc22026; case .orange: 0xe8701a; case .green: 0x55623f; case .blue: 0x2467d8; case .navy: 0x1f2c52; case .purple: 0x6b3fa8 } } }
    enum Top: String, Codable, CaseIterable { case hoodie, tee, shirt; var title: String { switch self { case .hoodie: "Hoodie"; case .tee: "T-shirt"; case .shirt: "Shirt" } } }
    enum Pants: String, Codable, CaseIterable { case wide, cargo, shorts; var title: String { switch self { case .wide: "Wide"; case .cargo: "Cargo"; case .shorts: "Shorts" } } }
    enum Shoes: String, Codable, CaseIterable { case runner, high; var title: String { self == .runner ? "Runners" : "High-tops" } }
    enum Cap: String, Codable, CaseIterable { case none, cap, capback, beanie; var title: String { switch self { case .none: "No cap"; case .cap: "Cap"; case .capback: "Backwards"; case .beanie: "Beanie" } } }
    enum Glasses: String, Codable, CaseIterable { case none, shades, round, square; var title: String { switch self { case .none: "None"; case .shades: "Sunglasses"; case .round: "Round"; case .square: "Square" } } }
    enum Bag: String, Codable, CaseIterable { case red, black, blue; var dye: Dye { switch self { case .red: .red; case .black: .black; case .blue: .blue } } }
    var top = Top.hoodie, topC = Dye.black, pants = Pants.wide, pantsC = Dye.black, shoes = Shoes.runner, shoesC = Dye.black, soleC = Dye.black
    var cap = Cap.none, capC = Dye.black, glasses = Glasses.none, glassesC = Dye.black, bag = Bag.black

    /// Whole outfits, one tap each. Black in black comes first.
    static let looks: [(String, Fit)] = [
        ("All black", Fit(cap: .cap)),
        ("Night", Fit(pants: .cargo, shoes: .high, soleC: .white, cap: .capback, glasses: .shades)),
        ("Fresh", Fit(topC: .white, shoesC: .white, soleC: .white, cap: .beanie)),
        ("Explorer", Fit(topC: .sand, pants: .cargo, pantsC: .green, shoes: .high, shoesC: .sand, soleC: .white, bag: .red)),
        ("Swiss", Fit(topC: .red, shoesC: .white, soleC: .red, cap: .capback, capC: .red, bag: .red)),
        ("Kosovo", Fit(topC: .blue, pantsC: .navy, shoesC: .white, soleC: .blue, cap: .cap, capC: .blue, bag: .blue)),
        ("Summer", Fit(top: .tee, topC: .white, pants: .shorts, shoesC: .white, soleC: .orange, cap: .capback, glasses: .shades, glassesC: .orange)),
        ("Mountain", Fit(top: .shirt, topC: .red, shoes: .high, soleC: .sand, cap: .beanie, capC: .grey, bag: .red))]
}
