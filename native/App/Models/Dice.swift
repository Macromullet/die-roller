/// Stable identifiers shared with the reference application.
nonisolated enum DieKind: String, CaseIterable, Sendable {
    case d6, color, d8, d10, d12, d20

    // D20 stays modeled for saved results and tests, but is deferred until its
    // natural settling behavior is reliable without visible recovery nudges.
    var isAvailable: Bool { self != .d20 }
    static var availableCases: [DieKind] { allCases.filter(\.isAvailable) }

    var sides: Int {
        switch self {
        case .d6, .color: 6
        case .d8: 8
        case .d10: 10
        case .d12: 12
        case .d20: 20
        }
    }
}

/// Raw values preserve the reference cube's +X, +Y, +Z, -X, -Y, -Z order.
nonisolated enum DieColor: Int, CaseIterable, Sendable {
    case orange, pink, yellow, blue, green, red
}

nonisolated enum RollValidationError: Error, Equatable {
    case invalidCount
    case outcomeCountMismatch
    case invalidOutcome
}

nonisolated struct RollConfiguration: Equatable, Sendable {
    let kind: DieKind
    let count: Int

    init(kind: DieKind = .d6, count: Int = 2) throws {
        guard (1...5).contains(count) else {
            throw RollValidationError.invalidCount
        }
        self.kind = kind
        self.count = count
    }
}

nonisolated enum DieOutcome: Equatable, Sendable {
    case number(Int)
    case color(DieColor)
}

/// Validated, ordered outcomes of a completed physical roll.
nonisolated struct RollResult: Equatable, Sendable {
    let configuration: RollConfiguration
    let outcomes: [DieOutcome]

    init(configuration: RollConfiguration, outcomes: [DieOutcome]) throws {
        guard outcomes.count == configuration.count else {
            throw RollValidationError.outcomeCountMismatch
        }
        for outcome in outcomes {
            switch (configuration.kind, outcome) {
            case (.color, .color):
                break
            case (.color, .number), (_, .color):
                throw RollValidationError.invalidOutcome
            case (_, .number(let value)):
                guard (1...configuration.kind.sides).contains(value) else {
                    throw RollValidationError.invalidOutcome
                }
            }
        }
        self.configuration = configuration
        self.outcomes = outcomes
    }

    var total: Int? {
        guard configuration.kind != .color else { return nil }
        return outcomes.reduce(0) { sum, outcome in
            if case .number(let value) = outcome { return sum + value }
            return sum
        }
    }
}
