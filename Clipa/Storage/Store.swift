import Foundation
import SwiftData

enum OrderDirection {
    case up
    case down
}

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

    // MARK: - Folder / Snippet 読み取り

    func allFolders() async throws -> [SnippetFolder] {
        let descriptor = FetchDescriptor<SnippetFolder>(
            sortBy: [SortDescriptor(\.order, order: .forward)]
        )
        return try context.fetch(descriptor)
    }

    func rootSnippets() async throws -> [Snippet] {
        try await snippets(in: nil)
    }

    func snippets(in folderID: UUID?) async throws -> [Snippet] {
        let descriptor = FetchDescriptor<Snippet>(
            sortBy: [SortDescriptor(\.order, order: .forward)]
        )
        let all = try context.fetch(descriptor)
        return all.filter { $0.folderID == folderID }
    }

    // MARK: - 作成

    func createFolder(name: String) async throws -> SnippetFolder {
        let existing = try await allFolders()
        let order = existing.count
        let folder = SnippetFolder(name: name, parentID: nil, order: order)
        context.insert(folder)
        try context.save()
        return folder
    }

    func createSnippet(title: String, body: String, folderID: UUID?) async throws -> Snippet {
        let existing = try await snippets(in: folderID)
        let order = existing.count
        let snippet = Snippet(title: title, body: body, folderID: folderID, order: order)
        context.insert(snippet)
        try context.save()
        return snippet
    }

    // MARK: - 更新

    func updateSnippet(_ snippet: Snippet, title: String, body: String) async throws {
        snippet.title = title
        snippet.body = body
        try context.save()
    }

    func renameFolder(_ folder: SnippetFolder, name: String) async throws {
        folder.name = name
        try context.save()
    }

    func moveSnippet(_ snippet: Snippet, to folderID: UUID?) async throws {
        let targetSiblings = try await snippets(in: folderID)
        snippet.folderID = folderID
        snippet.order = targetSiblings.count
        try context.save()
    }

    // MARK: - 削除

    func deleteSnippet(_ snippet: Snippet) async throws {
        context.delete(snippet)
        try context.save()
    }

    func deleteFolder(_ folder: SnippetFolder) async throws {
        let inside = try await snippets(in: folder.id)
        let rootCount = try await rootSnippets().count
        for (i, s) in inside.enumerated() {
            s.folderID = nil
            s.order = rootCount + i
        }
        context.delete(folder)
        try context.save()
    }

    // MARK: - 並べ替え

    func reorderSnippet(_ snippet: Snippet, direction: OrderDirection) async throws {
        var siblings = try await snippets(in: snippet.folderID)
        guard let idx = siblings.firstIndex(where: { $0.id == snippet.id }) else { return }
        let targetIdx: Int
        switch direction {
        case .up: targetIdx = idx - 1
        case .down: targetIdx = idx + 1
        }
        guard siblings.indices.contains(targetIdx) else { return }
        siblings.swapAt(idx, targetIdx)
        for (i, s) in siblings.enumerated() {
            s.order = i
        }
        try context.save()
    }

    func reorderFolder(_ folder: SnippetFolder, direction: OrderDirection) async throws {
        var folders = try await allFolders()
        guard let idx = folders.firstIndex(where: { $0.id == folder.id }) else { return }
        let targetIdx: Int
        switch direction {
        case .up: targetIdx = idx - 1
        case .down: targetIdx = idx + 1
        }
        guard folders.indices.contains(targetIdx) else { return }
        folders.swapAt(idx, targetIdx)
        for (i, f) in folders.enumerated() {
            f.order = i
        }
        try context.save()
    }
}
