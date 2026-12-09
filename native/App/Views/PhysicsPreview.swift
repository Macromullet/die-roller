import SwiftUI

/// Exercises the real renderer and physics; never supplies a predetermined outcome.
private struct PhysicsPreview: View {
    @State private var scene = DiceScene()
    @State private var session = RollSession(history: RollHistory())

    var body: some View {
        RollScreen(session: session, scene: scene, onRoll: { scene.roll($0) })
            .frame(width: 900, height: 850)
            .task {
                session.selectedCount = 1
                while !scene.isReady {
                    do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
                }
                do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                if let request = session.beginRoll() { scene.roll(request) }
            }
    }
}

#Preview("Real D6 physics") {
    PhysicsPreview()
}
