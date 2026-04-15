import XCTest
import SwiftData
@testable import Clipa

@MainActor
final class StoreTests: XCTestCase {
    var container: ModelContainer!
    var store: Store!

    override func setUp() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(
            for: ClipItem.self, Snippet.self, SnippetFolder.self,
            configurations: config
        )
        store = Store(container: container)
    }

    func test_upsertInsertsNewItem() async throws {
        let item = ClipItem(kind: .text, text: "hello", hash: "h1")
        try await store.upsert(item)
        let items = try await store.recentClipItems(limit: 10)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.text, "hello")
    }

    func test_upsertUpdatesLastUsedForDuplicate() async throws {
        let first = ClipItem(kind: .text, text: "hello", hash: "h1")
        try await store.upsert(first)
        let second = ClipItem(kind: .text, text: "hello", hash: "h1")
        try await store.upsert(second)
        let items = try await store.recentClipItems(limit: 10)
        XCTAssertEqual(items.count, 1)
        XCTAssertNotNil(items.first?.lastUsedAt)
    }

    func test_trimRemovesOldestUnpinnedBeyondLimit() async throws {
        for i in 0..<5 {
            let item = ClipItem(
                kind: .text,
                text: "t\(i)",
                createdAt: Date(timeIntervalSince1970: TimeInterval(i)),
                hash: "h\(i)"
            )
            try await store.upsert(item)
        }
        try await store.trimClipItems(textLimit: 3, imageLimit: 10)
        let items = try await store.recentClipItems(limit: 100)
        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(Set(items.compactMap { $0.text }), Set(["t2", "t3", "t4"]))
    }

    func test_trimKeepsPinnedEvenIfOld() async throws {
        for i in 0..<5 {
            let item = ClipItem(
                kind: .text,
                text: "t\(i)",
                isPinned: (i == 0),
                createdAt: Date(timeIntervalSince1970: TimeInterval(i)),
                hash: "h\(i)"
            )
            try await store.upsert(item)
        }
        try await store.trimClipItems(textLimit: 3, imageLimit: 10)
        let items = try await store.recentClipItems(limit: 100)
        XCTAssertEqual(items.count, 4)
        XCTAssertTrue(items.contains { $0.text == "t0" && $0.isPinned })
    }
}
