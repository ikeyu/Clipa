import Foundation
import AppKit

@MainActor
final class SnippetMenuBuilder: NSObject {
    let store: Store
    let paster: Paster

    init(store: Store, paster: Paster) {
        self.store = store
        self.paster = paster
    }

    func buildMenu() async -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let roots = (try? await store.rootSnippets()) ?? []
        let folders = (try? await store.allFolders()) ?? []

        if roots.isEmpty && folders.isEmpty {
            let empty = NSMenuItem(
                title: "スニペットがありません（設定から追加）",
                action: nil,
                keyEquivalent: ""
            )
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            // ルート直下スニペット
            for (index, snippet) in roots.prefix(30).enumerated() {
                let item = NSMenuItem(
                    title: snippet.title.isEmpty ? "(無題)" : snippet.title,
                    action: #selector(pasteSnippet(_:)),
                    keyEquivalent: index < 9 ? "\(index + 1)" : ""
                )
                item.target = self
                item.representedObject = snippet
                menu.addItem(item)
            }

            if !roots.isEmpty && !folders.isEmpty {
                menu.addItem(.separator())
            }

            // フォルダ（サブメニュー展開）
            for folder in folders {
                let folderItem = NSMenuItem(
                    title: "📁 \(folder.name)",
                    action: nil,
                    keyEquivalent: ""
                )
                let submenu = NSMenu(title: folder.name)
                submenu.autoenablesItems = false
                let inside = (try? await store.snippets(in: folder.id)) ?? []
                if inside.isEmpty {
                    let empty = NSMenuItem(title: "（空）", action: nil, keyEquivalent: "")
                    empty.isEnabled = false
                    submenu.addItem(empty)
                } else {
                    for snippet in inside {
                        let item = NSMenuItem(
                            title: snippet.title.isEmpty ? "(無題)" : snippet.title,
                            action: #selector(pasteSnippet(_:)),
                            keyEquivalent: ""
                        )
                        item.target = self
                        item.representedObject = snippet
                        submenu.addItem(item)
                    }
                }
                folderItem.submenu = submenu
                menu.addItem(folderItem)
            }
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

    func popUpAtCursor() {
        Task { @MainActor in
            let menu = await buildMenu()
            let location = NSEvent.mouseLocation
            menu.popUp(positioning: nil, at: location, in: nil)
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
