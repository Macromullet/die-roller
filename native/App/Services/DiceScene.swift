import RealityKit
import Observation
import Foundation
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Scene identity belongs to one window; frame-level poses are not observable UI state.
@MainActor @Observable
final class DiceScene {
    let root = Entity()
    private(set) var isReady = false
    private(set) var needsRetry = false
    @ObservationIgnored private var dice: [ModelEntity] = []
    @ObservationIgnored private var request: RollRequest?
    @ObservationIgnored private var tracker = CubeSettlement.Tracker()
    @ObservationIgnored private var elapsed: Double = 0
    @ObservationIgnored private var cubeMesh: MeshResource?
    private(set) var preparationFailed = false

    func prepare() {
        guard !isReady else { return }
        do {
            cubeMesh = try ArtisanDiceMesh.make()
            let wood = try TrayMaterials.wood()
            let felt = try TrayMaterials.felt()
            let camera = PerspectiveCamera()
            camera.camera.fieldOfViewInDegrees = 42
            camera.look(at: [0, 0.02, 0], from: [0, 2.0, 1.35], relativeTo: nil)
            root.addChild(camera)
            let key = DirectionalLight()
            key.light.intensity = 2200
            key.light.color = .init(red: 1, green: 0.88, blue: 0.72, alpha: 1)
            key.shadow = .init(maximumDistance: 5, depthBias: 1)
            key.look(at: .zero, from: [-1.5, 3, 1], relativeTo: nil)
            root.addChild(key)
            let fill = PointLight()
            fill.light.intensity = 500
            fill.light.color = .init(red: 0.76, green: 0.85, blue: 1, alpha: 1)
            fill.light.attenuationRadius = 5
            fill.position = [1.2, 1.6, -0.8]
            root.addChild(fill)
            var simulation = PhysicsSimulationComponent()
            // Keep enough downward force for felt friction to stop lateral sliding.
            simulation.gravity = [0, -6.5, 0]
            root.components.set(simulation)
            let frame = ModelEntity(mesh: try TrayFrameMesh.make(), materials: [wood])
            root.addChild(frame)
            let inlay = ModelEntity(mesh: try TrayFrameMesh.make(outer: 0.643, inner: 0.637,
                bottom: 0.2201, top: 0.221, bevel: 0.0003), materials: [TrayMaterials.brass()])
            root.addChild(inlay)
            // Felt surface stays at y = 0, preserving the settlement coordinate system.
            addWall(size: [1.2, 0.03, 1.2], position: [0, -0.015, 0], material: felt,
                    restitution: 0.29, friction: 0.9)
            for sign: Float in [-1, 1] {
                addWall(size: [0.08, 0.24, 1.36], position: [sign * 0.64, 0.10, 0],
                        material: wood, restitution: 0.43, visible: false)
                addWall(size: [1.2, 0.24, 0.08], position: [0, 0.10, sign * 0.64],
                        material: wood, restitution: 0.43, visible: false)
            }
            preparationFailed = false
            isReady = true
            resetPresentation()
        } catch {
            preparationFailed = true
        }
    }

    func prepareReflections() async {
        // Direct lights remain a usable fallback if environment generation fails.
        guard let environment = try? await TrayMaterials.studioEnvironment(),
              !Task.isCancelled else { return }
        let studio = Entity()
        studio.components.set(ImageBasedLightComponent(source: .single(environment), intensityExponent: 2))
        root.addChild(studio)
        root.components.set(ImageBasedLightReceiverComponent(imageBasedLight: studio))
    }

    private func addWall(size: SIMD3<Float>, position: SIMD3<Float>,
                         material: PhysicallyBasedMaterial, restitution: Float, friction: Float = 0.55,
                         visible: Bool = true) {
        let wall = ModelEntity()
        if visible {
            wall.model = ModelComponent(mesh: .generateBox(size: size, cornerRadius: 0.008),
                                        materials: [material])
        }
        let shape = ShapeResource.generateBox(size: size)
        wall.collision = CollisionComponent(shapes: [shape])
        wall.physicsBody = PhysicsBodyComponent(shapes: [shape], mass: 1,
            material: .generate(friction: friction, restitution: restitution), mode: .static)
        wall.position = position
        root.addChild(wall)
    }

    func roll(_ request: RollRequest) {
        guard isReady, request.configuration.kind == .d6 else { return }
        clearDice()
        self.request = request
        needsRetry = false
        tracker = CubeSettlement.Tracker()
        elapsed = 0
        let direction: Float = Bool.random() ? 1 : -1
        let scale = CubeSettlement.side / 1.04
        for index in 0..<request.configuration.count {
            let die = makeCube()
            let slot = Float(index) - Float(request.configuration.count - 1) / 2
            die.position = [direction * (slot * 1.37 + .random(in: -0.1...0.1)) * scale,
                            Float.random(in: 1.45...2.2) * scale,
                            direction * Float.random(in: 1.12...1.52) * scale]
            let u = Float.random(in: 0...1)
            let a = Float.random(in: 0...(2 * .pi))
            let b = Float.random(in: 0...(2 * .pi))
            die.orientation = simd_quatf(vector: [sqrt(1 - u) * sin(a), sqrt(1 - u) * cos(a),
                                                 sqrt(u) * sin(b), sqrt(u) * cos(b)])
            root.addChild(die)
            let velocity: SIMD3<Float> = [direction * Float.random(in: -0.1...2.5),
                                         .random(in: -1.3...0.15),
                                         -direction * Float.random(in: 4...6.6)]
            die.applyLinearImpulse(velocity * scale * 0.03, relativeTo: root)
            // I = m * side² / 6 for a cube. Angular speed is scale-independent.
            let inertia = 0.03 * CubeSettlement.side * CubeSettlement.side / 6
            let spin = SIMD3<Float>(.random(in: -14...14), .random(in: -14...14), .random(in: -14...14))
            die.applyAngularImpulse(spin * inertia, relativeTo: root)
            dice.append(die)
        }
    }

    private func makeCube() -> ModelEntity {
        let side = CubeSettlement.side
        let die = ModelEntity(mesh: cubeMesh ?? .generateBox(size: side, cornerRadius: 0.011),
                              materials: [TrayMaterials.ivory(), TrayMaterials.ink()])
        let shape = ShapeResource.generateBox(size: [side, side, side])
        die.collision = CollisionComponent(shapes: [shape])
        var body = PhysicsBodyComponent(shapes: [shape], mass: 0.03,
            // Reference-inspired energy retention; RealityKit still resolves each contact.
            material: .generate(friction: 0.8, restitution: 0.46), mode: .dynamic)
        body.isContinuousCollisionDetectionEnabled = true
        die.physicsBody = body
        die.physicsMotion = PhysicsMotionComponent()
        return die
    }

    func sample(elapsed delta: Double, session: RollSession) {
        guard let request else { return }
        guard case .rolling(let current) = session.phase, current.id == request.id else {
            self.request = nil
            return
        }
        elapsed += delta
        let snapshots = dice.compactMap { die -> CubeSettlement.Snapshot? in
            guard let motion = die.physicsMotion else { return nil }
            return .init(position: die.position, orientation: die.orientation.vector,
                         linearVelocity: motion.linearVelocity, angularVelocity: motion.angularVelocity)
        }
        let completeSnapshots = snapshots.count == request.configuration.count ? snapshots : []
        if let outcomes = tracker.update(completeSnapshots, elapsed: delta),
           let result = try? RollResult(configuration: request.configuration, outcomes: outcomes) {
            self.request = nil
            freezeDice()
            session.completeRoll(id: request.id, result: result)
        } else if tracker.stoppedWithoutResult || elapsed >= 8 {
            cancel(session: session)
            needsRetry = true
        }
    }

    func cancel(session: RollSession) {
        request = nil
        tracker = CubeSettlement.Tracker()
        freezeDice()
        session.cancelRoll()
    }

    private func freezeDice() {
        for die in dice { die.physicsBody?.mode = .static }
    }

    func resetPresentation(count: Int = 2, kind: DieKind = .d6) {
        guard request == nil else { return }
        clearDice()
        needsRetry = false
        guard isReady, kind == .d6 else { return }
        for index in 0..<count {
            let die = makeCube()
            die.physicsBody?.mode = .static
            die.position = [Float(index % 3 - 1) * 0.22, CubeSettlement.side / 2,
                            Float(index / 3) * 0.22 - 0.08]
            die.orientation = simd_quatf(angle: Float(index) * 0.45 + 0.2, axis: [0, 1, 0])
            root.addChild(die)
            dice.append(die)
        }
    }

    private func clearDice() {
        for die in dice { die.removeFromParent() }
        dice.removeAll()
    }
}
