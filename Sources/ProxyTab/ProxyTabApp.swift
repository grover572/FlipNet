import AppKit
import Combine
import SwiftUI

@main
struct FlipNetApp: App {
    @NSApplicationDelegateAdaptor(FlipNetAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class FlipNetAppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model = AppModel()
    private let popover = NSPopover()
    private var statusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = NSHostingController(
            rootView: ProxyMenuView().environmentObject(model)
        )
        popover.contentViewController = controller
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item
        item.button?.target = self
        item.button?.action = #selector(togglePopover)

        model.$snapshot
            .map(\.isEnabled)
            .removeDuplicates()
            .sink { [weak self] isEnabled in
                self?.updateStatusIcon(isEnabled: isEnabled)
            }
            .store(in: &cancellables)

        model.$profiles
            .combineLatest(model.$editorProfile)
            .sink { [weak self] profiles, editorProfile in
                self?.updatePopoverSize(
                    profileCount: profiles.count,
                    isEditing: editorProfile != nil
                )
            }
            .store(in: &cancellables)

        updateStatusIcon(isEnabled: model.snapshot.isEnabled)
        updatePopoverSize(profileCount: model.profiles.count, isEditing: false)
        model.start()
    }

    @objc private func togglePopover() {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func updatePopoverSize(profileCount: Int, isEditing: Bool) {
        popover.contentSize = NSSize(
            width: ProxyMenuView.panelWidth,
            height: ProxyMenuView.panelHeight(
                profileCount: profileCount,
                isEditing: isEditing
            )
        )
    }

    private func updateStatusIcon(isEnabled: Bool) {
        let description = isEnabled ? "FlipNet 已开启" : "FlipNet 已关闭"
        let symbolName = isEnabled ? "network" : "network.slash"
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: description)
        image?.isTemplate = true
        statusItem?.button?.image = image
        statusItem?.button?.setAccessibilityLabel(description)
    }
}
