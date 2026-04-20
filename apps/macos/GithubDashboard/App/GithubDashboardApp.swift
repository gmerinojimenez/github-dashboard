import SwiftUI

@main
struct GithubDashboardApp: App {
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup(id: "dashboard") {
            DashboardView()
                .environment(state)
                .frame(minWidth: 960, minHeight: 540)
                .navigationTitle("GitHub Dashboard")
                .task { await state.bootstrap() }
        }
        .defaultSize(width: 1060, height: 640)

        MenuBarExtra {
            MenuBarContent()
                .environment(state)
                .frame(width: 360)
        } label: {
            MenuBarLabel()
                .environment(state)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(state)
        }
    }
}
