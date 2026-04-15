import Foundation
import AppKit
import SwiftUI
import SwiftData
import Carbon.HIToolbox

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var container: ModelContainer!
    var store: Store!
    var monitor: ClipboardMonitor!
    var paster: Paster!
    var hotKeys: HotKeyManager!
    var statusController: StatusItemController!
    var snippetMenuBuilder: SnippetMenuBuilder!
    var settingsWindowController: NSWindowController?

    private let textLimit = 100
    private let imageLimit = 10

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupContainer()
        setupPipeline()
        setupHotKeys()
        setupSettingsObserver()
        requestAccessibilityIfNeeded()
    }

    private func setupContainer() {
        do {
            container = try ModelContainer(for: ClipItem.self, Snippet.self, SnippetFolder.self)
            store = Store(container: container)
        } catch {
            NSLog("Clipa: SwiftData 初期化失敗 \(error)")
            fatalError("SwiftData 初期化失敗")
        }
    }

    private func setupPipeline() {
        paster = Paster()
        monitor = ClipboardMonitor(onCapture: { [weak self] captured in
            Task { @MainActor in
                await self?.handleCapture(captured)
            }
        })
        paster.monitor = monitor
        let builder = HistoryMenuBuilder(store: store, paster: paster)
        statusController = StatusItemController(builder: builder)
        monitor.start()
        snippetMenuBuilder = SnippetMenuBuilder(store: store, paster: paster)
    }

    private func handleCapture(_ captured: CapturedClip) async {
        let hash: String
        switch captured.kind {
        case .text:
            hash = HashComputer.hash(text: captured.text ?? "")
        case .image:
            hash = HashComputer.hash(data: captured.imageData ?? Data())
        case .file:
            hash = HashComputer.hash(text: (captured.fileURLs ?? []).joined(separator: "\n"))
        }
        let item = ClipItem(
            kind: captured.kind,
            text: captured.text,
            imageData: captured.imageData,
            fileURLs: captured.fileURLs ?? [],
            sourceBundleID: captured.sourceBundleID,
            hash: hash
        )
        do {
            try await store.upsert(item)
            try await store.trimClipItems(textLimit: textLimit, imageLimit: imageLimit)
        } catch {
            NSLog("Clipa: upsert/trim 失敗 \(error)")
        }
    }

    private func setupHotKeys() {
        hotKeys = HotKeyManager()
        let cmdShift: UInt32 = UInt32(cmdKey | shiftKey)
        let ok = hotKeys.register(keyCode: UInt32(kVK_ANSI_V), modifiers: cmdShift) { [weak self] in
            self?.statusController.popUpAtCursor()
        }
        if !ok {
            let alert = NSAlert()
            alert.messageText = "ホットキー登録失敗"
            alert.informativeText = "⌘⇧V が他アプリと競合している可能性があります。"
            alert.runModal()
        }
        let okB = hotKeys.register(keyCode: UInt32(kVK_ANSI_B), modifiers: cmdShift) { [weak self] in
            self?.snippetMenuBuilder.popUpAtCursor()
        }
        if !okB {
            let alert = NSAlert()
            alert.messageText = "スニペットホットキー登録失敗"
            alert.informativeText = "⌘⇧B が他アプリと競合している可能性があります。"
            alert.runModal()
        }
    }

    private func setupSettingsObserver() {
        NotificationCenter.default.addObserver(
            forName: .clipaOpenSettings,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.openSettings() }
        }
    }

    private func openSettings() {
        if let wc = settingsWindowController {
            wc.showWindow(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 440),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Clipa 設定"
        window.center()
        window.contentView = NSHostingView(rootView: SettingsView(store: store))
        let wc = NSWindowController(window: window)
        settingsWindowController = wc
        wc.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func requestAccessibilityIfNeeded() {
        let trusted = AXIsProcessTrustedWithOptions(
            [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        )
        if !trusted {
            NSLog("Clipa: アクセシビリティ権限未許可 — ⌘V の合成送信ができません")
        }
    }
}
