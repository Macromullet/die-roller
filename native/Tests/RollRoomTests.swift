import Testing
// Dice.swift links to the app's domain source for host-independent tests.

struct RollRoomTests {
    @Test func defaultsMatchReference() throws {
        let configuration = try RollConfiguration()
        #expect(configuration.kind == .d6)
        #expect(configuration.count == 2)
    }

    @Test(arguments: DieKind.allCases, 1...5)
    func acceptsAllSupportedConfigurations(kind: DieKind, count: Int) throws {
        let configuration = try RollConfiguration(kind: kind, count: count)
        #expect(configuration.kind == kind)
        #expect(configuration.count == count)
    }

    @Test(arguments: [Int.min, -1, 0, 6, Int.max])
    func rejectsInvalidCounts(count: Int) {
        #expect(throws: RollValidationError.invalidCount) {
            try RollConfiguration(count: count)
        }
    }

    @Test(arguments: [DieKind.d6, .d8, .d10, .d12, .d20])
    func numberedResultsValidateRangesAndSum(kind: DieKind) throws {
        let configuration = try RollConfiguration(kind: kind, count: 2)
        let result = try RollResult(configuration: configuration,
                                    outcomes: [.number(1), .number(kind.sides)])
        #expect(result.total == 1 + kind.sides)
        #expect(result.outcomes == [.number(1), .number(kind.sides)])
        for value in [0, -1, kind.sides + 1] {
            #expect(throws: RollValidationError.invalidOutcome) {
                try RollResult(configuration: configuration,
                               outcomes: [.number(1), .number(value)])
            }
        }
        #expect(throws: RollValidationError.invalidOutcome) {
            try RollResult(configuration: configuration,
                           outcomes: [.number(1), .color(.orange)])
        }
    }

    @Test(arguments: DieColor.allCases)
    func colorsHaveNoTotal(color: DieColor) throws {
        let configuration = try RollConfiguration(kind: .color, count: 1)
        let result = try RollResult(configuration: configuration, outcomes: [.color(color)])
        #expect(result.total == nil)
        #expect(result.outcomes == [.color(color)])
        #expect(throws: RollValidationError.invalidOutcome) {
            try RollResult(configuration: configuration, outcomes: [.number(1)])
        }
    }

    @Test(arguments: [0, 1, 3, 6])
    func rejectsWrongOutcomeCount(count: Int) throws {
        let configuration = try RollConfiguration()
        #expect(throws: RollValidationError.outcomeCountMismatch) {
            try RollResult(configuration: configuration,
                           outcomes: Array(repeating: .number(1), count: count))
        }
    }

    @Test func resultOwnsItsOutcomeValues() throws {
        var outcomes: [DieOutcome] = [.number(3), .number(6)]
        let result = try RollResult(configuration: RollConfiguration(), outcomes: outcomes)
        outcomes[0] = .number(1)
        #expect(result.outcomes == [.number(3), .number(6)])
        #expect(result.total == 9)
    }
}
