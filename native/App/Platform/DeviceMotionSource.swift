import SwiftUI
#if os(iOS)
import CoreMotion
import UIKit
#endif

/// Hardware access stays on the main actor; the policy consumes only value samples.
@MainActor
final class DeviceMotionSource {
    #if os(iOS)
    private let manager = CMMotionManager()
    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    func attach(to view: UIView) {
        // Core Motion keeps this coordinate frame aligned with the actual display,
        // including interface rotation and displays on different device bodies.
        manager.deviceMotionBody = view
    }

    func start() {
        guard isAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 60
        manager.startDeviceMotionUpdates()
    }

    func stop() { manager.stopDeviceMotionUpdates() }

    func latest() -> DeviceMotionSample? {
        guard let motion = manager.deviceMotion,
              ProcessInfo.processInfo.systemUptime - motion.timestamp < 0.25 else { return nil }
        return DeviceMotionSample(timestamp: motion.timestamp,
            gravity: [Float(motion.gravity.x), Float(motion.gravity.y), Float(motion.gravity.z)],
            acceleration: [Float(motion.userAcceleration.x), Float(motion.userAcceleration.y), Float(motion.userAcceleration.z)],
            rotationRate: [Float(motion.rotationRate.x), Float(motion.rotationRate.y), Float(motion.rotationRate.z)])
    }
    #else
    var isAvailable: Bool { false }
    func start() {}
    func stop() {}
    func latest() -> DeviceMotionSample? { nil }
    #endif
}

#if os(iOS)
struct MotionCoordinateView: UIViewRepresentable {
    let source: DeviceMotionSource

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        source.attach(to: view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}
#endif
