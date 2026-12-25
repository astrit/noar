import SceneKit

/// Decides how much work the graphics chip gets. A phone starts cool and is turned down further before it gets hot.
final class Quality {
    static let shared = Quality()
    #if targetEnvironment(macCatalyst)
    private let phone = Quality.forced != nil
    #else
    private let phone = true
    #endif
    static var forced: Int? { Debug.quality }
    /// 0 normal, 1 warm, 2 hot, 3 very hot
    private(set) var heat = 0
    var changed: () -> Void = {}
    /// The run and the village need smooth movement; menus and stories do not
    var action = false { didSet { if action != oldValue { changed() } } }
    var still = false { didSet { if still != oldValue { changed() } } }
    private init() {
        read(); let c = NotificationCenter.default
        for n in [ProcessInfo.thermalStateDidChangeNotification, .NSProcessInfoPowerStateDidChange] { c.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in self?.read(); self?.changed() } }
    }
    private func read() {
        if let f = Self.forced { heat = f; return }
        let p = ProcessInfo.processInfo; switch p.thermalState { case .nominal: heat = 0; case .fair: heat = 1; case .serious: heat = 2; case .critical: heat = 3; @unknown default: heat = 1 }
        if p.isLowPowerModeEnabled { heat = max(heat, 2) }
    }
    var fps: Int { heat < 0 ? 60 : still ? 10 : !phone ? 60 : action ? (heat < 2 ? 60 : 30) : 30 }
    func apply(to v: SCNView?, _ stage: Stage?) {
        guard let v else { return }; v.preferredFramesPerSecond = fps
        guard phone else { return }
        #if DEBUG
        if heat < 0 { v.preferredFramesPerSecond = 60; v.contentScaleFactor = 3; return } // how a phone was driven before this file existed, to compare with
        #endif
        let s: CGFloat = min(max(2, UIScreen.main.scale), [2, 1.75, 1.5, 1.25][heat]); if v.contentScaleFactor != s { v.contentScaleFactor = s }
        let aa: SCNAntialiasingMode = heat < 3 ? .multisampling2X : .none; if v.antialiasingMode != aa { v.antialiasingMode = aa }
        guard let stage else { return }
        if let c = stage.camera.camera { c.bloomIntensity = heat < 2 ? 0.55 : 0; c.bloomBlurRadius = heat < 2 ? 8 : 0 }
        for n in stage.scene.rootNode.childNodes { if let l = n.light, l.type == .directional { let z: CGFloat = heat == 0 ? 1536 : 1024; l.castsShadow = heat < 3; l.shadowMapSize = CGSize(width: z, height: z); l.shadowSampleCount = heat == 0 ? 4 : 1 } }
    }
}
