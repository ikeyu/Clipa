import Foundation
import AppKit
import Carbon.HIToolbox

@MainActor
final class Paster {
    weak var monitor: ClipboardMonitor?

    init(monitor: ClipboardMonitor? = nil) {
        self.monitor = monitor
    }

    func paste(item: ClipItem) {
        monitor?.ignoreNextChange()
        let pb = NSPasteboard.general
        pb.clearContents()

        switch item.kind {
        case .text:
            if let text = item.text {
                pb.setString(text, forType: .string)
            }
        case .image:
            if let data = item.imageData, let image = NSImage(data: data) {
                pb.writeObjects([image])
            }
        case .file:
            let urls = item.fileURLs.map { URL(fileURLWithPath: $0) as NSURL }
            if !urls.isEmpty {
                pb.writeObjects(urls)
            }
        }

        item.lastUsedAt = Date()
        sendCommandV()
    }

    /// CGEvent で ⌘V を合成送信
    private func sendCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let vKey = CGKeyCode(kVK_ANSI_V)
        let down = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}
