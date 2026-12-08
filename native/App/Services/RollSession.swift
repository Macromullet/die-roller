import Foundation
import Observation

nonisolated struct RollRequest: Equatable, Sendable {
    let id: UUID
    let configuration: RollConfiguration
}

nonisolated enum RollPhase: Equatable, Sendable {
    case ready
    case rolling(RollRequest)
    case completed(RollResult)
}

nonisolated struct RollRecord: Identifiable, Equatable, Sendable {
    let id: UUID
    let result: RollResult
}

/// Shared by windows; persistence will be added at the storage milestone.
@MainActor @Observable
final class RollHistory {
    private(set) var records: [RollRecord] = []

    func append(_ result: RollResult) {
        records.insert(RollRecord(id: UUID(), result: result), at: 0)
        records = Array(records.prefix(6))
    }

    func clear() {
        records.removeAll()
    }
}

/// Owns semantic UI state, never individual physics-frame transforms.
@MainActor @Observable
final class RollSession {
    private var kind: DieKind = .d6
    private var count = 2
    private(set) var phase: RollPhase = .ready
    let history: RollHistory

    init(history: RollHistory) {
        self.history = history
    }

    // Computed properties provide key-path bindings while keeping command guards
    // inside the model, so a disabled control is not our only line of defense.
    var selectedKind: DieKind {
        get { kind }
        set {
            guard !isRolling, newValue != kind else { return }
            kind = newValue
            phase = .ready
        }
    }

    var selectedCount: Int {
        get { count }
        set {
            guard !isRolling else { return }
            let bounded = min(5, max(1, newValue))
            guard bounded != count else { return }
            count = bounded
            phase = .ready
        }
    }

    var isRolling: Bool {
        if case .rolling = phase { return true }
        return false
    }

    func beginRoll() -> RollRequest? {
        guard !isRolling,
              let configuration = try? RollConfiguration(kind: kind, count: count) else {
            return nil
        }
        let request = RollRequest(id: UUID(), configuration: configuration)
        phase = .rolling(request)
        return request
    }

    /// A delayed callback must match both the active request and its configuration.
    @discardableResult
    func completeRoll(id: UUID, result: RollResult) -> Bool {
        guard case .rolling(let request) = phase,
              request.id == id, request.configuration == result.configuration else {
            return false
        }
        phase = .completed(result)
        history.append(result)
        return true
    }

    func resetCurrentRoll() {
        phase = .ready
    }

    func cancelRoll() {
        guard isRolling else { return }
        phase = .ready
    }
}
