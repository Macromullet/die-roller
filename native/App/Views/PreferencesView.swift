import SwiftUI

struct PreferencesView: View {
    @Binding var preferences: TrayPreferences
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Tray theme", selection: $preferences.theme) {
                        ForEach(TrayTheme.allCases, id: \.self) { theme in
                            Text(theme.title).tag(theme)
                        }
                    }
                } header: {
                    Text("A little world")
                } footer: {
                    Text("Cloud Castle and Candy Shop add illustrated playmats to felt. Other surfaces keep their own finish.")
                }
                MaterialPreferencesSection(dice: $preferences.diceMaterial, surface: $preferences.tableSurface)
                Section("Lighting") {
                    Picker("Mood", selection: $preferences.lighting) {
                        ForEach(TrayLighting.allCases, id: \.self) { lighting in
                            Text(lighting.title).tag(lighting)
                        }
                    }
                }
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Gravity")
                            Spacer()
                            if preferences.isBlackHole {
                                Text("Black Hole")
                            } else if preferences.isZeroGravity {
                                Text("Zero G")
                            } else {
                                Text("\(preferences.gravity, format: .number.precision(.fractionLength(2)))g")
                                    .monospacedDigit()
                            }
                        }
                        Slider(value: $preferences.gravitySliderPosition, in: 0...2, step: 0.01) {
                            Text("Gravity")
                        }
                        .accessibilityValue(preferences.isBlackHole ? Text("Black Hole, collapse the tray") :
                            preferences.isZeroGravity ? Text("Zero gravity, free play") :
                            Text("\(preferences.gravity, format: .number.precision(.fractionLength(2))) times Earth gravity"))
                        HStack {
                            Button { preferences.gravity = 0 } label: { Text("Zero G").frame(minHeight: 44) }.buttonStyle(.borderless)
                            Spacer()
                            Button { preferences.gravity = 1 } label: { Text("Earth · 1g").frame(minHeight: 44) }
                                .buttonStyle(.borderless)
                            Spacer()
                            Button { preferences.gravity = 8 } label: { Text("Black Hole").frame(minHeight: 44) }.buttonStyle(.borderless)
                        }
                        .font(.caption)
                        HStack {
                            Button { preferences.gravity = 0.165 } label: { Text("Moon · 0.165g").frame(minHeight: 44) }
                            Spacer()
                            Button { preferences.gravity = 2.53 } label: { Text("Jupiter · 2.53g").frame(minHeight: 44) }
                        }
                        .font(.caption).buttonStyle(.borderless)
                    }
                } header: {
                    Text("Play")
                } footer: {
                    Text("Earth is at the center. Zero G is free play without recorded results. At Black Hole, the whole tray collapses into a singularity instead of recording a roll. Try gummy dice on glass for extra bounce.")
                }
                Section("Feedback") {
                    Toggle("Roll haptics", isOn: $preferences.hapticsEnabled)
                }
                Section {
                    Button("Restore defaults", role: .destructive) { confirmingReset = true }
                } footer: {
                    Text("Your choices are saved on this device. Materials change both the appearance and the feel of your next throw.")
                }
            }
            .navigationTitle("Preferences")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Restore the original tray, dice, lighting, gravity, and feedback?", isPresented: $confirmingReset) {
                Button("Restore defaults", role: .destructive) { preferences = TrayPreferences() }
            }
        }
    }
}

private struct MaterialPreferencesSection: View {
    @Binding var dice: DiceMaterial
    @Binding var surface: TableSurface

    var body: some View {
        Section {
            Picker("Dice material", selection: $dice) {
                ForEach(DiceMaterial.allCases, id: \.self) { material in
                    Text(material.title).tag(material)
                }
            }
            Text(dice.detail).font(.footnote).foregroundStyle(.secondary)
        } header: {
            Text("Dice")
        } footer: {
            Text("Color dice keep their six face colors with the selected finish and weight.")
        }
        Section("Playing surface") {
            Picker("Surface", selection: $surface) {
                ForEach(TableSurface.allCases, id: \.self) { material in
                    Text(material.title).tag(material)
                }
            }
            Text(surface.detail).font(.footnote).foregroundStyle(.secondary)
        }
    }
}
