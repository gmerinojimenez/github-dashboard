import SwiftUI

@main
struct GithubDashboardApp: App {
    @State private var state = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent()
                .environment(state)
                .frame(width: 360)
        } label: {
            MenuBarLabel()
                .environment(state)
        }
        .menuBarExtraStyle(.window)

        WindowGroup("GitHub Dashboard") {
            DashboardView()
                .environment(state)
                .frame(minWidth: 720, minHeight: 480)
                .task { await state.bootstrap() }
        }

        Settings {
            SettingsView()
                .environment(state)
        }
    }
}
