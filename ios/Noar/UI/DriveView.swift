import SwiftUI
import GameController
import simd

/// What the dashboard shows. It changes many times a second, so it lives outside of the app model.
final class Dash: ObservableObject {
    struct Frame { var x: Float = 0, z: Float = 0, yaw: Float = 0, speed = 0, left = 0, back = false, way: [V3] = [] }
    @Published var f = Frame()
}

/// Arrow keys or W A S D, and a game controller if there is one
enum Keys {
    struct State { var move = SIMD2<Float>.zero, gas: Float = 0, brake: Float = 0, slide = false, horn = false, act = false }
    static func read() -> State {
        var s = State()
        if let k = GCKeyboard.coalesced?.keyboardInput { func on(_ c: GCKeyCode...) -> Bool { c.contains { k.button(forKeyCode: $0)?.isPressed == true } }
            s.move = SIMD2((on(.rightArrow, .keyD) ? 1 : 0) - (on(.leftArrow, .keyA) ? 1 : 0), (on(.downArrow, .keyS) ? 1 : 0) - (on(.upArrow, .keyW) ? 1 : 0)); s.slide = on(.spacebar); s.horn = on(.keyH); s.act = on(.keyE, .returnOrEnter) }
        if let g = GCController.current?.extendedGamepad { let v = SIMD2(g.leftThumbstick.xAxis.value, -g.leftThumbstick.yAxis.value); if simd_length(v) > 0.15 { s.move = v }; s.gas = g.rightTrigger.value; s.brake = g.leftTrigger.value; if s.gas + s.brake > 0.05 { s.move.y = 0 }; s.slide = s.slide || g.buttonA.isPressed; s.horn = s.horn || g.buttonY.isPressed; s.act = s.act || g.buttonB.isPressed }
        return s
    }
}

struct DriveView: View {
    @EnvironmentObject var m: AppModel
    @State private var places = false
    private func send(_ c: VisitStage.Command) { m.visitStage?.send(c) }
    var body: some View {
        VStack(spacing: 0) {
            HStack { Spacer(minLength: 58); Way(dash: m.dash, goal: m.visit.way) { Sound.shared.play("page"); places = true }; Spacer(minLength: 58) }.frame(height: 56).padding(.bottom, 8)
            HStack(alignment: .top) { MiniMap(dash: m.dash, goal: m.visit.way); Spacer(); VStack(alignment: .trailing, spacing: 10) { Speed(dash: m.dash); RoundButton(icon: "figure.walk", label: "Get out", color: teal, size: 54) { send(.park) } } }
            if let t = m.toast { Text(t).font(rounded(22, .black)).engraved().multilineTextAlignment(.center).padding(.horizontal, 20).padding(.vertical, 11).background(StoneFace(color: teal, radius: 12, depth: 4)).padding(.top, 4).allowsHitTesting(false).transition(.scale.combined(with: .opacity)) }
            Spacer(minLength: 0)
            if let s = m.aside { HStack(spacing: 9) { Face(who: s.who, size: 40); Text(s.text).font(rounded(17, .bold)).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0) }.papyrus(8).frame(maxWidth: 480).padding(.bottom, 12).allowsHitTesting(false).transition(.move(edge: .bottom).combined(with: .opacity)) }
            HStack(alignment: .bottom, spacing: 8) { Wheel { send(.wheel($0)) }; Spacer(minLength: 0)
                VStack(spacing: 12) { RoundButton(icon: "speaker.wave.3.fill", label: "Horn", color: teal, size: 54) { send(.horn) }; Pedal(text: "BRAKE", w: 74, h: 84, color: Color(0xb03a2a)) { send(.brake($0 ? 1 : 0)) } }
                VStack(spacing: 12) { Pedal(text: "DRIFT", w: 74, h: 50, color: orange) { send(.slide($0)) }; Pedal(text: "GAS", w: 80, h: 126, color: Color(0x2f8d46)) { send(.gas($0 ? 1 : 0)) } } }
        }.frame(maxWidth: 620).padding(.bottom, 6)
        .onDisappear { send(.wheel(nil)); send(.gas(0)); send(.brake(0)); send(.slide(false)) }
        .overlay { if places { list } }.animation(.spring(duration: 0.3), value: places).transition(.opacity)
    }
    /// Where shall we go?
    private var list: some View {
        ZStack { Color.black.opacity(0.35).ignoresSafeArea().padding(-60).onTapGesture { places = false }
            VStack(spacing: 14) { Text("Where to?").font(rounded(27, .black)).foregroundStyle(ink)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) { ForEach(OpenRoad.goals, id: \.key) { g in let been = m.p.spots?.contains(g.key) == true
                    Button { Sound.shared.play("tap"); send(.head(g.key)); places = false } label: { VStack(spacing: 2) { Text(g.icon).font(.system(size: 32)); Text(g.name).font(rounded(15, .black)).engraved().lineLimit(1).minimumScaleFactor(0.7) }.frame(maxWidth: .infinity).padding(.vertical, 9) }
                        .buttonStyle(Chunky(color: m.visit.way?.key == g.key ? orange : teal, radius: 13, depth: 5)).overlay(alignment: .topTrailing) { if been { Text("⭐️").font(.system(size: 19)).offset(x: 5, y: -6) } }.accessibilityLabel(been ? "\(g.name), visited" : g.name) } }
            }.papyrus(18).padding(.horizontal, 4) }.transition(.scale(scale: 0.9).combined(with: .opacity))
    }
}

/// The steering wheel: put a finger on it and pull to a side
private struct Wheel: View {
    var turn: (Float?) -> Void
    @State private var a: Float = 0
    var body: some View {
        ZStack {
            Circle().fill(.black.opacity(0.28)); Circle().strokeBorder(Color(0x1d1712), lineWidth: 19); Circle().inset(by: 2).strokeBorder(goldGradient, lineWidth: 3); Circle().inset(by: 15).strokeBorder(goldGradient, lineWidth: 2.5)
            ForEach([90.0, -90.0, 180.0], id: \.self) { d in Capsule().fill(Color(0x2a211a)).frame(width: 17, height: 50).offset(y: -37).rotationEffect(.degrees(d)) }
            Circle().fill(Color(0x2a211a)).frame(width: 52, height: 52); Circle().strokeBorder(goldGradient, lineWidth: 3).frame(width: 52, height: 52); Text("N").font(rounded(25, .black)).foregroundStyle(goldGradient)
        }.frame(width: 148, height: 148).rotationEffect(.degrees(Double(a) * 95)).contentShape(Circle().inset(by: -14))
        .gesture(DragGesture(minimumDistance: 0).onChanged { v in let k = min(max(Float(v.translation.width / 62), -1), 1); a = k; turn(k) }.onEnded { _ in withAnimation(.spring(duration: 0.25)) { a = 0 }; turn(nil) })
        .accessibilityLabel("Steering wheel, pull left or right").accessibilityAddTraits(.allowsDirectInteraction)
    }
}
private struct Pedal: View {
    var text: String, w: CGFloat, h: CGFloat, color: Color, press: (Bool) -> Void
    @State private var down = false
    var body: some View {
        ZStack { StoneFace(color: color, radius: 14, depth: down ? 1 : 6); VStack(spacing: 7) { if h > 70 { ForEach(0..<Int(h / 34), id: \.self) { _ in Capsule().fill(.black.opacity(0.24)).frame(width: w * 0.56, height: 6) } }; Text(text).font(rounded(17, .black)).engraved().lineLimit(1).minimumScaleFactor(0.6) }.padding(6) }
            .frame(width: w, height: h).offset(y: down ? 5 : 0).scaleEffect(down ? 0.97 : 1).animation(.easeOut(duration: 0.08), value: down).contentShape(Rectangle().inset(by: -5))
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in if !down { down = true; UIImpactFeedbackGenerator(style: .light).impactOccurred(); press(true) } }.onEnded { _ in down = false; press(false) })
            .accessibilityLabel(text.capitalized).accessibilityAddTraits(.allowsDirectInteraction)
    }
}
private struct Speed: View {
    @ObservedObject var dash: Dash
    var body: some View {
        let k = min(1, Double(dash.f.speed) / 110)
        ZStack { Circle().fill(Color(0x17120e).opacity(0.86)); Circle().trim(from: 0, to: 0.75).stroke(.white.opacity(0.16), style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(135)).padding(9); Circle().trim(from: 0, to: 0.75 * k).stroke(k > 0.8 ? Color(0xe5482d) : Color(0xffc21f), style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(135)).padding(9)
            VStack(spacing: -3) { Text("\(dash.f.speed)").font(rounded(31, .black)).monospacedDigit(); Text(dash.f.back ? "BACK" : "km/h").font(rounded(12, .bold)).opacity(0.75) }.foregroundStyle(.white); Circle().strokeBorder(goldGradient, lineWidth: 3) }
            .frame(width: 98, height: 98).accessibilityElement(children: .ignore).accessibilityLabel("\(dash.f.speed) kilometres an hour")
    }
}
private struct Way: View {
    @ObservedObject var dash: Dash; var goal: OpenRoad.Goal?, tap: () -> Void
    var body: some View {
        Button(action: tap) { HStack(spacing: 9) { Text(goal?.icon ?? "🗺️").font(.system(size: 25)); Text(goal?.name ?? "Where to?").font(rounded(20, .black)).lineLimit(1); if goal != nil { Text(dash.f.left >= 1000 ? String(format: "%.1f km", Double(dash.f.left) / 1000) : "\(dash.f.left / 10 * 10) m").font(rounded(18, .bold)).monospacedDigit().opacity(0.75) }; Image(systemName: "chevron.up").font(.system(size: 14, weight: .black)).opacity(0.6) }.foregroundStyle(ink).padding(.horizontal, 17).padding(.vertical, 9).papyrus(6) }.buttonStyle(.plain).accessibilityHint("Choose where to go")
    }
}
/// The roads around the car; up is where it is going
private struct MiniMap: View {
    @ObservedObject var dash: Dash; var goal: OpenRoad.Goal?
    private static let paths: [Path] = (0..<2).map { k in var p = Path(); for r in RoadMap.shared.roads where (r.kind == 0) == (k == 1) { p.addLines(r.p.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.z)) }) }; return p }
    var body: some View {
        let f = dash.f
        Canvas { c, size in
            // the world's x runs to the left when north is up
            let s = 0.36 - 0.12 * min(1, CGFloat(f.speed) / 90); c.translateBy(x: size.width / 2, y: size.height * 0.62); c.rotate(by: .radians(Double(f.yaw))); c.scaleBy(x: -s, y: -s); c.translateBy(x: -CGFloat(f.x), y: -CGFloat(f.z))
            c.stroke(Self.paths[0], with: .color(.white.opacity(0.62)), style: StrokeStyle(lineWidth: 11, lineCap: .round, lineJoin: .round)); c.stroke(Self.paths[1], with: .color(.white), style: StrokeStyle(lineWidth: 17, lineCap: .round, lineJoin: .round))
            if f.way.count > 1 { var p = Path(); p.addLines(f.way.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.z)) }); c.stroke(p, with: .color(Color(0xffb400)), style: StrokeStyle(lineWidth: 15, lineCap: .round, lineJoin: .round)); let e = f.way.last!; c.fill(Path(ellipseIn: CGRect(x: CGFloat(e.x) - 19, y: CGFloat(e.z) - 19, width: 38, height: 38)), with: .color(Color(0xe5482d))) }
        }.background(Color(0x4d7a45)).clipShape(Circle()).overlay { Image(systemName: "location.north.fill").font(.system(size: 21, weight: .black)).foregroundStyle(Color(0x1c6fd6)).shadow(color: .white, radius: 0.6).shadow(color: .white, radius: 0.6).offset(y: 124 * 0.12) }.overlay(Circle().strokeBorder(goldGradient, lineWidth: 4)).frame(width: 124, height: 124).accessibilityLabel("Map")
    }
}
