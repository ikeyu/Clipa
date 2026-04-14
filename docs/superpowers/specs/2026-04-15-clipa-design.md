# Clipa 設計仕様書

- 日付: 2026-04-15
- ステータス: Draft
- 対象: macOS 14 Sonoma 以上 (Apple Silicon / Intel 両対応)

## 目的

Clipy の代替となる、Apple Silicon ネイティブなクリップボード管理ツールを自作する。Clipy と同等の機能を提供しつつ、SwiftUI + SwiftData で実装をシンプルに保つ。初回リリースは自分用のみ（署名・公証なし、ローカルビルド）。

## スコープ

### MVP
- テキスト・画像・ファイル履歴の記録と呼び出し
- メニューバー常駐 UI（Dock アイコン非表示）
- グローバルホットキーによる履歴／スニペットメニュー表示
- 選択時に元アプリへ自動ペースト（⌘V 合成送信）
- 除外アプリ（パスワードマネージャ等）とセキュア入力中の記録停止
- 重複検出、件数上限による自動トリム、ピン留め

### 後続（MVP 外）
- スニペットの階層フォルダ管理 UI（バックエンドは MVP で実装）
- ホットキー再割当 UI（MVP は固定キー）
- 自動起動トグル UI（MVP は手動）
- エクスポート／インポート
- 配布（Developer ID 署名・公証・GitHub Releases）

## 技術スタック

- 言語: Swift 5.9 以上
- UI: SwiftUI（設定画面）+ AppKit（メニューバー・NSMenu）
- 永続化: SwiftData
- ホットキー: Carbon `RegisterEventHotKey` の薄いラッパ
- ログイン項目: `ServiceManagement.SMAppService`

## アーキテクチャ

```
Clipa.app (LSUIElement=true)
├─ AppDelegate
├─ ClipboardMonitor       — 0.5s ポーリングで pasteboard を監視
├─ ExclusionGuard         — セキュア入力・除外 bundleID を判定
├─ Store (SwiftData)      — ClipItem / Snippet / SnippetFolder の CRUD
├─ HistoryMenuBuilder     — 履歴用 NSMenu を構築
├─ SnippetMenuBuilder     — スニペット用 NSMenu を構築
├─ HotKeyManager          — ⌘⇧V / ⌘⇧B の登録と受信
├─ Paster                 — pasteboard 書き込み + ⌘V 合成送信
├─ LoginItemManager       — SMAppService ラッパ
└─ SettingsWindow (SwiftUI)
```

### 責務分離の原則

- `ClipboardMonitor` は保存の可否を判断しない。`ExclusionGuard` が単独責任
- `Store` は表示ロジックを持たない
- `Paster` は「書き込み」と「⌘V 送信」の 2 段構え

## データモデル

```swift
@Model
final class ClipItem {
    @Attribute(.unique) var id: UUID
    var kind: ClipKind          // .text / .image / .file
    var text: String?
    var imageData: Data?        // PNG
    var fileURLs: [String]?
    var sourceBundleID: String?
    var isPinned: Bool
    var createdAt: Date
    var lastUsedAt: Date?
    var hash: String            // 重複検出用 SHA256
}

enum ClipKind: String, Codable { case text, image, file }

@Model
final class Snippet {
    @Attribute(.unique) var id: UUID
    var title: String
    var body: String
    var folder: SnippetFolder?
    var order: Int
    var createdAt: Date
}

@Model
final class SnippetFolder {
    @Attribute(.unique) var id: UUID
    var name: String
    var parent: SnippetFolder?
    var order: Int
    @Relationship(deleteRule: .cascade, inverse: \Snippet.folder)
    var snippets: [Snippet]
    @Relationship(deleteRule: .cascade, inverse: \SnippetFolder.parent)
    var children: [SnippetFolder]
}
```

### 保存ルール

- **重複**: `hash` が一致する既存アイテムがあれば新規作成せず `lastUsedAt` のみ更新
- **上限**: 新規保存後、`isPinned == false` を `createdAt desc` で並べ、上限超過分を削除
- **上限値（デフォルト、設定で変更可）**: テキスト 100 件、画像 10 件。ファイルはテキスト枠に合算
- **ピン留めは上限カウント外**

## クリップボード監視フロー

```
Timer(0.5s)
  ↓
NSPasteboard.general.changeCount を取得
  ↓ 変化あり
ExclusionGuard.shouldCapture()
  ├─ IsSecureEventInputEnabled() == true       → skip
  └─ frontmostApp.bundleID が除外リスト        → skip
  ↓ OK
Pasteboard 読み取り（優先順位: image → file → text）
  ↓（空文字・改行のみは skip）
hash 計算 → Store.upsert(item)
  ↓
上限トリム（ピン無しを古い順に削除）
```

### 既定の除外 bundleID

- `com.agilebits.onepassword7`
- `com.agilebits.onepassword-osx`
- `com.bitwarden.desktop`
- `com.apple.keychainaccess`
- `com.lastpass.LastPass`
- ユーザー追加分は `UserDefaults` に配列で保存

### 自己ループ回避

Paster が pasteboard に書き込むと `changeCount` が進む。書き込み直前に `ClipboardMonitor` へ「次の changeCount は無視」フラグを立てる。

## ホットキー

Carbon `RegisterEventHotKey` + `InstallEventHandler` を薄くラップ。

- ⌘⇧V (keyCode=9) → `HistoryMenuBuilder.popUpAtCursor()`
- ⌘⇧B (keyCode=11) → `SnippetMenuBuilder.popUpAtCursor()`

MVP ではキー固定。登録失敗（競合）時はアラート表示して設定画面へ誘導（UI は後続）。

## メニュー表示

- `NSMenu.popUp(positioning:at:in:)` でマウスカーソル位置に表示
- 先頭 9 件に `keyEquivalent` "1"〜"9" を設定して即選択可
- 項目表示:
  - テキスト: 先頭 40 文字、改行は `↵` に置換
  - 画像: 16×16 サムネイル + `Image 〇〇×〇〇`
  - ファイル: ファイル名（複数は `foo.txt +2`）
- **Option + クリック**: ピン留めトグル
- スニペットメニューはフォルダをサブメニューとして展開

## ペーストフロー

```
メニュー項目選択
  ↓
Paster.paste(item)
  ├─ ClipboardMonitor.ignoreNextChange()
  ├─ NSPasteboard.general.clearContents()
  ├─ item の内容を書き込み
  ├─ 元アプリを NSWorkspace.activate（必要時）
  └─ CGEvent で ⌘V 合成送信
  ↓
item.lastUsedAt = now
```

## 権限

- **アクセシビリティ権限** 必須（CGEvent 送信のため）
  - 未許可時は起動時にダイアログ → システム設定へ誘導するボタン付き
- Input Monitoring は不要

## 設定画面（SwiftUI、タブ構成）

1. 一般 — 自動起動、履歴件数（テキスト / 画像）
2. ホットキー — ⌘⇧V / ⌘⇧B 再割当（MVP は read-only 表示のみ）
3. 除外アプリ — bundleID 追加・削除
4. スニペット — フォルダ・アイテムの CRUD、並べ替え
5. データ — 履歴全削除、将来のエクスポート／インポート

## エラー処理

- SwiftData 書き込み失敗: ログ出力のみ、監視は継続
- ホットキー登録失敗: アラート表示、他の機能は生かす
- ⌘V 送信失敗: pasteboard への書き込みは完了済みなので、手動ペーストで救える

## テスト方針

### ユニットテスト
- `ExclusionGuard`: 除外 bundleID 一致、セキュア入力判定
- `HashComputer`: テキスト / 画像の SHA256 一致
- `Store`: 重複 upsert、上限トリム、ピン留め除外ロジック

### 手動テスト
- ホットキー（⌘⇧V / ⌘⇧B）の発火
- 1Password など実アプリでの除外挙動
- セキュア入力中（Terminal の sudo 等）の記録停止
- 元アプリへのペースト合成
- 画像・ファイルの記録と呼び出し

## プロジェクト構成

```
Clipa/
├─ Clipa.xcodeproj
├─ Clipa/
│   ├─ ClipaApp.swift
│   ├─ AppDelegate.swift
│   ├─ Core/
│   │   ├─ ClipboardMonitor.swift
│   │   ├─ ExclusionGuard.swift
│   │   ├─ HashComputer.swift
│   │   └─ Paster.swift
│   ├─ Storage/
│   │   ├─ Models.swift
│   │   └─ Store.swift
│   ├─ HotKey/
│   │   └─ HotKeyManager.swift
│   ├─ Menu/
│   │   ├─ StatusItemController.swift
│   │   ├─ HistoryMenuBuilder.swift
│   │   └─ SnippetMenuBuilder.swift
│   ├─ Settings/
│   │   └─ SettingsWindow.swift (+ タブ別 View)
│   ├─ System/
│   │   └─ LoginItemManager.swift
│   └─ Resources/
│       └─ Assets.xcassets
└─ ClipaTests/
```

## デフォルト設定まとめ

| 項目 | 値 |
|------|-----|
| テキスト履歴上限 | 100 |
| 画像履歴上限 | 10 |
| ポーリング間隔 | 0.5s |
| 履歴ホットキー | ⌘⇧V |
| スニペットホットキー | ⌘⇧B |
| 自動起動 | OFF |
| Dock アイコン | 非表示 (LSUIElement=true) |
| 最低 macOS | 14 Sonoma |

## MVP 完了条件

1. メニューバーに Clipa アイコンが常駐
2. テキスト・画像をコピーすると履歴に記録される
3. ⌘⇧V でメニューが開き、選択すると元アプリへペーストされる
4. 1Password / セキュア入力中は記録されない
5. 上限を超えたら古いピン無しアイテムが削除される
6. 再起動後も履歴が保持されている
