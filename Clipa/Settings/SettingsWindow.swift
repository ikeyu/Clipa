import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

struct SettingsView: View {
    let store: Store

    var body: some View {
        TabView {
            GeneralSettingsView(store: store)
                .tabItem { Label("一般", systemImage: "gearshape") }
            SnippetsSettingsView(store: store)
                .tabItem { Label("スニペット", systemImage: "text.badge.plus") }
            ExclusionsSettingsView()
                .tabItem { Label("除外", systemImage: "nosign") }
            DataSettingsView(store: store)
                .tabItem { Label("データ", systemImage: "tray") }
        }
        .frame(width: 640, height: 440)
        .padding()
    }
}

struct GeneralSettingsView: View {
    let store: Store
    @State private var launchAtLogin: Bool = LoginItemManager.shared.isEnabled
    @State private var loginToggleError: String?

    var body: some View {
        Form {
            Toggle("ログイン時に自動起動", isOn: Binding(
                get: { launchAtLogin },
                set: { newValue in
                    let ok = LoginItemManager.shared.setEnabled(newValue)
                    if ok {
                        launchAtLogin = LoginItemManager.shared.isEnabled
                        loginToggleError = nil
                    } else {
                        loginToggleError = "システム設定でログイン項目への許可が必要な可能性があります。"
                        launchAtLogin = LoginItemManager.shared.isEnabled
                    }
                }
            ))
            if let err = loginToggleError {
                Text(err)
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
            Divider()
            Text("履歴ホットキー: ⌘⇧V（固定）")
            Text("スニペットホットキー: ⌘⇧B（固定）")
            Text("テキスト履歴上限: 100 件（固定）")
            Text("画像履歴上限: 10 件（固定）")
            Text("除外アプリ: 1Password, Bitwarden, Keychain, LastPass（固定）")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}

struct DataSettingsView: View {
    let store: Store
    @State private var showingConfirm = false
    @State private var importMessage: String?
    @State private var importIsError = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("インポート")
                .font(.headline)
            Button("Clipy XML からスニペットをインポート…") {
                Task { await importClipyXML() }
            }
            if let msg = importMessage {
                Text(msg)
                    .font(.footnote)
                    .foregroundStyle(importIsError ? .red : .green)
            }

            Divider()

            Text("データ削除")
                .font(.headline)
            Text("履歴を全削除するとピン留めも含めて消去されます。")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("履歴を全削除", role: .destructive) {
                showingConfirm = true
            }
            .confirmationDialog("本当に全削除しますか？", isPresented: $showingConfirm) {
                Button("削除", role: .destructive) {
                    Task { try? await store.deleteAll() }
                }
                Button("キャンセル", role: .cancel) {}
            }
            Spacer()
        }
        .padding()
    }

    private func importClipyXML() async {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.xml]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Clipy のスニペット XML を選択してください"

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            let parser = ClipyXMLParser(data: data)
            let folders = parser.parse()

            var count = 0
            for folder in folders {
                let created = try await store.createFolder(name: folder.title)
                for snippet in folder.snippets {
                    _ = try await store.createSnippet(
                        title: snippet.title,
                        body: snippet.content,
                        folderID: created.id
                    )
                    count += 1
                }
            }
            importMessage = "\(folders.count) フォルダ、\(count) スニペットをインポートしました。"
            importIsError = false
        } catch {
            importMessage = "インポート失敗: \(error.localizedDescription)"
            importIsError = true
        }
    }
}

// MARK: - Clipy XML パーサ

private struct ClipyFolder {
    var title: String
    var snippets: [ClipySnippet]
}

private struct ClipySnippet {
    var title: String
    var content: String
}

private class ClipyXMLParser: NSObject, XMLParserDelegate {
    private let data: Data
    private var folders: [ClipyFolder] = []
    private var currentFolder: ClipyFolder?
    private var currentSnippet: ClipySnippet?
    private var currentElement = ""
    private var currentText = ""

    init(data: Data) {
        self.data = data
    }

    func parse() -> [ClipyFolder] {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
        return folders
    }

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
        currentElement = element
        currentText = ""
        if element == "folder" {
            currentFolder = ClipyFolder(title: "", snippets: [])
        } else if element == "snippet" {
            currentSnippet = ClipySnippet(title: "", content: "")
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        let trimmed = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
        if element == "title" {
            if currentSnippet != nil {
                currentSnippet?.title = trimmed
            } else if currentFolder != nil {
                currentFolder?.title = trimmed
            }
        } else if element == "content" {
            currentSnippet?.content = trimmed
        } else if element == "snippet" {
            if let s = currentSnippet {
                currentFolder?.snippets.append(s)
            }
            currentSnippet = nil
        } else if element == "folder" {
            if let f = currentFolder {
                folders.append(f)
            }
            currentFolder = nil
        }
        currentText = ""
    }
}
