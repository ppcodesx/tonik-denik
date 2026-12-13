import SwiftUI

@main
struct UkolnicekApp: App {
    @State private var denik = Denik.podleProstredi()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(denik)
        }
    }
}
