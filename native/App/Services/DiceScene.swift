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
    @ObservationIgnored private(set) var root = Entity()
    @ObservationIgnored let motionSource = DeviceMotionSource()
    private(set) var mode: TrayMode = .standard
    private(set) var motionUnavailable = false
    private(set) var faceUp = false
    private(set) var shouldSuggestLayingFlat = false
    @ObservationIgnored private var flatPlacementHint = FlatPlacementHint()
    @ObservationIgnored private var pushedDice: Set<ObjectIdentifier> = []
    var supportsInteractiveMode: Bool {
        #if DEBUG && targetEnvironment(simulator)
        // Layout verification only: no synthetic motion or roll results.
        if ProcessInfo.processInfo.arguments.contains("--preview-interactive-box") { return true }
        #endif
        return motionSource.isAvailable
    }
    @ObservationIgnored private var enclosure = Entity()
    @ObservationIgnored private var trayParts: [Entity] = []
    @ObservationIgnored private var woodFrame: ModelEntity?
    @ObservationIgnored private var feltFloor: ModelEntity?
    @ObservationIgnored private var trayScale = SIMD3<Float>(repeating: 1)
    @ObservationIgnored private var viewport = TrayViewport(width: 1, height: 1)
    @ObservationIgnored private var viewportPoints = SIMD2<Float>(repeating: 1)
    @ObservationIgnored private var viewportOrigin = SIMD2<Float>.zero
    @ObservationIgnored private var camera: PerspectiveCamera?
    @ObservationIgnored private var motionPolicy = DeviceMotionPolicy()
    @ObservationIgnored private var timeSinceMotion: Double = 0
    @ObservationIgnored private var lastGravity = SIMD3<Float>(0, -6.5, 0)
    private(set) var isReady = false
    private(set) var needsRetry = false
    @ObservationIgnored private var dice: [ModelEntity] = []
    @ObservationIgnored private var request: RollRequest?
    @ObservationIgnored private var tracker = CubeSettlement.Tracker()
    @ObservationIgnored private var elapsed: Double = 0
    @ObservationIgnored private var templates: [DieKind: ModelEntity] = [:]
    private(set) var preparationFailed = false

    func prepare() {
        // Each RealityView owns a fresh entity tree. Reusing an entity while the
        // previous RealityView is being removed can detach it from its new scene.
        isReady = false
        root = Entity()
        enclosure = Entity()
        trayParts = []
        trayScale = .init(repeating: 1)
        dice = []
        do {
            templates = [:]
            for kind in DieKind.availableCases {
                let die: ModelEntity
                let shape: ShapeResource
                if let geometry = DieShapeCatalog.shape(for: kind) {
                    die = try PolyhedralDieRenderer.make(geometry)
                    shape = ShapeResource.generateConvex(from: geometry.collisionVertices)
                } else {
                    die = ModelEntity(mesh: try ArtisanDiceMesh.make(kind: kind), materials:
                        kind == .color ? PolyhedralDieRenderer.colorMaterials() : [TrayMaterials.ivory(), TrayMaterials.ink()])
                    shape = .generateBox(size: .init(repeating: CubeSettlement.side))
                }
                die.collision = CollisionComponent(shapes: [shape])
                var body = PhysicsBodyComponent(shapes: [shape], mass: 0.03,
                    material: .generate(friction: 0.8, restitution: 0.46), mode: .dynamic)
                body.isContinuousCollisionDetectionEnabled = true
                die.physicsBody = body
                die.physicsMotion = PhysicsMotionComponent()
                templates[kind] = die
            }
            let wood = try TrayMaterials.wood()
            let felt = try TrayMaterials.felt()
            let camera = PerspectiveCamera()
            self.camera = camera
            camera.camera.fieldOfViewInDegrees = 42
            camera.camera.fieldOfViewOrientation = .vertical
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
            woodFrame = frame
            trayParts.append(frame)
            let inlay = ModelEntity(mesh: try TrayFrameMesh.make(outer: 0.643, inner: 0.637,
                bottom: 0.2201, top: 0.221, bevel: 0.0003), materials: [TrayMaterials.brass()])
            root.addChild(inlay)
            trayParts.append(inlay)
            // Felt surface stays at y = 0, preserving the settlement coordinate system.
            feltFloor = addWall(size: [1.2, 0.03, 1.2], position: [0, -0.015, 0], material: felt,
                    restitution: 0.29, friction: 0.9)
            for sign: Float in [-1, 1] {
                addWall(size: [0.08, 0.24, 1.36], position: [sign * 0.64, 0.10, 0],
                        material: wood, restitution: 0.43, visible: false)
                addWall(size: [1.2, 0.24, 0.08], position: [0, 0.10, sign * 0.64],
                        material: wood, restitution: 0.43, visible: false)
            }
            prepareEnclosure()
            if mode == .interactive {
                enclosure.isEnabled = true
                applyViewport()
            }
            preparationFailed = false
            isReady = true
            resetPresentation()
        } catch {
            preparationFailed = true
        }
    }

    private func prepareEnclosure() {
        func barrier(size: SIMD3<Float>, position: SIMD3<Float>) {
            let entity = ModelEntity()
            let shape = ShapeResource.generateBox(size: size)
            entity.collision = CollisionComponent(shapes: [shape])
            entity.physicsBody = PhysicsBodyComponent(shapes: [shape], mass: 1,
                material: .generate(friction: 0.7, restitution: 0.3), mode: .static)
            entity.position = position
            enclosure.addChild(entity)
            trayParts.append(entity)
        }
        barrier(size: [1.36, 0.04, 1.36], position: [0, 1.62, 0])
        for sign: Float in [-1, 1] {
            barrier(size: [0.08, 1.4, 1.36], position: [sign * 0.64, 0.92, 0])
            barrier(size: [1.2, 1.4, 0.08], position: [0, 0.92, sign * 0.64])
        }
        enclosure.isEnabled = false
        root.addChild(enclosure)
    }

    func setMode(_ newMode: TrayMode, session: RollSession) {
        guard newMode != mode, isReady,
              newMode == .standard || supportsInteractiveMode else { return }
        motionSource.stop()
        cancel(session: session)
        session.resetCurrentRoll()
        mode = newMode
        enclosure.isEnabled = newMode == .interactive
        motionPolicy = DeviceMotionPolicy()
        motionUnavailable = false
        faceUp = false
        flatPlacementHint = FlatPlacementHint()
        shouldSuggestLayingFlat = false
        timeSinceMotion = 0
        setGravity([0, -6.5, 0])
        if newMode == .interactive {
            applyViewport()
        } else {
            resizeTray(to: .init(repeating: 1))
            camera?.look(at: [0, 0.02, 0], from: [0, 2, 1.35], relativeTo: nil)
        }
        resetPresentation(count: session.selectedCount, kind: session.selectedKind)
        startMotion()
    }

    func updateViewport(width: Double, height: Double, origin: SIMD2<Float>, session: RollSession) {
        guard width.isFinite, height.isFinite, width > 0, height > 0 else { return }
        viewportPoints = [Float(width), Float(height)]
        viewportOrigin = origin
        let next = TrayViewport(width: width, height: height)
        guard mode == .interactive, next != viewport else { return }
        // A resized container must not sweep its walls through moving dice or score
        // a throw made in the old geometry. Recorded history remains intact.
        cancel(session: session)
        session.resetCurrentRoll()
        viewport = next
        motionPolicy = DeviceMotionPolicy()
        applyViewport()
        resetPresentation(count: session.selectedCount, kind: session.selectedKind)
    }

    private func applyViewport() {
        resizeTray(to: viewport.scale)
        camera?.look(at: .zero, from: [0, viewport.cameraHeight, 0],
                     upVector: [0, 0, -1], relativeTo: nil)
    }

    private func resizeTray(to scale: SIMD3<Float>) {
        let ratio = scale / trayScale
        for part in trayParts {
            part.position *= ratio
            part.scale *= ratio
        }
        trayScale = scale
        if let mesh = try? TrayFrameMesh.make(textureScale: [scale.x, scale.z]) {
            woodFrame?.model?.mesh = mesh
        }
        if var material = feltFloor?.model?.materials.first as? PhysicallyBasedMaterial {
            // Applies to both the color and normal textures so fibers stay aligned.
            material.textureCoordinateTransform.scale = [scale.x, scale.z]
            feltFloor?.model?.materials = [material]
        }
    }

    func startMotion() {
        guard mode == .interactive else { return }
        motionPolicy = DeviceMotionPolicy()
        timeSinceMotion = 0
        motionUnavailable = false
        motionSource.start()
    }

    func stopMotion(session: RollSession) {
        motionSource.stop()
        motionPolicy = DeviceMotionPolicy()
        cancel(session: session)
    }

    private func setGravity(_ gravity: SIMD3<Float>) {
        var simulation = root.components[PhysicsSimulationComponent.self] ?? PhysicsSimulationComponent()
        simulation.gravity = gravity
        root.components.set(simulation)
        lastGravity = gravity
    }

    private func sampleInteractive(elapsed delta: Double, session: RollSession) {
        timeSinceMotion += delta
        if motionUnavailable { motionPolicy = DeviceMotionPolicy() }
        guard let sample = motionSource.latest(), let response = motionPolicy.update(sample) else {
            if timeSinceMotion > 0.25 {
                if !motionUnavailable { cancel(session: session) }
                motionUnavailable = true
            }
            return
        }
        motionUnavailable = false
        timeSinceMotion = 0
        faceUp = response.isFaceUpAndStill
        flatPlacementHint.update(gravityZ: sample.gravity.z)
        shouldSuggestLayingFlat = flatPlacementHint.isVisible

        if request == nil, response.shouldBeginRoll {
            request = session.beginRoll()
            tracker = CubeSettlement.Tracker()
            needsRetry = false
        }
        let gravityChange = response.gravity - lastGravity
        setGravity(response.gravity)
        for die in dice {
            if die.physicsBody?.mode != .dynamic { die.physicsBody?.mode = .dynamic }
            // Shake acceleration is opposite the box's translation. The small
            // gravity-change impulse wakes sleeping bodies when the box tilts.
            let acceleration = response.shakeAcceleration + gravityChange
            if simd_length(acceleration) > 0.01 {
                die.applyLinearImpulse(acceleration * response.impulseDuration * 0.03, relativeTo: root)
            }
        }
        guard let request else { return }
        if !response.isFaceUpAndStill {
            tracker = CubeSettlement.Tracker()
            return
        }
        let snapshots = snapshots()
        guard snapshots.count == request.configuration.count else {
            tracker = CubeSettlement.Tracker()
            return
        }
        if let outcomes = tracker.update(snapshots, elapsed: delta, kind: request.configuration.kind, halfExtents: viewport.halfExtents),
           let result = try? RollResult(configuration: request.configuration, outcomes: outcomes) {
            self.request = nil
            motionPolicy.markRecorded(sample)
            session.completeRoll(id: request.id, result: result)
        } else if tracker.stoppedWithoutResult {
            self.request = nil
            motionPolicy.markRecorded(sample)
            session.cancelRoll()
            needsRetry = true
        }
    }

    func beginFingerPush() {
        pushedDice.removeAll()
    }

    func pushDice(from start: SIMD2<Float>, to end: SIMD2<Float>, elapsed: Double, session: RollSession) {
        guard mode == .interactive, isReady else { return }
        for die in dice where !pushedDice.contains(ObjectIdentifier(die)) {
            guard let hit = FingerPush.hit(from: (start - viewportOrigin) / viewportPoints,
                                           to: (end - viewportOrigin) / viewportPoints, elapsed: elapsed,
                                           diePosition: die.position, viewport: viewport) else { continue }
            if request == nil {
                guard let next = session.beginRoll() else { return }
                request = next
                tracker = CubeSettlement.Tracker()
                needsRetry = false
            }
            pushedDice.insert(ObjectIdentifier(die))
            die.physicsBody?.mode = .dynamic
            let impulse = hit.velocityChange * 0.03
            die.applyLinearImpulse(impulse, relativeTo: root)
            die.applyAngularImpulse(simd_cross(hit.contactOffset, impulse), relativeTo: root)
        }
    }

    private func snapshots() -> [CubeSettlement.Snapshot] {
        dice.compactMap { die in
            guard let motion = die.physicsMotion else { return nil }
            return .init(position: die.position, orientation: die.orientation.vector,
                         linearVelocity: motion.linearVelocity, angularVelocity: motion.angularVelocity)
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

    @discardableResult
    private func addWall(size: SIMD3<Float>, position: SIMD3<Float>,
                         material: PhysicallyBasedMaterial, restitution: Float, friction: Float = 0.55,
                         visible: Bool = true) -> ModelEntity {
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
        trayParts.append(wall)
        return wall
    }

    func roll(_ request: RollRequest) {
        guard isReady, mode == .standard, request.configuration.kind.isAvailable else { return }
        clearDice()
        self.request = request
        needsRetry = false
        tracker = CubeSettlement.Tracker()
        elapsed = 0
        let direction: Float = Bool.random() ? 1 : -1
        for index in 0..<request.configuration.count {
            guard let die = templates[request.configuration.kind]?.clone(recursive: true) else { continue }
            // Separate bounding spheres at launch, including five larger dice.
            // Starting interpenetrating bodies can make the solver eject a die.
            let row = index / 3
            let rowCount = min(3, request.configuration.count - row * 3)
            let column = Float(index % 3) - Float(rowCount - 1) / 2
            die.position = [direction * column * 0.34 + .random(in: -0.01...0.01),
                            .random(in: 0.18...0.23),
                            direction * (0.22 - Float(row) * 0.34) + .random(in: -0.01...0.01)]
            let u = Float.random(in: 0...1)
            let a = Float.random(in: 0...(2 * .pi))
            let b = Float.random(in: 0...(2 * .pi))
            die.orientation = simd_quatf(vector: [sqrt(1 - u) * sin(a), sqrt(1 - u) * cos(a),
                                                 sqrt(u) * sin(b), sqrt(u) * cos(b)])
            // Set the initial motion before inserting the body into the simulation.
            // Each die rises another 15–37 cm, with a gentle drift toward the center.
            let velocity = SIMD3<Float>(-die.position.x * 0.6 + .random(in: -0.10...0.10),
                                        .random(in: 1.4...2.2),
                                        -die.position.z * 0.6 + .random(in: -0.15...0.15))
            let spin = SIMD3<Float>(.random(in: -12...12), .random(in: -12...12), .random(in: -12...12))
            die.physicsMotion = PhysicsMotionComponent(linearVelocity: velocity, angularVelocity: spin)
            root.addChild(die)
            dice.append(die)
        }
    }

    func sample(elapsed delta: Double, session: RollSession) {
        if mode == .interactive {
            sampleInteractive(elapsed: delta, session: session)
            return
        }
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
        if let outcomes = tracker.update(completeSnapshots, elapsed: delta, kind: request.configuration.kind),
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
        guard isReady else { return }
        for index in 0..<count {
            guard let die = templates[kind]?.clone(recursive: true) else { continue }
            die.physicsBody?.mode = .static
            die.position = [Float(index % 3 - 1) * 0.28, CubeSettlement.side / 2,
                            Float(index / 3) * 0.28 - 0.14]
            let face = DieCatalog.faces(for: kind)[index % kind.sides]
            die.orientation = simd_quatf(angle: Float(index) * 0.45 + 0.2, axis: [0, 1, 0]) *
                simd_quatf(from: SIMD3<Float>(face.normal), to: [0, 1, 0])
            die.position.y = CubeSettlement.restingHeight(kind: kind, orientation: die.orientation)
            root.addChild(die)
            dice.append(die)
        }
    }

    private func clearDice() {
        for die in dice { die.removeFromParent() }
        dice.removeAll()
    }
}
