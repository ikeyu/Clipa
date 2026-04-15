import SwiftUI
import SwiftData

struct SettingsView: View {
    let store: Store

    var body: some View {
        TabView {
            GeneralSettingsView(store: store)
                .tabItem { Label("一般", systemImage: "gearshape") }
            SnippetsSettingsView(store: store)
                .tabItem { Label("スニペット", systemImage: "text.badge.plus") }
            DataSettingsView(store: store)
                .tabItem { Label("データ", systemImage: "tray") }
        }
        .frame(width: 640, height: 440)
        .padding()
    }
}

struct GeneralSettingsView: View {
    let store: Store

    var body: some View {
        Form {
            Text("履歴ホットキー: ⌘⇧V（固定）")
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
