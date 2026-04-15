import XCTest
import SwiftData
@testable import Clipa

@MainActor
final class SnippetStoreTests: XCTestCase {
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

    func test_createFolder_insertsAndOrderStartsAtZero() async throws {
        let f1 = try await store.createFolder(name: "A")
        let f2 = try await store.createFolder(name: "B")
        let folders = try await store.allFolders()
        XCTAssertEqual(folders.count, 2)
        XCTAssertEqual(folders.map(\.name), ["A", "B"])
        XCTAssertEqual(folders.map(\.order), [0, 1])
        XCTAssertNotEqual(f1.id, f2.id)
    }

    func test_createSnippet_atRoot_hasNilFolderID() async throws {
        let s = try await store.createSnippet(title: "greet", body: "Hello", folderID: nil)
        XCTAssertNil(s.folderID)
        let roots = try await store.rootSnippets()
        XCTAssertEqual(roots.count, 1)
        XCTAssertEqual(roots.first?.title, "greet")
    }

    func test_createSnippet_inFolder_listedInSnippetsInFolder() async throws {
        let folder = try await store.createFolder(name: "A")
        let s = try await store.createSnippet(title: "t1", body: "b1", folderID: folder.id)
        let snippets = try await store.snippets(in: folder.id)
        XCTAssertEqual(snippets.count, 1)
        XCTAssertEqual(snippets.first?.id, s.id)
        let roots = try await store.rootSnippets()
        XCTAssertEqual(roots.count, 0)
    }

    func test_snippetsInNil_returnsRoot() async throws {
        _ = try await store.createSnippet(title: "r1", body: "", folderID: nil)
        let folder = try await store.createFolder(name: "A")
        _ = try await store.createSnippet(title: "f1", body: "", folderID: folder.id)
        let rootViaNil = try await store.snippets(in: nil)
        XCTAssertEqual(rootViaNil.map(\.title), ["r1"])
    }

    func test_updateSnippet_changesTitleAndBody() async throws {
        let s = try await store.createSnippet(title: "old", body: "ob", folderID: nil)
        try await store.updateSnippet(s, title: "new", body: "nb")
        let roots = try await store.rootSnippets()
        XCTAssertEqual(roots.first?.title, "new")
        XCTAssertEqual(roots.first?.body, "nb")
    }

    func test_renameFolder_changesName() async throws {
        let f = try await store.createFolder(name: "Old")
        try await store.renameFolder(f, name: "New")
        let folders = try await store.allFolders()
        XCTAssertEqual(folders.first?.name, "New")
    }

    func test_moveSnippet_changesFolderID() async throws {
        let folder = try await store.createFolder(name: "A")
        let s = try await store.createSnippet(title: "s", body: "", folderID: nil)
        try await store.moveSnippet(s, to: folder.id)
        let rootCount = try await store.rootSnippets().count
        let folderCount = try await store.snippets(in: folder.id).count
        XCTAssertEqual(rootCount, 0)
        XCTAssertEqual(folderCount, 1)
    }

    func test_deleteSnippet_removesIt() async throws {
        let s = try await store.createSnippet(title: "x", body: "", folderID: nil)
        try await store.deleteSnippet(s)
        let rootCount = try await store.rootSnippets().count
        XCTAssertEqual(rootCount, 0)
    }

    func test_deleteFolder_movesSnippetsToRoot() async throws {
        let folder = try await store.createFolder(name: "A")
        _ = try await store.createSnippet(title: "s1", body: "", folderID: folder.id)
        _ = try await store.createSnippet(title: "s2", body: "", folderID: folder.id)
        try await store.deleteFolder(folder)
        let roots = try await store.rootSnippets()
        XCTAssertEqual(roots.count, 2)
        XCTAssertEqual(Set(roots.map(\.title)), Set(["s1", "s2"]))
        let folderCount = try await store.allFolders().count
        XCTAssertEqual(folderCount, 0)
    }

    func test_reorderSnippet_up_swapsWithPrevious() async throws {
        let a = try await store.createSnippet(title: "a", body: "", folderID: nil)
        let b = try await store.createSnippet(title: "b", body: "", folderID: nil)
        let c = try await store.createSnippet(title: "c", body: "", folderID: nil)
        try await store.reorderSnippet(b, direction: .up)
        let roots = try await store.rootSnippets()
        XCTAssertEqual(roots.map(\.title), ["b", "a", "c"])
        XCTAssertNotNil(a)
        XCTAssertNotNil(c)
    }

    func test_reorderSnippet_down_swapsWithNext() async throws {
        _ = try await store.createSnippet(title: "a", body: "", folderID: nil)
        let b = try await store.createSnippet(title: "b", body: "", folderID: nil)
        _ = try await store.createSnippet(title: "c", body: "", folderID: nil)
        try await store.reorderSnippet(b, direction: .down)
        let roots = try await store.rootSnippets()
        XCTAssertEqual(roots.map(\.title), ["a", "c", "b"])
    }

    func test_reorderSnippet_atEdge_noop() async throws {
        let a = try await store.createSnippet(title: "a", body: "", folderID: nil)
        _ = try await store.createSnippet(title: "b", body: "", folderID: nil)
        try await store.reorderSnippet(a, direction: .up)
        let roots = try await store.rootSnippets()
        XCTAssertEqual(roots.map(\.title), ["a", "b"])
    }

    func test_reorderFolder_down_swapsWithNext() async throws {
        let a = try await store.createFolder(name: "A")
        _ = try await store.createFolder(name: "B")
        try await store.reorderFolder(a, direction: .down)
        let folders = try await store.allFolders()
        XCTAssertEqual(folders.map(\.name), ["B", "A"])
    }
}
