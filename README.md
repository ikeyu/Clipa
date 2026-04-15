# Clipa

Apple Silicon ネイティブなメニューバー型クリップボード管理アプリ。Clipy の代替として作成。

![platform](https://img.shields.io/badge/platform-macOS%2014%2B-blue) ![swift](https://img.shields.io/badge/Swift-5.9%2B-orange) ![license](https://img.shields.io/badge/license-MIT-green)

## 特徴

- **軽量**: Swift + SwiftUI + SwiftData でネイティブ実装
- **メニューバー常駐**: Dock アイコンなし（`LSUIElement`）
- **クリップボード履歴**: テキスト / 画像 / ファイル、ピン留め、重複検出、自動トリム
- **スニペット**: フォルダ階層で定型文を管理
- **グローバルホットキー**: `⌘⇧V` で履歴、`⌘⇧B` でスニペット
- **セキュア対応**: パスワードマネージャ等の除外、セキュア入力中の記録停止
- **永続化**: SwiftData で履歴・スニペットを保存

## 動作環境

- macOS 14 Sonoma 以上（Apple Silicon / Intel 両対応）
- Xcode 15 以上（ビルド時）

## インストール

### ビルドして使う

```bash
git clone https://github.com/ikeyu/Clipa.git
cd Clipa
open Clipa.xcodeproj
```

Xcode で Release ビルド（`Product > Archive` または `xcodebuild -configuration Release`）して `/Applications` にコピー。

```bash
xcodebuild -project Clipa.xcodeproj -scheme Clipa -configuration Release -derivedDataPath build build
cp -R build/Build/Products/Release/Clipa.app /Applications/
```

### 初回起動

1. `/Applications/Clipa.app` をダブルクリック
2. Gatekeeper が警告したら右クリック → 「開く」で一度だけ許可
3. システム設定 → プライバシーとセキュリティ → アクセシビリティ で Clipa を許可（`⌘V` 合成送信のため必須）

## 使い方

### 履歴

- テキスト・画像・ファイルをコピーすると自動で記録
- メニューバーアイコンをクリック、または `⌘⇧V` でメニュー表示
- `1〜9` の数字キーで即選択、または項目クリックでペースト
- `⌥` + クリックでピン留めトグル

### スニペット

- 設定 → スニペット タブで作成・編集・並べ替え
- ルート直下またはフォルダ内に配置
- `⌘⇧B` でメニュー表示、選択でペースト

### 除外アプリ

- 設定 → 除外 タブで追加・削除
- デフォルトで 1Password / Bitwarden / Keychain / LastPass を除外
- macOS のセキュア入力中（`sudo` パスワード入力など）は記録しない

### 自動起動

- 設定 → 一般 タブ → 「ログイン時に自動起動」トグル

## デフォルト設定

| 項目 | 値 |
|------|-----|
| テキスト履歴上限 | 100 件 |
| 画像履歴上限 | 10 件 |
| ポーリング間隔 | 0.5 秒 |
| 履歴ホットキー | `⌘⇧V` |
| スニペットホットキー | `⌘⇧B` |

## アーキテクチャ

```
Clipa.app
├─ ClipboardMonitor  — NSPasteboard ポーリング
├─ ExclusionGuard    — セキュア入力 / 除外 bundleID 判定
├─ Store (SwiftData) — ClipItem / Snippet / SnippetFolder
├─ HistoryMenuBuilder / SnippetMenuBuilder
├─ HotKeyManager (Carbon)
├─ Paster            — pasteboard 書き込み + CGEvent ⌘V
└─ SettingsWindow (SwiftUI)
```

## 開発

```bash
# テスト実行
xcodebuild -project Clipa.xcodeproj -scheme Clipa -configuration Debug \
  test -destination 'platform=macOS' -only-testing:ClipaTests
```

ユニットテストは純粋ロジック層（`HashComputer` / `ExclusionGuard` / `Store`）をカバー。

## ライセンス

[MIT License](LICENSE)
