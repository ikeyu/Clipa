import Foundation
import AppKit

@MainActor
final class HistoryMenuBuilder: NSObject {
    let store: Store
    let paster: Paster

    init(store: Store, paster: Paster) {
        self.store = store
        self.paster = paster
    }

    func buildMenu() async -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let items = (try? await store.recentClipItems(limit: 100)) ?? []

        let sorted = items.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.createdAt > rhs.createdAt
        }

        for (index, item) in sorted.prefix(30).enumerated() {
            let title = makeTitle(for: item)
            let menuItem = NSMenuItem(
                title: title,
                action: #selector(pasteAction(_:)),
                keyEquivalent: index < 9 ? "\(index + 1)" : ""
            )
            menuItem.target = self
            menuItem.representedObject = item
            if item.isPinned {
                menuItem.state = .on
            }
            if item.kind == .image, let data = item.imageData, let image = NSImage(data: data) {
                let thumb = NSImage(size: NSSize(width: 16, height: 16))
                thumb.lockFocus()
                image.draw(in: NSRect(x: 0, y: 0, width: 16, height: 16))
                thumb.unlockFocus()
                menuItem.image = thumb
            }
            menu.addItem(menuItem)
        }

        if menu.items.isEmpty {
            let empty = NSMenuItem(title: "履歴はまだありません", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }

        menu.addItem(.separator())
        let settings = NSMenuItem(title: "設定…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let quit = NSMenuItem(title: "Clipa を終了", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        return menu
    }

    private func makeTitle(for item: ClipItem) -> String {
        switch item.kind {
        case .text:
            let text = item.text ?? ""
            let oneLine = text.replacingOccurrences(of: "\n", with: "↵")
            return String(oneLine.prefix(40))
        case .image:
            return "🖼 画像"
        case .file:
            let names = item.fileURLs.map { ($0 as NSString).lastPathComponent }
            if let first = names.first {
                return names.count > 1 ? "\(first) +\(names.count - 1)" : first
            }
            return "ファイル"
        }
    }

    @objc private func pasteAction(_ sender: NSMenuItem) {
        guard let item = sender.representedObject as? ClipItem else { return }
        let optionPressed = NSEvent.modifierFlags.contains(.option)
        if optionPressed {
            Task { try? await store.togglePin(item) }
        } else {
            paster.paste(item: item)
        }
    }

    @objc private func openSettings() {
        NotificationCenter.default.post(name: .clipaOpenSettings, object: nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

extension Notification.Name {
    static let clipaOpenSettings = Notification.Name("ClipaOpenSettings")
}
