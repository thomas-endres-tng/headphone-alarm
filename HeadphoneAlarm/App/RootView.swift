import AlarmCore
import SwiftUI

/// Start screen: the Clock app's tab bar. Ringing overlays every tab.
struct RootView: View {
    let root: CompositionRoot
    @Bindable private var navigation: NavigationModel

    init(root: CompositionRoot) {
        self.root = root
        navigation = root.navigation
    }

    var body: some View {
        TabView(selection: $navigation.selectedTab) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Tab(tab.title, systemImage: tab.systemImage, value: tab) {
                    content(for: tab)
                }
            }
        }
        .fullScreenCover(isPresented: ringingBinding) {
            RingingView(ring: root.ring)
        }
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .alarms: AlarmListView(root: root)
        case .stopwatch: StopwatchView(model: root.stopwatch)
        case .timers: TimersView(model: root.timersModel)
        }
    }

    private var ringingBinding: Binding<Bool> {
        Binding(get: { root.ring.state.isRinging }, set: { _ in })
    }
}
