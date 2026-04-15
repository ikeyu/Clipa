import SwiftUI
import SwiftData
import AppKit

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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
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
}
