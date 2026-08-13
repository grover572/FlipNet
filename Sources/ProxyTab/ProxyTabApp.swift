import SwiftUI

@main
struct FlipNetApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            ProxyMenuView()
                .environmentObject(model)
                .onAppear { model.start() }
        } label: {
            Image(systemName: model.snapshot.isEnabled ? "network" : "network.slash")
                .accessibilityLabel(model.snapshot.isEnabled ? "FlipNet 已开启" : "FlipNet 已关闭")
        }
        .menuBarExtraStyle(.window)
    }
}
