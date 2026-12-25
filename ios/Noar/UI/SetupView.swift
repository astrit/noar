import SwiftUI

/// Pick a place and something to ride, then go
struct SetupView: View {
    @EnvironmentObject var m: AppModel
    var body: some View {
        VStack(spacing: 0) {
            HStack { RoundButton(icon: "chevron.left", label: "Back", color: orange, size: 54) { m.goTitle() }; Spacer(); HStack(spacing: 7) { Coin(size: 27); Text(m.p.coins.nice).font(rounded(21, .heavy)).foregroundStyle(.white) }.cartouche() }
            Spacer(minLength: 8)
            VStack(spacing: 12) {
                head("Where?")
                row { ForEach(0..<7, id: \.self) { k in
                    card(Self.places[k], sub: m.p.best(on: k) > 0 ? "Best \(m.p.best(on: k).nice) m" : "New!", on: m.p.place == k, .map(k), width: 152, fill: true) { m.p.map = k; Sound.shared.play("tap") } } }
                head("What do you ride?")
                row { ForEach(Ride.allCases) { r in let own = m.p.owns(r)
                    card(r.title, sub: own ? r.perk : nil, price: own ? nil : r.cost, on: m.p.wheels == r, .ride(r, "\(m.p.outfit)" + m.p.writing), width: 124) { m.take(r) } } }
                BigButton(text: "Go!", icon: "flag.checkered", color: teal, size: 30) { m.startEndless() }.padding(.top, 2)
            }.papyrus(16).frame(maxWidth: 680)
        }.padding(14)
    }
    static let places = ["Saqqara", "Dahshur", "Giza", "Sphinx", "Night", "Nubia", "Gurrakoc"]
    private func head(_ t: String) -> some View { Text(t).font(rounded(23, .heavy)).foregroundStyle(ink).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader) }
    private func row<C: View>(@ViewBuilder _ c: () -> C) -> some View { ScrollView(.horizontal) { HStack(spacing: 11) { c() }.padding(.vertical, 7).padding(.horizontal, 4) }.scrollIndicators(.hidden) }
    private func card(_ t: String, sub: String?, price: Int? = nil, on: Bool, _ item: Photos.Item, width: CGFloat, fill: Bool = false, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { VStack(spacing: 3) {
            Photo(item: item, fill: fill).padding(fill ? 0 : 6).frame(width: width - 14, height: 118).background(RadialGradient(colors: [Color(0xfff6dc), Color(0xd9b57c)], center: .center, startRadius: 4, endRadius: 90)).clipShape(RoundedRectangle(cornerRadius: 10))
            Text(t).font(rounded(18, .heavy)).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 4) { if let price { Image(systemName: "lock.fill").font(.system(size: 12)); Coin(size: 17); Text(price.nice).font(rounded(15, .black)) } else { Text(sub ?? " ").font(rounded(14, .bold)).lineLimit(1).minimumScaleFactor(0.7).opacity(0.9) } }.frame(height: 18)
        }.foregroundStyle(.white).padding(7).frame(width: width) }.buttonStyle(Chunky(color: on ? teal : lapis, radius: 13, depth: 6)).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
    }
}
extension Int {
    /// 1,200: always with a comma, whatever the phone's region
    var nice: String { formatted(.number.locale(Locale(identifier: "en_US"))) }
}
