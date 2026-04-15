import Foundation
import SwiftData

@MainActor
final class Store {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init(container: ModelContainer) {
        self.container = container
    }

    func upsert(_ item: ClipItem) async throws {
        let all = try context.fetch(FetchDescriptor<ClipItem>())
        if let existing = all.first(where: { $0.hash == item.hash }) {
            existing.lastUsedAt = Date()
        } else {
            context.insert(item)
        }
        try context.save()
    }

    func recentClipItems(limit: Int) async throws -> [ClipItem] {
        let all = try context.fetch(FetchDescriptor<ClipItem>())
        let sorted = all.sorted { $0.createdAt > $1.createdAt }
        return Array(sorted.prefix(limit))
    }

    func trimClipItems(textLimit: Int, imageLimit: Int) async throws {
        try trimKind(.text, limit: textLimit)
        try trimKind(.image, limit: imageLimit)
        try context.save()
    }

    private func trimKind(_ kind: ClipKind, limit: Int) throws {
        let all = try context.fetch(FetchDescriptor<ClipItem>())
        let unpinned = all
            .filter { $0.isPinned == false && $0.kind == kind }
            .sorted { $0.createdAt > $1.createdAt }
        guard unpinned.count > limit else { return }
        for old in unpinned[limit...] {
            context.delete(old)
        }
    }

    func togglePin(_ item: ClipItem) async throws {
        item.isPinned.toggle()
        try context.save()
    }

    func deleteAll() async throws {
        try context.delete(model: ClipItem.self)
        try context.save()
    }
}
