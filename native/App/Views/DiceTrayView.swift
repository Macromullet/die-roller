import SwiftUI
import RealityKit

struct DiceTrayView: View {
    let scene: DiceScene
    let session: RollSession
    var viewportSize = CGSize(width: 400, height: 400)
    private var fillsWindow: Bool { scene.mode == .interactive }
    var isSuspended = false
    @State private var hasPreparedScene = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { geometry in
            RealityView { content in
                content.camera = .virtual
                content.environment = .default
                scene.prepare()
                scene.resetPresentation(count: session.selectedCount, kind: session.selectedKind)
                content.add(scene.root)
                await scene.prepareReflections()
                hasPreparedScene = true
            } update: { _ in
                if fillsWindow {
                    let frame = geometry.frame(in: .global)
                    scene.updateViewport(width: frame.width, height: frame.height,
                                         origin: [Float(frame.minX), Float(frame.minY)], session: session)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .opacity(hasPreparedScene ? 1 : 0)
        }
        .frame(height: fillsWindow ? viewportSize.height : min(max(viewportSize.width / 1.05, 280), 570))
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: fillsWindow ? 0 : 24))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            if fillsWindow {
                scene.updateViewport(width: frame.width, height: frame.height,
                                     origin: [Float(frame.minX), Float(frame.minY)], session: session)
            }
        }
        #if os(iOS)
        .background(MotionCoordinateView(source: scene.motionSource).accessibilityHidden(true))
        #endif
        .accessibilityLabel(scene.mode == .interactive ? "Interactive dice box" : "Three-dimensional dice tray")
        .accessibilityIdentifier("diceTray")
        .task(id: scenePhase == .active && !isSuspended) {
            guard scenePhase == .active, !isSuspended else {
                scene.stopMotion(session: session)
                return
            }
            scene.startMotion()
            let clock = ContinuousClock()
            var lastSample = clock.now
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(20)) }
                catch { return }
                let now = clock.now
                let duration = lastSample.duration(to: now).components
                let seconds = Double(duration.seconds) + Double(duration.attoseconds) / 1e18
                lastSample = now
                scene.sample(elapsed: seconds, session: session)
            }
        }
        .onDisappear { scene.stopMotion(session: session) }
    }
}

