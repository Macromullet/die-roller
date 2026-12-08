import Foundation
import Testing

private final class HistoryFixtureToken {}

private struct HistoryFixture: Decodable {
    let schemaVersion: Int
    let cases: [Sample]

    struct Sample: Decodable {
        let id: String
        let stored: String?
        let storageThrows: Bool?
        let expected: [Record]
    }

    struct Record: Decodable {
        let type: String
        let values: [Int]

        func result() throws -> RollResult {
            let kind = try #require(DieKind(rawValue: type))
            let outcomes: [DieOutcome] = try values.map { value in
                if kind == .color {
                    return .color(try #require(DieColor(rawValue: value)))
                }
                return .number(value)
            }
            return try RollResult(configuration: RollConfiguration(kind: kind, count: values.count),
                                  outcomes: outcomes)
        }
    }
}

struct HistoryDecoderTests {
    @Test func matchesUnmodifiedReferenceLoader() throws {
        let url = try #require(Bundle(for: HistoryFixtureToken.self)
            .url(forResource: "history-loading", withExtension: "json"))
        let fixture = try JSONDecoder().decode(HistoryFixture.self, from: Data(contentsOf: url))
        #expect(fixture.schemaVersion == 1)
        #expect(fixture.cases.count == 23)
        #expect(Set(fixture.cases.map(\.id)).count == 23)
        for sample in fixture.cases {
            // A store that cannot read its data supplies nil to this pure decoder.
            let data = sample.storageThrows == true ? nil : sample.stored?.data(using: .utf8)
            let results = HistoryDecoder.decode(data)
            let expected = try sample.expected.map { try $0.result() }
            #expect(results == expected, Comment(rawValue: sample.id))
        }
    }

    @Test func filtersBeforeTakingSixAndPreservesOrder() {
        let json = #"[null,{},[],false,"bad",{"type":"d6","values":[9]},[1],[2],[3],[4],[5],[6],[1]]"#
        let results = HistoryDecoder.decode(Data(json.utf8))
        #expect(results.map(\.total) == [1, 2, 3, 4, 5, 6])
    }

    @Test func keepsDuplicateRollsAsSeparateEntries() {
        let results = HistoryDecoder.decode(Data("[[3],[3]]".utf8))
        #expect(results.count == 2)
        #expect(results.map(\.total) == [3, 3])
    }

    @Test func malformedDocumentDoesNotReturnPartialHistory() {
        #expect(HistoryDecoder.decode(Data("[[1],[2],".utf8)).isEmpty)
        #expect(HistoryDecoder.decode(nil).isEmpty)
        #expect(HistoryDecoder.decode(Data([0xFF, 0xFE, 0xFF])).isEmpty)
    }

    @Test func doesNotCoerceBooleansStringsOrFractionalNumbers() {
        let json = #"[[true],["1"],[1.5],[1,null],[1]]"#
        let results = HistoryDecoder.decode(Data(json.utf8))
        #expect(results.count == 1)
        #expect(results.first?.total == 1)
    }
}
