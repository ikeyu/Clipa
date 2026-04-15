import SwiftUI
import SwiftData

@MainActor
@Observable
final class SnippetsViewModel {
    let store: Store
    var folders: [SnippetFolder] = []
    var snippetsInSelection: [Snippet] = []
    var selectedFolderID: UUID? = nil   // nil = ルート
    var selectedSnippetID: UUID? = nil
    var editingTitle: String = ""
    var editingBody: String = ""
    var isDirty: Bool = false

    init(store: Store) {
        self.store = store
    }

    func load() async {
        folders = (try? await store.allFolders()) ?? []
        await loadSnippets()
    }

    func loadSnippets() async {
        snippetsInSelection = (try? await store.snippets(in: selectedFolderID)) ?? []
        syncEditingToSelection()
    }

    func selectFolder(_ id: UUID?) {
        selectedFolderID = id
        selectedSnippetID = nil
        Task { await loadSnippets() }
    }

    func selectSnippet(_ id: UUID?) {
        selectedSnippetID = id
        syncEditingToSelection()
    }

    func syncEditingToSelection() {
        if let id = selectedSnippetID,
           let s = snippetsInSelection.first(where: { $0.id == id }) {
            editingTitle = s.title
            editingBody = s.body
        } else {
            editingTitle = ""
            editingBody = ""
        }
        isDirty = false
    }

    var selectedSnippet: Snippet? {
        guard let id = selectedSnippetID else { return nil }
        return snippetsInSelection.first(where: { $0.id == id })
    }

    func createNewFolder(name: String) async {
        _ = try? await store.createFolder(name: name)
        await load()
    }

    func deleteSelectedFolder() async {
        guard let id = selectedFolderID,
              let folder = folders.first(where: { $0.id == id }) else { return }
        try? await store.deleteFolder(folder)
        selectedFolderID = nil
        await load()
    }

    func moveFolder(direction: OrderDirection) async {
        guard let id = selectedFolderID,
              let folder = folders.first(where: { $0.id == id }) else { return }
        try? await store.reorderFolder(folder, direction: direction)
        await load()
    }

    func createNewSnippet() async {
        let s = try? await store.createSnippet(
            title: "新規スニペット",
            body: "",
            folderID: selectedFolderID
        )
        await loadSnippets()
        selectedSnippetID = s?.id
        syncEditingToSelection()
    }

    func saveEditing() async {
        guard let s = selectedSnippet else { return }
        try? await store.updateSnippet(s, title: editingTitle, body: editingBody)
        await loadSnippets()
        isDirty = false
    }

    func deleteSelectedSnippet() async {
        guard let s = selectedSnippet else { return }
        try? await store.deleteSnippet(s)
        selectedSnippetID = nil
        await loadSnippets()
    }

    func moveSnippet(direction: OrderDirection) async {
        guard let s = selectedSnippet else { return }
        try? await store.reorderSnippet(s, direction: direction)
        await loadSnippets()
    }
}

struct SnippetsSettingsView: View {
    @State var vm: SnippetsViewModel
    @State private var showNewFolder = false
    @State private var newFolderName = ""

    init(store: Store) {
        _vm = State(initialValue: SnippetsViewModel(store: store))
    }

    var body: some View {
        HSplitView {
            folderPane
                .frame(minWidth: 180, idealWidth: 200)
            snippetPane
                .frame(minWidth: 320)
        }
        .task { await vm.load() }
        .alert("新規フォルダ", isPresented: $showNewFolder) {
            TextField("名前", text: $newFolderName)
            Button("作成") {
                Task {
                    let name = newFolderName.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty {
                        await vm.createNewFolder(name: name)
                    }
                }
            }
            Button("キャンセル", role: .cancel) {}
        }
    }

    private var folderPane: some View {
        VStack(spacing: 0) {
            List(selection: Binding(
                get: { vm.selectedFolderID },
                set: { vm.selectFolder($0) }
            )) {
                HStack {
                    Image(systemName: "tray")
                    Text("ルート")
                }
                .tag(UUID?.none)

                ForEach(vm.folders, id: \.id) { folder in
                    HStack {
                        Image(systemName: "folder")
                        Text(folder.name)
                    }
                    .tag(UUID?.some(folder.id))
                }
            }
            HStack(spacing: 4) {
                Button {
                    newFolderName = ""
                    showNewFolder = true
                } label: { Image(systemName: "plus") }
                Button { Task { await vm.deleteSelectedFolder() } } label: { Image(systemName: "minus") }
                    .disabled(vm.selectedFolderID == nil)
                Button { Task { await vm.moveFolder(direction: .up) } } label: { Image(systemName: "arrow.up") }
                    .disabled(vm.selectedFolderID == nil)
                Button { Task { await vm.moveFolder(direction: .down) } } label: { Image(systemName: "arrow.down") }
                    .disabled(vm.selectedFolderID == nil)
            }
            .padding(6)
        }
    }

    private var snippetPane: some View {
        VStack(spacing: 0) {
            List(selection: Binding(
                get: { vm.selectedSnippetID },
                set: { vm.selectSnippet($0) }
            )) {
                ForEach(vm.snippetsInSelection, id: \.id) { snippet in
                    HStack {
                        Text(snippet.title.isEmpty ? "(無題)" : snippet.title)
                        Spacer()
                        Button {
                            Task {
                                vm.selectedSnippetID = snippet.id
                                await vm.moveSnippet(direction: .up)
                            }
                        } label: { Image(systemName: "arrow.up") }
                            .buttonStyle(.borderless)
                        Button {
                            Task {
                                vm.selectedSnippetID = snippet.id
                                await vm.moveSnippet(direction: .down)
                            }
                        } label: { Image(systemName: "arrow.down") }
                            .buttonStyle(.borderless)
                    }
                    .tag(UUID?.some(snippet.id))
                }
            }
            .frame(minHeight: 120)

            HStack {
                Button("+ 新規追加") {
                    Task { await vm.createNewSnippet() }
                }
                Spacer()
            }
            .padding(6)

            Divider()

            editorForm
                .padding(8)
        }
    }

    private var editorForm: some View {
        VStack(alignment: .leading, spacing: 8) {
            if vm.selectedSnippet == nil {
                Text("スニペットを選択してください")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                TextField("タイトル", text: Binding(
                    get: { vm.editingTitle },
                    set: { vm.editingTitle = $0; vm.isDirty = true }
                ))
                .textFieldStyle(.roundedBorder)

                TextEditor(text: Binding(
                    get: { vm.editingBody },
                    set: { vm.editingBody = $0; vm.isDirty = true }
                ))
                .frame(minHeight: 120)
                .border(Color.gray.opacity(0.3))

                HStack {
                    Button("削除", role: .destructive) {
                        Task { await vm.deleteSelectedSnippet() }
                    }
                    Spacer()
                    Button("保存") {
                        Task { await vm.saveEditing() }
                    }
                    .disabled(!vm.isDirty)
                }
            }
        }
    }
}
