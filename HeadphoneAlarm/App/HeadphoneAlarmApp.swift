import SwiftUI

@main
struct HeadphoneAlarmApp: App {
    @State private var root = CompositionRoot.make(arguments: ProcessInfo.processInfo.arguments)

    var body: some Scene {
        WindowGroup {
            RootView(root: root)
                .task { await root.start() }
                .tint(.orange)
                // The stock Clock app is always dark.
                .preferredColorScheme(.dark)
        }
    }
}
