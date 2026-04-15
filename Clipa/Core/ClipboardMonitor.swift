import Foundation
import AppKit

@MainActor
final class ClipboardMonitor {
    private var timer: Timer?
    private var lastChangeCount: Int
    private var ignoreNextChangeCounts: Set<Int> = []

    let guard_: ExclusionGuard
    let onCapture: (CapturedClip) -> Void

    init(
        guard_: ExclusionGuard = ExclusionGuard(),
        onCapture: @escaping (CapturedClip) -> Void
    ) {
        self.guard_ = guard_
        self.onCapture = onCapture
        self.lastChangeCount = NSPasteboard.general.changeCount
    }

    func start(interval: TimeInterval = 0.5) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Paster が書き込む直前に呼ぶ。現在の changeCount + 1 を無視対象にする。
    func ignoreNextChange() {
        ignoreNextChangeCounts.insert(NSPasteboard.general.changeCount + 1)
    }

    private func tick() {
        let pb = NSPasteboard.general
        let current = pb.changeCount
        guard current != lastChangeCount else { return }
        defer { lastChangeCount = current }

        if ignoreNextChangeCounts.remove(current) != nil {
            return
        }
        guard guard_.shouldCapture() else { return }
        guard let captured = readPasteboard(pb) else { return }
        onCapture(captured)
    }

    private func readPasteboard(_ pb: NSPasteboard) -> CapturedClip? {
        let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier

        // 優先順: image → file → text
        if let tiff = pb.data(forType: .tiff),
           let image = NSImage(data: tiff),
           let png = image.pngData() {
            return CapturedClip(kind: .image, imageData: png, sourceBundleID: bundleID)
        }
        if let urls = pb.readObjects(forClasses: [NSURL.self]) as? [URL], !urls.isEmpty,
           urls.allSatisfy({ $0.isFileURL }) {
            return CapturedClip(kind: .file, fileURLs: urls.map(\.path), sourceBundleID: bundleID)
        }
        if let text = pb.string(forType: .string),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return CapturedClip(kind: .text, text: text, sourceBundleID: bundleID)
        }
        return nil
    }
}

struct CapturedClip {
    var kind: ClipKind
    var text: String? = nil
    var imageData: Data? = nil
    var fileURLs: [String]? = nil
    var sourceBundleID: String? = nil
}

private extension NSImage {
    func pngData() -> Data? {
        guard let tiffRepresentation = tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiffRepresentation) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
}
