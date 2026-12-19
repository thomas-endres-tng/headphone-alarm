import SwiftUI

@main
struct HeadphoneAlarmApp: App {
    @State private var root = CompositionRoot.make(arguments: ProcessInfo.processInfo.arguments)
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView(root: root)
                .task { await root.start() }
                .tint(.orange)
                // The stock Clock app is always dark.
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { _, phase in
                    Log.event(.app, "scene phase → \(String(describing: phase))")
                    if phase == .active { root.becameActive() }
                }
        }
    }
}
