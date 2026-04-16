import Foundation
import AppKit

@MainActor
final class HistoryMenuBuilder: NSObject {
    let store: Store
    let paster: Paster

    private let itemsPerFolder = 10

    init(store: Store, paster: Paster) {
        self.store = store
        self.paster = paster
    }

    func buildMenu() async -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        // 履歴セクション
        await buildHistorySection(menu)

        menu.addItem(.separator())

        // スニペットセクション
        await buildSnippetSection(menu)

        menu.addItem(.separator())

        let settings = NSMenuItem(title: "設定…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let quit = NSMenuItem(title: "Clipa を終了", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        return menu
    }

    // MARK: - 履歴セクション（10 件ずつフォルダ化）

    private func buildHistorySection(_ menu: NSMenu) async {
        let items = (try? await store.recentClipItems(limit: 100)) ?? []

        let sorted = items.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.createdAt > rhs.createdAt
        }

        let capped = Array(sorted.prefix(30))

        if capped.isEmpty {
            let empty = NSMenuItem(title: "履歴はまだありません", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
            return
        }

        let chunks = stride(from: 0, to: capped.count, by: itemsPerFolder).map {
            Array(capped[$0..<min($0 + itemsPerFolder, capped.count)])
        }

        for (folderIndex, chunk) in chunks.enumerated() {
            let start = folderIndex * itemsPerFolder + 1
            let end = start + chunk.count - 1
            let folderItem = NSMenuItem(
                title: "履歴 \(folderIndex + 1)（\(start)〜\(end)）",
                action: nil,
                keyEquivalent: ""
            )
            let submenu = NSMenu()
            submenu.autoenablesItems = false

            for (indexInChunk, item) in chunk.enumerated() {
                let globalIndex = folderIndex * itemsPerFolder + indexInChunk
                let title = makeTitle(for: item)
                let menuItem = NSMenuItem(
                    title: title,
                    action: #selector(pasteAction(_:)),
                    keyEquivalent: globalIndex < 9 ? "\(globalIndex + 1)" : ""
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
                submenu.addItem(menuItem)
            }

            folderItem.submenu = submenu
            menu.addItem(folderItem)
        }
    }

    // MARK: - スニペットセクション

    private func buildSnippetSection(_ menu: NSMenu) async {
        let roots = (try? await store.rootSnippets()) ?? []
        let folders = (try? await store.allFolders()) ?? []

        if roots.isEmpty && folders.isEmpty {
            let empty = NSMenuItem(title: "スニペット（設定から追加）", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
            return
        }

        let snippetItem = NSMenuItem(title: "スニペット", action: nil, keyEquivalent: "")
        let snippetSubmenu = NSMenu()
        snippetSubmenu.autoenablesItems = false

        // ルート直下スニペット
        for snippet in roots {
            let item = NSMenuItem(
                title: snippet.title.isEmpty ? "(無題)" : snippet.title,
                action: #selector(pasteSnippet(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = snippet
            snippetSubmenu.addItem(item)
        }

        if !roots.isEmpty && !folders.isEmpty {
            snippetSubmenu.addItem(.separator())
        }

        // フォルダ
        for folder in folders {
            let folderMenuItem = NSMenuItem(
                title: "📁 \(folder.name)",
                action: nil,
                keyEquivalent: ""
            )
            let folderSub = NSMenu(title: folder.name)
            folderSub.autoenablesItems = false
            let inside = (try? await store.snippets(in: folder.id)) ?? []
            if inside.isEmpty {
                let empty = NSMenuItem(title: "（空）", action: nil, keyEquivalent: "")
                empty.isEnabled = false
                folderSub.addItem(empty)
            } else {
                for snippet in inside {
                    let item = NSMenuItem(
                        title: snippet.title.isEmpty ? "(無題)" : snippet.title,
                        action: #selector(pasteSnippet(_:)),
                        keyEquivalent: ""
                    )
                    item.target = self
                    item.representedObject = snippet
                    folderSub.addItem(item)
                }
            }
            folderMenuItem.submenu = folderSub
            snippetSubmenu.addItem(folderMenuItem)
        }

        snippetItem.submenu = snippetSubmenu
        menu.addItem(snippetItem)
    }

    // MARK: - タイトル生成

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

    // MARK: - アクション

    @objc private func pasteAction(_ sender: NSMenuItem) {
        guard let item = sender.representedObject as? ClipItem else { return }
        let optionPressed = NSEvent.modifierFlags.contains(.option)
        if optionPressed {
            Task { try? await store.togglePin(item) }
        } else {
            paster.paste(item: item)
        }
    }

    @objc private func pasteSnippet(_ sender: NSMenuItem) {
        guard let snippet = sender.representedObject as? Snippet else { return }
        paster.paste(snippetBody: snippet.body)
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
