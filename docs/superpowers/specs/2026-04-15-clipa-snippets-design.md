# Clipa スニペット機能 設計仕様書

- 日付: 2026-04-15
- ステータス: Draft
- 前提: `2026-04-15-clipa-design.md`（MVP）の実装が完了していること

## 目的

MVP 外としていたスニペット機能を実装する。定型文を登録し ⌘⇧B でメニュー呼び出し、選択でアクティブアプリへペーストする。Clipy と同等の UX。

## スコープ

### 含む
- ⌘⇧B グローバルホットキーでスニペットメニュー表示
- メニューからの選択でアクティブアプリへ自動ペースト
- 1 階層フォルダ（ルート直下のスニペット + フォルダ内スニペット）
- 設定ウィンドウの「スニペット」タブで CRUD
- 上下矢印ボタンによる並べ替え

### 含まない
- プレースホルダ変数展開（`{{date}}` など）
- リッチテキスト
- ドラッグ&ドロップ並べ替え
- エクスポート／インポート
- ホットキー再割当 UI

## 技術スタック

既存と同じ。Swift + SwiftUI + AppKit + SwiftData + Carbon。

## データモデル

既存の Snippet / SnippetFolder をそのまま使用（`Clipa/Storage/Models.swift` で実装済み）。

- `Snippet`: id, title, body, folderID (optional), order, createdAt
- `SnippetFolder`: id, name, parentID (常に nil、1 階層のみ), order

## アーキテクチャ

### 新規追加ファイル
- `Clipa/Clipa/Menu/SnippetMenuBuilder.swift`
- `Clipa/Clipa/Settings/SnippetsSettingsView.swift`
- `Clipa/ClipaTests/SnippetStoreTests.swift`

### 変更ファイル
- `Clipa/Clipa/Storage/Store.swift` — スニペット・フォルダ CRUD API 追加
- `Clipa/Clipa/Core/Paster.swift` — `paste(snippetBody:)` 追加
- `Clipa/Clipa/AppDelegate.swift` — SnippetMenuBuilder 生成、⌘⇧B 登録
- `Clipa/Clipa/Settings/SettingsWindow.swift` — 「スニペット」タブ追加

## Store API 追加

```swift
enum OrderDirection { case up, down }

// 読み取り
func allFolders() async throws -> [SnippetFolder]
func rootSnippets() async throws -> [Snippet]
func snippets(in folderID: UUID?) async throws -> [Snippet]

// 作成
func createFolder(name: String) async throws -> SnippetFolder
func createSnippet(title: String, body: String, folderID: UUID?) async throws -> Snippet

// 更新
func updateSnippet(_ snippet: Snippet, title: String, body: String) async throws
func renameFolder(_ folder: SnippetFolder, name: String) async throws
func moveSnippet(_ snippet: Snippet, to folderID: UUID?) async throws

// 削除
func deleteFolder(_ folder: SnippetFolder) async throws  // 中のスニペットはルートへ移動
func deleteSnippet(_ snippet: Snippet) async throws

// 並べ替え
func reorderSnippet(_ snippet: Snippet, direction: OrderDirection) async throws
func reorderFolder(_ folder: SnippetFolder, direction: OrderDirection) async throws
```

### 並べ替えの実装方針
`order` は整数。reorder 時は隣接要素と swap。最初に order が未設定なら `allFolders()` / `snippets(in:)` でフェッチ順に 0, 1, 2... を振って正規化。

### フォルダ削除時の挙動
フォルダを削除する前に、そのフォルダ内のスニペットを全て `folderID = nil`（ルート）に移動してから削除する。削除トランザクションの前後で order の整合性を維持。

## ⌘⇧B メニュー構造

```
⌘⇧B 押下
  ↓
SnippetMenuBuilder.buildMenu()
  ├─ ルート直下のスニペット（order 昇順）
  │   ├─ [1] Title1
  │   ├─ [2] Title2
  │   └─ ...
  ├─ ─── 区切り ───
  ├─ 📁 フォルダA  ▶ サブメニュー
  │      ├─ スニペットA1
  │      └─ スニペットA2
  ├─ 📁 フォルダB  ▶
  └─ ───
```

- ルート直下の先頭 9 件に数字ショートカット `1〜9`
- サブメニュー内は数字なし
- スニペット 0 件時: "スニペットがありません（設定から追加）" disabled
- 末尾に「設定…」「Clipa を終了」

## ペーストフロー

```
スニペット選択
  ↓
Paster.paste(snippetBody: "...")
  ├─ monitor?.ignoreNextChange()
  ├─ pasteboard.clearContents()
  ├─ pasteboard.setString(body, .string)
  └─ sendCommandV()  // 既存
```

スニペットは履歴（ClipItem）に残さない。

## ホットキー登録

AppDelegate で ⌘⇧V に加えて ⌘⇧B を登録:

```swift
let cmdShift = UInt32(cmdKey | shiftKey)
hotKeys.register(keyCode: UInt32(kVK_ANSI_B), modifiers: cmdShift) { [weak self] in
    self?.snippetMenuController.popUpAtCursor()
}
```

⌘⇧V 登録失敗と同様、失敗時はアラート。⌘⇧V 側は独立して動作継続。

## 設定ウィンドウ「スニペット」タブ

### レイアウト（HSplitView）

左ペイン: フォルダ一覧
- 固定項目「ルート」を最上部（削除・並べ替え不可）
- フォルダを order 昇順表示
- 下部ボタン: `[+]`（新規フォルダ）, `[−]`（削除、確認ダイアログ）, `[↑][↓]`（並べ替え）

右ペイン: スニペット一覧 + エディタ
- 上半分: 選択フォルダ（またはルート）のスニペット一覧
  - 各行: タイトル + `[↑][↓]`
  - `[+ 新規追加]` ボタン
- 下半分: 選択スニペットの編集
  - タイトル: `TextField`
  - 本文: `TextEditor`（複数行、最小 6 行）
  - `[削除]`（確認ダイアログ）, `[保存]`（dirty 時のみ enabled）

### 状態管理

`SnippetsViewModel` (`@Observable`) を導入:
```swift
@Observable
final class SnippetsViewModel {
    var selectedFolderID: UUID?     // nil = ルート
    var selectedSnippetID: UUID?
    var editingTitle: String = ""
    var editingBody: String = ""
    var isDirty: Bool = false
    var folders: [SnippetFolder] = []
    var snippetsInSelection: [Snippet] = []
}
```

Store 操作後は明示的に再フェッチしてプロパティ更新。

## エラー処理

- SwiftData 書き込み失敗: アラート表示（設定画面内）、操作はロールバック
- ⌘⇧B 登録失敗: アラートで警告、アプリは起動継続
- メニュー構築中の例外: ログ出力のみ、メニューは空で表示

## テスト方針

### ユニットテスト（`SnippetStoreTests`）
- createSnippet / createFolder で期待通り insert される
- snippets(in: nil) はルート直下のみ返す
- moveSnippet で folderID が更新される
- deleteFolder で中のスニペットがルートに移る
- reorderSnippet/Folder で隣接要素と swap される
- updateSnippet で title/body 反映

### 手動テスト
- ⌘⇧B でメニュー表示、選択でペースト
- フォルダ CRUD、スニペット CRUD、並べ替え
- ルート直下のスニペットとフォルダ内スニペットが混在できる
- フォルダ削除時に中のスニペットがルートに移動する
- 再起動後にデータが残る

## MVP 完了条件

1. ⌘⇧B でスニペットメニューが開く
2. メニュー選択でアクティブアプリへペーストされる
3. 設定 > スニペットタブで CRUD・並べ替え・フォルダ移動が動く
4. フォルダ削除時、中のスニペットがルートへ移動する
5. 新規 SnippetStoreTests が全 PASS、既存 14 テストも PASS

## 後続（今回のスコープ外）

- プレースホルダ変数
- ドラッグ&ドロップ並べ替え
- エクスポート／インポート
- ホットキー再割当 UI
- スニペット検索フィールド
