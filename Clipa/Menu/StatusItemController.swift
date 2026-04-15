import Foundation
import AppKit

@MainActor
final class StatusItemController: NSObject {
    let statusItem: NSStatusItem
    let builder: HistoryMenuBuilder

    init(builder: HistoryMenuBuilder) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.builder = builder
        super.init()
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Clipa")
            button.target = self
            button.action = #selector(statusItemClicked)
        }
    }

    @objc private func statusItemClicked() {
        popUpMenu()
    }

    func popUpMenu() {
        Task { @MainActor in
            let menu = await builder.buildMenu()
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        }
    }

    func popUpAtCursor() {
        Task { @MainActor in
            let menu = await builder.buildMenu()
            let location = NSEvent.mouseLocation
            menu.popUp(positioning: nil, at: location, in: nil)
        }
    }
}
