import SwiftUI

struct ContentView: View {
    @State private var session: RollSession
    @State private var scene = DiceScene()
    @State private var preferences = PreferenceStore()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(history: RollHistory) {
        _session = State(initialValue: RollSession(history: history))
    }

    private var rollAction: ((RollRequest) -> Void)? {
        guard scene.isReady, scene.mode == .standard, session.selectedKind.isAvailable else { return nil }
        return { request in scene.roll(request) }
    }

    var body: some View {
        RollScreen(session: session, scene: scene, onRoll: rollAction, preferences: preferences)
            .sensoryFeedback(.impact(weight: .light, intensity: 0.45), trigger: session.phase) { old, new in
                if case .rolling = old, case .completed = new { return preferences.value.hapticsEnabled }
                return false
            }
            .onChange(of: reduceMotion, initial: true) { scene.reduceMotion = reduceMotion }
            .onChange(of: preferences.value, initial: true) { old, new in
                scene.applyPreferences(new)
                if old.diceMaterial != new.diceMaterial || old.tableSurface != new.tableSurface || old.gravity != new.gravity {
                    scene.cancel(session: session)
                    session.resetCurrentRoll()
                    scene.resetPresentation(count: session.selectedCount, kind: session.selectedKind)
                }
            }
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
    var preferences: PreferenceStore? = nil
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showingHistory = false
    @State private var showingPreferences = false

    var body: some View {
        let interactive = scene?.mode == .interactive
        GeometryReader { geometry in
            let wide = !interactive && geometry.size.width >= 850 && !dynamicTypeSize.isAccessibilitySize
            let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 28))
                              : AnyLayout(VStackLayout(alignment: .leading, spacing: interactive ? 0 : 24))
            let trayWidth = interactive ? geometry.size.width : max(1, geometry.size.width - (wide ? 356 : 48))
            ScrollView {
                VStack(alignment: .leading, spacing: interactive ? 0 : 24) {
                    if !interactive {
                        HStack(alignment: .top) {
                            TableHeader(mode: .standard)
                            if preferences != nil {
                                Button {
                                    showingPreferences = true
                                } label: {
                                    Label("Preferences", systemImage: "slider.horizontal.3")
                                        .labelStyle(.iconOnly)
                                        .frame(minWidth: 44, minHeight: 44)
                                }
                                .disabled(session.isRolling)
                                .accessibilityIdentifier("preferencesButton")
                            }
                        }
                        if let scene, scene.supportsInteractiveMode {
                            TrayModePicker(scene: scene, session: session)
                        }
                    }
                    layout {
                        VStack(spacing: interactive ? 0 : 18) {
                            TrayPresentation(scene: scene, session: session,
                                             viewportSize: CGSize(width: trayWidth, height: geometry.size.height),
                                             isSuspended: showingHistory || showingPreferences)
                            if !interactive {
                                RollControls(session: session, mode: .standard, onRoll: onRoll,
                                             blackHole: scene?.preferences.isBlackHole == true)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        if !interactive {
                            VStack(alignment: .leading, spacing: 28) {
                                if scene?.preferences.isBlackHole == true {
                                    Label("Black Hole · Free play", systemImage: "hurricane")
                                    Text(scene?.isConsumed == true ? "Everything has been consumed. Collapse again to reset the tray." : "Collapse the whole tray into a singularity. No roll results are recorded.")
                                        .font(.subheadline)
                                } else if scene?.preferences.isZeroGravity == true {
                                    Label("Zero G · Free play", systemImage: "sparkles")
                                    Text("Throw again to relaunch. Restore gravity in Preferences to record results.")
                                        .font(.subheadline)
                                } else {
                                    RollResultView(phase: session.phase)
                                }
                                Divider().overlay(TablePalette.gold.opacity(0.2))
                                RollHistoryView(history: session.history)
                            }
                            .padding(24)
                            .frame(maxWidth: wide ? 280 : .infinity, alignment: .leading)
                            .background(TablePalette.panel, in: RoundedRectangle(cornerRadius: 24))
                            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.06)))
                        }
                    }
                    if !interactive {
                        PrivacyPolicyLink()
                            .font(.footnote)
                            .frame(minHeight: 44)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(interactive ? 0 : 24)
                .frame(maxWidth: interactive ? .infinity : 1180)
                .frame(maxWidth: .infinity)
            }
            .scrollDisabled(interactive)
            .background(TablePalette.background)
        }
        .ignoresSafeArea(edges: interactive ? .all : [])
        .overlay {
            if interactive, let scene {
                InteractiveOverlay(session: session, scene: scene, showingHistory: $showingHistory,
                                   showingPreferences: $showingPreferences)
            }
        }
        .sheet(isPresented: $showingPreferences) {
            if let preferences {
                @Bindable var store = preferences
                PreferencesView(preferences: $store.value)
            }
        }
        .alert("Could not load this material", isPresented: Binding(
            get: { scene?.preferencesFailed == true && !showingPreferences },
            set: { _ in scene?.applyPreferences(TrayPreferences()) })) {
            Button("Use defaults") { preferences?.value = TrayPreferences() }
        } message: {
            Text("Please try another material.")
        }
        .foregroundStyle(TablePalette.ivory)
        .tint(TablePalette.gold)
        .preferredColorScheme(.dark)
    }
}

private struct PrivacyPolicyLink: View {
    private let destination = URL(string: "https://github.com/Macromullet/die-roller/blob/main/PRIVACY.md")

    var body: some View {
        if let destination {
            Link("Privacy Policy", destination: destination)
                .accessibilityIdentifier("privacyPolicyLink")
        }
    }
}

private struct InteractiveOverlay: View {
    @Bindable var session: RollSession
    let scene: DiceScene
    @Binding var showingHistory: Bool
    @Binding var showingPreferences: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingControls = false
    @State private var previousPush: (location: CGPoint, time: Date)?

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture { showingControls.toggle() }
            .simultaneousGesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .onChanged { value in
                        defer { previousPush = (value.location, value.time) }
                        guard let previousPush else {
                            scene.beginFingerPush()
                            return
                        }
                        scene.pushDice(
                            from: [Float(previousPush.location.x), Float(previousPush.location.y)],
                            to: [Float(value.location.x), Float(value.location.y)],
                            elapsed: value.time.timeIntervalSince(previousPush.time), session: session)
                    }
                    .onEnded { _ in previousPush = nil }
            )
            .accessibilityAction(named: "Show or hide controls") { showingControls.toggle() }
            .overlay(alignment: .top) {
                if showingControls {
                    HStack {
                        Button {
                            scene.setMode(.standard, session: session)
                        } label: {
                            Label("Exit", systemImage: "xmark")
                        }
                        .accessibilityIdentifier("leaveInteractiveButton")
                        Spacer()
                        Menu {
                            Picker("Die type", selection: $session.selectedKind) {
                                ForEach(DieKind.availableCases, id: \.self) { kind in
                                    Text(kind.title).tag(kind)
                                }
                            }
                            .disabled(session.isRolling)
                            Picker("Number of dice", selection: $session.selectedCount) {
                                ForEach(1...5, id: \.self) { count in
                                    Text("\(count) dice").tag(count)
                                }
                            }
                            .disabled(session.isRolling)
                            Button("Recent throws", systemImage: "clock") {
                                scene.stopMotion(session: session)
                                showingHistory = true
                            }
                            if scene.preferences.isBlackHole {
                                Button("Collapse tray", systemImage: "hurricane") {
                                    scene.collapse(session: session)
                                }
                                .disabled(session.isRolling)
                            }
                            Button("Preferences", systemImage: "slider.horizontal.3") {
                                scene.stopMotion(session: session)
                                showingPreferences = true
                            }
                            Divider()
                            PrivacyPolicyLink()
                        } label: {
                            Label("\(session.selectedCount) \(session.selectedKind.title)", systemImage: "ellipsis.circle")
                        }
                        .accessibilityLabel("Dice and history")
                        .accessibilityIdentifier("interactiveOptions")
                    }
                    .buttonStyle(.bordered)
                    .padding()
                    .background(.ultraThinMaterial)
                    .transition(.opacity)
                }
            }
            .overlay(alignment: .bottom) {
                if showingControls {
                    InteractiveStatus(scene: scene, phase: session.phase)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(.ultraThinMaterial)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                } else if scene.shouldSuggestLayingFlat {
                    Text("Lay flat to settle the dice")
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(TablePalette.ivory.opacity(0.12)))
                        .padding(20)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                        .accessibilityIdentifier("layFlatHint")
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: showingControls)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: scene.shouldSuggestLayingFlat)
            .foregroundStyle(TablePalette.ivory)
            .tint(TablePalette.gold)
            .preferredColorScheme(.dark)
            #if os(iOS)
            .statusBarHidden(!showingControls)
            .persistentSystemOverlays(showingControls ? .visible : .hidden)
            #endif
            .sheet(isPresented: $showingHistory) {
                NavigationStack {
                    ScrollView {
                        RollHistoryView(history: session.history).padding(24)
                    }
                    .navigationTitle("Recent throws")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingHistory = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
    }
}

private struct InteractiveStatus: View {
    let scene: DiceScene
    let phase: RollPhase

    var body: some View {
        VStack(spacing: 6) {
            if case .completed(let result) = phase, let total = result.total {
                Text("Total: \(total)")
                    .font(.title2.bold())
                    .monospacedDigit()
            }
            Text(scene.preferences.isBlackHole ? "Black Hole · Open the menu to collapse the tray." : scene.preferences.isZeroGravity ? "Zero G · Free play. Restore gravity in Preferences to record results." : scene.motionUnavailable ? "Waiting for device motion." :
                 scene.needsRetry ? "Give the box another shake." :
                 scene.faceUp ? "Tilt or shake. Hold still to read the dice." :
                 "Return the screen face-up to record your roll.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("interactiveStatus")
    }
}

private struct TrayModePicker: View {
    let scene: DiceScene
    let session: RollSession

    var body: some View {
        Picker("Tray mode", selection: Binding(get: { scene.mode }, set: { scene.setMode($0, session: session) })) {
            Text("Classic").tag(TrayMode.standard)
            Text("Interactive").tag(TrayMode.interactive)
        }
        .pickerStyle(.segmented)
        .disabled(!scene.isReady)
        .accessibilityIdentifier("trayModePicker")
    }
}

private struct TableHeader: View {
    let mode: TrayMode
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(mode == .interactive ? "YOUR INTERACTIVE DICE BOX" : "THE CLASSIC TRAY")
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
    let viewportSize: CGSize
    let isSuspended: Bool

    var body: some View {
        VStack(spacing: scene?.mode == .interactive ? 0 : 12) {
            if let scene {
                DiceTrayView(scene: scene, session: session, viewportSize: viewportSize, isSuspended: isSuspended)
                if scene.mode == .standard {
                    if scene.preparationFailed {
                        Text("The tray could not load. Reopen this window to try again.")
                            .foregroundStyle(.secondary)
                    } else if scene.needsRetry {
                        Label("The dice need another throw.", systemImage: "arrow.clockwise")
                            .foregroundStyle(TablePalette.gold)

                    }
                }
            } else {
                TrayPlaceholder(count: session.selectedCount, kind: session.selectedKind)
            }
        }
    }
}

private struct RollControls: View {
    @Bindable var session: RollSession
    let mode: TrayMode
    let onRoll: ((RollRequest) -> Void)?
    var blackHole = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Die type", selection: $session.selectedKind) {
                ForEach(DieKind.availableCases, id: \.self) { kind in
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
            if mode == .standard {
                Button {
                    guard let onRoll, let request = session.beginRoll() else { return }
                    onRoll(request)
                } label: {
                    Label(session.isRolling ? (blackHole ? "Collapsing…" : "Rolling…") : (blackHole ? "Collapse tray" : "Roll dice"), systemImage: blackHole ? "hurricane" : "dice")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(session.isRolling || onRoll == nil)
                .accessibilityIdentifier("rollButton")
            }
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
