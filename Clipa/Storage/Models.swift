import Foundation
import SwiftData

enum ClipKind: String, Codable {
    case text
    case image
    case file
}

@Model
nonisolated final class ClipItem {
    var id: UUID
    var kindRaw: String
    var text: String?
    var imageData: Data?
    var fileURLsJSON: String
    var sourceBundleID: String?
    var isPinned: Bool
    var createdAt: Date
    var lastUsedAt: Date?
    var contentHash: String

    init(
        id: UUID = UUID(),
        kind: ClipKind,
        text: String? = nil,
        imageData: Data? = nil,
        fileURLs: [String] = [],
        sourceBundleID: String? = nil,
        isPinned: Bool = false,
        createdAt: Date = Date(),
        lastUsedAt: Date? = nil,
        hash: String
    ) {
        self.id = id
        self.kindRaw = kind.rawValue
        self.text = text
        self.imageData = imageData
        if let data = try? JSONEncoder().encode(fileURLs),
           let s = String(data: data, encoding: .utf8) {
            self.fileURLsJSON = s
        } else {
            self.fileURLsJSON = "[]"
        }
        self.sourceBundleID = sourceBundleID
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt
        self.contentHash = hash
    }
}

extension ClipItem {
    nonisolated var hash: String {
        get { contentHash }
        set { contentHash = newValue }
    }
}

extension ClipItem {
    nonisolated var kind: ClipKind {
        get { ClipKind(rawValue: kindRaw) ?? .text }
        set { kindRaw = newValue.rawValue }
    }

    nonisolated var fileURLs: [String] {
        get {
            guard let data = fileURLsJSON.data(using: .utf8),
                  let arr = try? JSONDecoder().decode([String].self, from: data) else { return [] }
            return arr
        }
        set {
            if let data = try? JSONEncoder().encode(newValue),
               let s = String(data: data, encoding: .utf8) {
                fileURLsJSON = s
            } else {
                fileURLsJSON = "[]"
            }
        }
    }
}

@Model
nonisolated final class SnippetFolder {
    var id: UUID
    var name: String
    var parentID: UUID?
    var order: Int

    init(id: UUID = UUID(), name: String, parentID: UUID? = nil, order: Int = 0) {
        self.id = id
        self.name = name
        self.parentID = parentID
        self.order = order
    }
}

@Model
nonisolated final class Snippet {
    var id: UUID
    var title: String
    var body: String
    var folderID: UUID?
    var order: Int
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        body: String,
        folderID: UUID? = nil,
        order: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.folderID = folderID
        self.order = order
        self.createdAt = createdAt
    }
}
