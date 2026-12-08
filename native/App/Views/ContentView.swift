import SwiftUI

struct ContentView: View {
    @State private var session: RollSession
    @State private var scene = DiceScene()

    init(history: RollHistory) {
        _session = State(initialValue: RollSession(history: history))
    }

    private var rollAction: ((RollRequest) -> Void)? {
        guard scene.isReady, session.selectedKind == .d6 else { return nil }
        return { request in scene.roll(request) }
    }

    var body: some View {
        RollScreen(session: session, scene: scene, onRoll: rollAction)
            .onChange(of: session.selectedKind) { scene.resetPresentation(count: session.selectedCount, kind: session.selectedKind) }
            .onChange(of: session.selectedCount) { scene.resetPresentation(count: session.selectedCount, kind: session.selectedKind) }
    }
}

private enum TablePalette {
    static let background = Color(red: 0.045, green: 0.057, blue: 0.052)
    static let panel = Color(red: 0.08, green: 0.098, blue: 0.086)
    static let ivory = Color(red: 0.94, green: 0.89, blue: 0.77)
    static let gold = Color(red: 0.76, green: 0.59, blue: 0.32)
}

struct RollScreen: View {
    let session: RollSession
    var scene: DiceScene?
    var onRoll: ((RollRequest) -> Void)?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 850 && !dynamicTypeSize.isAccessibilitySize
            let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 28))
                              : AnyLayout(VStackLayout(alignment: .leading, spacing: 24))
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    TableHeader()
                    layout {
                        VStack(spacing: 18) {
                            TrayPresentation(scene: scene, session: session)
                            RollControls(session: session, onRoll: onRoll)
                        }
                        .frame(maxWidth: .infinity)
                        VStack(alignment: .leading, spacing: 28) {
                            RollResultView(phase: session.phase)
                            Divider().overlay(TablePalette.gold.opacity(0.2))
                            RollHistoryView(history: session.history)
                        }
                        .padding(24)
                        .frame(maxWidth: wide ? 280 : .infinity, alignment: .leading)
                        .background(TablePalette.panel, in: RoundedRectangle(cornerRadius: 24))
                        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.06)))
                    }
                }
                .padding(24)
                .frame(maxWidth: 1180)
                .frame(maxWidth: .infinity)
            }
            .background(TablePalette.background)
        }
        .foregroundStyle(TablePalette.ivory)
        .tint(TablePalette.gold)
        .preferredColorScheme(.dark)
    }
}

private struct TableHeader: View {
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("THE CLASSIC TRAY")
                    .font(.caption2.weight(.semibold))
                    .tracking(3)
                    .foregroundStyle(TablePalette.gold)
                Text("Roll Room")
                    .font(.system(.largeTitle, design: .serif).weight(.medium))
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            Image(systemName: "dice")
                .font(.title2)
                .foregroundStyle(TablePalette.gold)
                .padding(12)
                .background(TablePalette.panel, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityHidden(true)
        }
    }
}

private struct TrayPresentation: View {
    let scene: DiceScene?
    let session: RollSession

    var body: some View {
        VStack(spacing: 12) {
            if let scene {
                DiceTrayView(scene: scene, session: session)
                if scene.preparationFailed {
                    Text("The tray could not load. Reopen this window to try again.")
                        .foregroundStyle(.secondary)
                } else if scene.needsRetry {
                    Label("The dice need another throw.", systemImage: "arrow.clockwise")
                        .foregroundStyle(TablePalette.gold)
                } else if session.selectedKind != .d6 {
                    Text("D6 is available now. More dice are coming.")
                        .foregroundStyle(.secondary)
                }
            } else {
                TrayPlaceholder(count: session.selectedCount, kind: session.selectedKind)
            }
        }
    }
}

private struct RollControls: View {
    @Bindable var session: RollSession
    let onRoll: ((RollRequest) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Die type", selection: $session.selectedKind) {
                ForEach(DieKind.allCases, id: \.self) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .pickerStyle(.menu)
            .disabled(session.isRolling)
            .accessibilityIdentifier("dieTypePicker")
            Stepper(value: $session.selectedCount, in: 1...5) {
                Text("Dice: \(session.selectedCount)")
                    .monospacedDigit()
            }
            .disabled(session.isRolling)
            .accessibilityIdentifier("diceCountStepper")
            Button {
                guard let onRoll, let request = session.beginRoll() else { return }
                onRoll(request)
            } label: {
                Label(session.isRolling ? "Rolling…" : "Roll dice", systemImage: "dice")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(session.isRolling || onRoll == nil)
            .accessibilityIdentifier("rollButton")
        }
        .padding(20)
        .background(TablePalette.panel, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.06)))
    }
}

/// Temporary staged presentation; the RealityKit scene will replace this region.
private struct TrayPlaceholder: View {
    let count: Int
    let kind: DieKind

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "dice")
                .font(.largeTitle)
                .accessibilityHidden(true)
            Text(kind.title).font(.title2.bold())
            Text("\(count) dice in the tray")
            Text("Ready").font(.headline)
        }
        .foregroundStyle(.white)
        .padding(32)
        .frame(maxWidth: .infinity, minHeight: 220)
        .background(Color(red: 0.08, green: 0.27, blue: 0.20), in: RoundedRectangle(cornerRadius: 24))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("diceTray")
    }
}

private struct RollResultView: View {
    let phase: RollPhase

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("THIS THROW").font(.caption.weight(.semibold)).tracking(2)
                .foregroundStyle(TablePalette.gold).accessibilityAddTraits(.isHeader)
            switch phase {
            case .ready:
                Text("Make your first throw.")
                    .font(.system(.title3, design: .serif))
                Text("Let the dice decide.").font(.subheadline).foregroundStyle(.secondary)
            case .rolling:
                ProgressView("Waiting for the dice to settle…")
            case .completed(let result):
                ResultSummary(result: result)
            }
        }
        .accessibilityIdentifier("currentResult")
    }
}

private struct ResultSummary: View {
    let result: RollResult

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let total = result.total {
                Text(total, format: .number)
                    .font(.largeTitle.bold())
                    .monospacedDigit()
                    .accessibilityLabel("Total: \(total)")
            } else {
                Text("Colors").font(.headline)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), alignment: .leading)], alignment: .leading) {
                // Each immutable result has fixed ordered slots; chips own no state.
                ForEach(result.outcomes.indices, id: \.self) { index in
                    OutcomeChip(kind: result.configuration.kind, outcome: result.outcomes[index])
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct OutcomeChip: View {
    let kind: DieKind
    let outcome: DieOutcome

    var body: some View {
        HStack(spacing: 8) {
            switch outcome {
            case .number(let value):
                if kind == .d6 {
                    Image(systemName: "die.face.\(value)")
                        .font(.title2)
                        .accessibilityLabel("\(value)")
                } else {
                    Text(value, format: .number).font(.headline)
                }
            case .color(let color):
                Circle().fill(color.swatch).frame(width: 14, height: 14)
                    .accessibilityHidden(true)
                Text(color.title)
            }
        }
        .padding(8)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct RollHistoryView: View {
    let history: RollHistory

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("RECENT THROWS").font(.caption.weight(.semibold)).tracking(2)
                .foregroundStyle(TablePalette.gold).accessibilityAddTraits(.isHeader)
            Button("Clear history", action: history.clear)
                .disabled(history.records.isEmpty)
                .accessibilityIdentifier("clearHistoryButton")
            if history.records.isEmpty {
                Text("Your last six throws will appear here.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(history.records) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.result.configuration.kind.title).font(.headline)
                        ResultSummary(result: record.result)
                        Divider()
                    }
                }
            }
        }
        .accessibilityIdentifier("rollHistory")
    }
}

private extension DieKind {
    var title: LocalizedStringResource {
        switch self {
        case .d6: "D6"
        case .color: "Colors"
        case .d8: "D8"
        case .d10: "D10"
        case .d12: "D12"
        case .d20: "D20"
        }
    }
}

private extension DieColor {
    var title: LocalizedStringResource {
        switch self {
        case .orange: "Orange"
        case .pink: "Pink"
        case .yellow: "Yellow"
        case .blue: "Blue"
        case .green: "Green"
        case .red: "Red"
        }
    }
}

private extension DieColor {
    var swatch: Color {
        switch self {
        case .orange: Color(red: 1, green: 122.0 / 255, blue: 0)
        case .pink: Color(red: 1, green: 42.0 / 255, blue: 163.0 / 255)
        case .yellow: Color(red: 245.0 / 255, green: 196.0 / 255, blue: 0)
        case .blue: Color(red: 0, green: 87.0 / 255, blue: 1)
        case .green: Color(red: 0, green: 179.0 / 255, blue: 65.0 / 255)
        case .red: Color(red: 204.0 / 255, green: 0, blue: 0)
        }
    }
}

private enum RollPreviewData {
    static func completedSession() -> RollSession {
        let session = RollSession(history: RollHistory())
        for kind in [DieKind.d6, .d20, .color] {
            session.selectedKind = kind
            guard let request = session.beginRoll() else { continue }
            let outcomes: [DieOutcome] = kind == .color
                ? [.color(.orange), .color(.blue)] : [.number(3), .number(6)]
            if let result = try? RollResult(configuration: request.configuration, outcomes: outcomes) {
                session.completeRoll(id: request.id, result: result)
            }
        }
        return session
    }
}

#Preview("Completed — wide layout") {
    RollScreen(session: RollPreviewData.completedSession())
        .frame(width: 1000, height: 800)
}

#Preview("Completed — large text") {
    RollScreen(session: RollPreviewData.completedSession())
        .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Ready") {
    ContentView(history: RollHistory())
}

#Preview("Interactive sample — not physical results") {
    @Previewable @State var session = RollSession(history: RollHistory())
    RollScreen(session: session) { request in
        let outcomes: [DieOutcome] = (0..<request.configuration.count).map { index in
            request.configuration.kind == .color
                ? .color(DieColor.allCases[index % DieColor.allCases.count])
                : .number(index + 1)
        }
        if let result = try? RollResult(configuration: request.configuration, outcomes: outcomes) {
            session.completeRoll(id: request.id, result: result)
        }
    }
}
