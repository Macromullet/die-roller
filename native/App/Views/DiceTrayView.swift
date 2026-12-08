import SwiftUI
import RealityKit

struct DiceTrayView: View {
    let scene: DiceScene
    let session: RollSession
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        RealityView { content in
            content.camera = .virtual
            content.environment = .default
            scene.prepare()
            content.add(scene.root)
            await scene.prepareReflections()
        }
        .aspectRatio(1.05, contentMode: .fit)
        .frame(minHeight: 280, maxHeight: 570)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .accessibilityLabel("Three-dimensional dice tray")
        .accessibilityIdentifier("diceTray")
        .task(id: scenePhase) {
            guard scenePhase == .active else {
                scene.cancel(session: session)
                return
            }
            let clock = ContinuousClock()
            var lastSample = clock.now
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(50)) }
                catch { return }
                let now = clock.now
                let duration = lastSample.duration(to: now).components
                let seconds = Double(duration.seconds) + Double(duration.attoseconds) / 1e18
                lastSample = now
                scene.sample(elapsed: seconds, session: session)
            }
        }
        .onDisappear { scene.cancel(session: session) }
    }
}
