import SwiftUI

@main
struct MyApp: App {
    @State private var history = RollHistory()

    var body: some Scene {
        WindowGroup {
            ContentView(history: history)
        }
        .defaultSize(width: 1040, height: 840)
    }
}
