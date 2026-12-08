import Foundation
import simd
import Testing

private final class FixtureBundleToken {}

private struct ScoringFixture: Decodable {
    let schemaVersion: Int
    let quaternionOrder: String
    let upAxis: String
    let cases: [Sample]

    struct Sample: Decodable {
        let id: String
        let kind: String
        let quaternion: [Double]
        let faceIndex: Int
        let value: Int
        let alignment: Double
    }

    static func load() throws -> Self {
        let url = try #require(Bundle(for: FixtureBundleToken.self)
            .url(forResource: "dice-scoring", withExtension: "json"))
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }
}

struct FaceScoringTests {
    @Test func matchesReferenceForEveryFaceAndCombinedRotations() throws {
        let fixture = try ScoringFixture.load()
        #expect(fixture.schemaVersion == 1)
        #expect(fixture.quaternionOrder == "xyzw")
        #expect(fixture.upAxis == "+Y")
        #expect(fixture.cases.count == 254)
        #expect(Set(fixture.cases.map(\.id)).count == fixture.cases.count)
        for sample in fixture.cases {
            let kind = try #require(DieKind(rawValue: sample.kind))
            #expect(sample.quaternion.count == 4)
            guard sample.quaternion.count == 4 else { continue }
            let q = sample.quaternion
            let reading = try #require(FaceScoring.read(
                kind: kind, orientation: SIMD4(q[0], q[1], q[2], q[3])))
            #expect(reading.faceIndex == sample.faceIndex, Comment(rawValue: sample.id))
            #expect(abs(reading.alignment - sample.alignment) < 1e-7,
                    Comment(rawValue: sample.id))
            if kind == .color {
                let color = try #require(DieColor(rawValue: sample.value))
                #expect(reading.outcome == .color(color), Comment(rawValue: sample.id))
            } else {
                #expect(reading.outcome == .number(sample.value), Comment(rawValue: sample.id))
            }
        }
        for kind in DieKind.allCases {
            let faceCases = fixture.cases.filter {
                $0.kind == kind.rawValue && $0.id.contains("/face-")
            }
            #expect(faceCases.count == kind.sides)
            #expect(Set(faceCases.map(\.faceIndex)).count == kind.sides)
        }
    }

    @Test(arguments: DieKind.allCases)
    func catalogContainsEveryLegalFace(kind: DieKind) throws {
        let faces = DieCatalog.faces(for: kind)
        #expect(faces.count == kind.sides)
        for face in faces {
            #expect(abs(simd_length(face.normal) - 1) < 1e-7)
            _ = try RollResult(configuration: RollConfiguration(kind: kind, count: 1),
                               outcomes: [face.outcome])
        }
        if kind != .color {
            let numbers = faces.compactMap { face -> Int? in
                if case .number(let value) = face.outcome { return value }
                return nil
            }
            #expect(numbers.sorted() == Array(1...kind.sides))
        }
    }

    @Test func uprightCubePreservesOriginalFaceAndColor() throws {
        let q = SIMD4<Double>(0, 0, 0, 1)
        let numbered = try #require(FaceScoring.read(kind: .d6, orientation: q))
        let colored = try #require(FaceScoring.read(kind: .color, orientation: q))
        #expect(numbered.faceIndex == 1)
        #expect(numbered.outcome == .number(1))
        #expect(colored.outcome == .color(.pink))
        #expect(numbered.isFaceUp)
    }

    @Test func quaternionScaleAndSignDoNotChangeOrientation() throws {
        let q = simd_quatd(angle: 0.37, axis: simd_normalize(SIMD3<Double>(1, 2, 3))).vector
        let baseline = try #require(FaceScoring.read(kind: .d20, orientation: q))
        for scale in [-1.0, 2.0, 1e200, 1e-200] {
            let reading = try #require(FaceScoring.read(kind: .d20, orientation: q * scale))
            #expect(reading.faceIndex == baseline.faceIndex)
            #expect(abs(reading.alignment - baseline.alignment) < 1e-12)
        }
    }

    @Test func invalidOrientationsProduceNoResult() {
        for q in [SIMD4<Double>.zero, SIMD4(.nan, 0, 0, 1),
                  SIMD4(0, .infinity, 0, 1), SIMD4(0, 0, 0, -.infinity)] {
            #expect(FaceScoring.read(kind: .d6, orientation: q) == nil)
        }
    }

    @Test func tiltedCubeIsNotFaceUp() throws {
        let q = simd_quatd(angle: .pi / 4, axis: SIMD3<Double>(0, 0, 1)).vector
        let reading = try #require(FaceScoring.read(kind: .d6, orientation: q))
        #expect(abs(reading.alignment - sqrt(0.5)) < 1e-12)
        #expect(!reading.isFaceUp)
    }

    @Test func alignmentThresholdMatchesReference() {
        #expect(FaceReading(faceIndex: 0, outcome: .number(1), alignment: 0.986).isFaceUp)
        #expect(!FaceReading(faceIndex: 0, outcome: .number(1), alignment: 0.985999).isFaceUp)
    }
}
