import Foundation
import Observation
import Testing

@MainActor
struct RollSessionTests {
    private func result(for request: RollRequest, value: Int = 1) throws -> RollResult {
        let outcome: DieOutcome = request.configuration.kind == .color ? .color(.orange) : .number(value)
        return try RollResult(configuration: request.configuration,
                              outcomes: Array(repeating: outcome, count: request.configuration.count))
    }

    @Test func modeResetPreservesSelectionsAndHistoryAndRejectsOldCompletion() throws {
        let session = RollSession(history: RollHistory())
        session.selectedCount = 3
        let completed = try #require(session.beginRoll())
        let value = try result(for: completed)
        session.completeRoll(id: completed.id, result: value)
        session.resetCurrentRoll()
        #expect(session.phase == .ready)
        #expect(session.selectedCount == 3)
        #expect(session.history.records.count == 1)
        let pending = try #require(session.beginRoll())
        session.resetCurrentRoll()
        #expect(!session.completeRoll(id: pending.id, result: value))
        #expect(session.history.records.count == 1)
    }

    @Test func startsReadyAndGuardsSelectionsDuringRoll() throws {
        let session = RollSession(history: RollHistory())
        #expect(session.phase == .ready)
        #expect(session.selectedKind == .d6)
        #expect(session.selectedCount == 2)
        let request = try #require(session.beginRoll())
        let defaults = try RollConfiguration()
        #expect(request.configuration == defaults)
        #expect(session.isRolling)
        #expect(session.beginRoll() == nil)
        session.selectedKind = .d20
        session.selectedCount = 5
        #expect(session.selectedKind == .d6)
        #expect(session.selectedCount == 2)
    }

    @Test func completesOnlyOnce() throws {
        let history = RollHistory()
        let session = RollSession(history: history)
        let request = try #require(session.beginRoll())
        let result = try result(for: request, value: 4)
        #expect(session.completeRoll(id: request.id, result: result))
        #expect(session.phase == .completed(result))
        #expect(history.records.count == 1)
        #expect(!session.completeRoll(id: request.id, result: result))
        #expect(history.records.count == 1)
    }

    @Test func rejectsWrongConfigurationAndStaleRequests() throws {
        let history = RollHistory()
        let session = RollSession(history: history)
        let first = try #require(session.beginRoll())
        let wrong = try RollResult(configuration: RollConfiguration(kind: .d20, count: 2),
                                   outcomes: [.number(1), .number(1)])
        #expect(!session.completeRoll(id: first.id, result: wrong))
        #expect(session.isRolling)
        session.cancelRoll()
        let second = try #require(session.beginRoll())
        #expect(second.id != first.id)
        #expect(!session.completeRoll(id: first.id, result: try result(for: first)))
        #expect(session.phase == .rolling(second))
        #expect(history.records.isEmpty)
        #expect(session.completeRoll(id: second.id, result: try result(for: second)))
    }

    @Test func cancellationRecordsNothing() throws {
        let session = RollSession(history: RollHistory())
        let request = try #require(session.beginRoll())
        session.cancelRoll()
        #expect(session.phase == .ready)
        #expect(!session.completeRoll(id: request.id, result: try result(for: request)))
        #expect(session.history.records.isEmpty)
    }

    @Test func selectionResetsResultButPreservesHistory() throws {
        let session = RollSession(history: RollHistory())
        let request = try #require(session.beginRoll())
        session.completeRoll(id: request.id, result: try result(for: request))
        session.selectedKind = .color
        #expect(session.phase == .ready)
        #expect(session.history.records.count == 1)
        session.selectedCount = Int.max
        #expect(session.selectedCount == 5)
        session.selectedCount = Int.min
        #expect(session.selectedCount == 1)
    }

    @Test func clearDuringRollAllowsOnlyNewCompletion() throws {
        let history = RollHistory()
        let session = RollSession(history: history)
        let first = try #require(session.beginRoll())
        session.completeRoll(id: first.id, result: try result(for: first))
        let second = try #require(session.beginRoll())
        history.clear()
        #expect(session.phase == .rolling(second))
        #expect(history.records.isEmpty)
        session.completeRoll(id: second.id, result: try result(for: second, value: 3))
        #expect(history.records.map(\.result.total) == [6])
    }

    @Test func sharedHistoryKeepsSixInCompletionOrderWithUniqueIDs() throws {
        let history = RollHistory()
        let firstWindow = RollSession(history: history)
        let secondWindow = RollSession(history: history)
        firstWindow.selectedKind = .d20
        secondWindow.selectedCount = 1
        let pending = try #require(secondWindow.beginRoll())
        for value in 1...7 {
            let request = try #require(firstWindow.beginRoll())
            firstWindow.completeRoll(id: request.id, result: try result(for: request, value: value))
        }
        #expect(history.records.map(\.result.total) == [14, 12, 10, 8, 6, 4])
        #expect(secondWindow.phase == .rolling(pending))
        secondWindow.completeRoll(id: pending.id, result: try result(for: pending, value: 4))
        #expect(history.records.map(\.result.total) == [4, 14, 12, 10, 8, 6])
        #expect(Set(history.records.map(\.id)).count == 6)
        #expect(secondWindow.selectedKind == .d6)
        #expect(firstWindow.selectedCount == 2)
    }

    @Test func duplicateResultsHaveDistinctRowIdentity() throws {
        let history = RollHistory()
        let session = RollSession(history: history)
        for _ in 0..<2 {
            let request = try #require(session.beginRoll())
            session.completeRoll(id: request.id, result: try result(for: request))
        }
        #expect(history.records[0].result == history.records[1].result)
        #expect(history.records[0].id != history.records[1].id)
        history.clear()
        #expect(!session.isRolling)
        if case .completed = session.phase {} else {
            Issue.record("Clearing history must preserve the current result")
        }
    }
}
