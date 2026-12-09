import Foundation

/// Decodes the reference history representation into validated domain values.
/// Storage access, record identity and native schema versioning belong to the store.
nonisolated enum HistoryDecoder {
    static func decode(_ data: Data?) -> [RollResult] {
        guard let data,
              let history = try? JSONDecoder().decode(History.self, from: data) else {
            return []
        }
        return history.results
    }

    private struct History: Decodable {
        let results: [RollResult]

        init(from decoder: any Decoder) throws {
            var entries = try decoder.unkeyedContainer()
            var valid: [RollResult] = []
            while !entries.isAtEnd && valid.count < 6 {
                // superDecoder consumes one complete entry even when its fields are invalid.
                let entryDecoder = try entries.superDecoder()
                if let entry = try? Entry(from: entryDecoder),
                   let result = entry.result {
                    valid.append(result)
                }
            }
            results = valid
        }
    }

    private struct Entry: Decodable {
        let kind: DieKind
        let values: [Int]

        private enum CodingKeys: String, CodingKey {
            case type, values
        }

        init(from decoder: any Decoder) throws {
            let single = try decoder.singleValueContainer()
            if let legacyValues = try? single.decode([Int].self) {
                kind = .d6
                values = legacyValues
            } else {
                let fields = try decoder.container(keyedBy: CodingKeys.self)
                let rawKind = try fields.decode(String.self, forKey: .type)
                guard let kind = DieKind(rawValue: rawKind) else {
                    throw DecodingError.dataCorruptedError(
                        forKey: .type, in: fields, debugDescription: "Unknown die type")
                }
                self.kind = kind
                values = try fields.decode([Int].self, forKey: .values)
            }
        }

        var result: RollResult? {
            guard let configuration = try? RollConfiguration(kind: kind, count: values.count) else {
                return nil
            }
            var outcomes: [DieOutcome] = []
            for value in values {
                if kind == .color {
                    guard let color = DieColor(rawValue: value) else { return nil }
                    outcomes.append(.color(color))
                } else {
                    outcomes.append(.number(value))
                }
            }
            return try? RollResult(configuration: configuration, outcomes: outcomes)
        }
    }
}
