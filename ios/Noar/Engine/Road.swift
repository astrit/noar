import SceneKit

/// The way the road goes. The game itself is played on a straight road (x across, z along); this bends it round real corners when it is drawn.
struct Road {
    struct Corner { var z: Float, right: Bool; var d: Float { right ? 1 : -1 }; var end: Float { z + Road.length } }
    static let length: Float = 12, radius = length / (.pi / 2) // a quarter circle, one slice of the world long
    var corners: [Corner] = [], door: Float = 0 // where the pyramid's door stands
    private var near: [Corner] = [], from: Float = 0, eye: Float = 0, at = SIMD2<Float>(0, 0), yaw: Float = 0, turned: Float = 0

    private static func ahead(_ h: Float) -> SIMD2<Float> { SIMD2(sin(h), -cos(h)) }
    private static func across(_ h: Float) -> SIMD2<Float> { SIMD2(cos(h), sin(h)) }
    private func go(_ s: Float) -> (SIMD2<Float>, Float) {
        var o = SIMD2<Float>(0, 0), h: Float = 0, f = from
        for c in near { if s <= c.z { break }; o += Self.ahead(h) * (c.z - f); let l = min(s - c.z, Self.length), r = Self.radius * c.d, m = o + Self.across(h) * r; h += l / r; o = m - Self.across(h) * r; f = c.z + l }
        return (o + Self.ahead(h) * (s - f), h)
    }
    /// Follow Noar, `z` metres along the road and `x` across it. He stays put and the land turns under him, looking a little ahead into the corner.
    /// The camera itself never turns: SceneKit leaves out whatever it believes to be off screen, and it only knows the straight road.
    mutating func follow(_ z: Float, _ x: Float) {
        eye = z - 5.5; near = Array(corners.lazy.filter { $0.end > z - 30 }.prefix(3)); from = min(eye, near.first?.z ?? eye) - 30; turned = corners.filter { $0.end <= z - 30 }.reduce(0) { $0 + $1.d } * .pi / 2
        yaw = (0..<13).reduce(0) { $0 + go(z - 1 + Float($1) * 0.5).1 } / 13
        let (o, h) = go(z); at = o + Self.across(h) * x - Self.across(yaw) * x - Self.ahead(yaw) * (z - eye)
    }
    /// 0 on a straight road, 1 in the middle of a corner
    func bending(_ z: Float) -> Float { near.map { ease(clamp01((z - $0.z + 6) / 6)) * ease(clamp01(($0.end + 3 - z) / 6)) }.max() ?? 0 }
    /// How far round we have come since the start, for the sky and the sun
    var heading: Float { turned + yaw }
    /// Where a point on the straight road is drawn
    func place(_ p: V3) -> V3 { guard !near.isEmpty else { return p }; let (o, h) = go(-p.z), q = o + Self.across(h) * p.x - at; return V3(simd_dot(q, Self.across(yaw)), p.y, -eye - simd_dot(q, Self.ahead(yaw))) }
    /// The same for a point of something that must not bend, like the pyramid: it turns as one piece around its door
    func place(_ p: V3, firm: Bool) -> V3 {
        guard firm, !near.isEmpty else { return place(p) }
        let a = V3(0, 0, -door), g = place(a), h = go(door).1 - yaw, q = p - a; return g + V3(cos(h) * q.x - sin(h) * q.z, q.y, sin(h) * q.x + cos(h) * q.z)
    }
    func matrix(_ hills: SIMD2<Float>, _ z: Float) -> simd_float4x4 {
        func c(_ i: Int) -> SIMD2<Float> { i < near.count ? SIMD2(near[i].z, near[i].d) : SIMD2(1e9, 0) }
        return simd_float4x4(SIMD4(hills.x, hills.y, -z, eye), SIMD4(lowHalf: c(0), highHalf: c(1)), SIMD4(lowHalf: c(2), highHalf: SIMD2(from, near.isEmpty ? 0 : 1)), SIMD4(at.x, at.y, yaw, door))
    }
    /// How far the land may reach on one side (-1 left, 1 right) before it would lie on top of the road round the corner
    func room(_ side: Float, _ s: Float) -> Float {
        var w: Float = 75; for c in corners where c.d == side { let d = s < c.z ? c.z - s : max(0, s - c.end); w = min(w, Self.radius + d) }; return w
    }
    func corner(_ slice: Int) -> Corner? { corners.first { Int(($0.z / Self.length).rounded()) == slice } }
    /// Slices from a slice to the nearest corner
    func distance(_ slice: Int) -> Int { corners.map { abs(Int(($0.z / Self.length).rounded()) - slice) }.min() ?? 99 }
}
