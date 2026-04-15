import SwiftUI
import AppKit

struct ExclusionsSettingsView: View {
    @State private var userExcluded: [String] = []
    @State private var showingAdd = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("デフォルト除外（変更不可）")
                .font(.headline)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(ExclusionGuard.defaultExcludedBundleIDs).sorted(), id: \.self) { id in
                    Text(id)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.leading, 8)

            Divider()

            HStack {
                Text("ユーザー追加").font(.headline)
                Spacer()
                Button("+ 追加…") { showingAdd = true }
            }

            List {
                if userExcluded.isEmpty {
                    Text("なし")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(userExcluded, id: \.self) { bundleID in
                        HStack {
                            Text(bundleID)
                            Spacer()
                            Button(role: .destructive) {
                                ExclusionListStore.shared.remove(bundleID)
                                reload()
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
            .frame(minHeight: 160)
        }
        .padding()
        .onAppear { reload() }
        .sheet(isPresented: $showingAdd, onDismiss: { reload() }) {
            AddExclusionSheet(isPresented: $showingAdd)
        }
    }

    private func reload() {
        userExcluded = ExclusionListStore.shared.userExcluded
    }
}

private struct AddExclusionSheet: View {
    @Binding var isPresented: Bool
    @State private var runningApps: [NSRunningApplication] = []
    @State private var selectedBundleID: String = ""
    @State private var manualBundleID: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("除外するアプリを追加").font(.headline)

            Text("起動中アプリから選ぶ")
                .font(.subheadline)
            Picker("", selection: $selectedBundleID) {
                Text("--").tag("")
                ForEach(runningApps, id: \.self) { app in
                    let name = app.localizedName ?? "?"
                    let bid = app.bundleIdentifier ?? ""
                    Text("\(name) (\(bid))").tag(bid)
                }
            }
            .labelsHidden()

            Divider()

            Text("または bundle ID を直接入力")
                .font(.subheadline)
            TextField("com.example.app", text: $manualBundleID)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("キャンセル") { isPresented = false }
                Spacer()
                Button("追加") {
                    let id = manualBundleID.trimmingCharacters(in: .whitespaces).isEmpty
                        ? selectedBundleID
                        : manualBundleID.trimmingCharacters(in: .whitespaces)
                    if !id.isEmpty {
                        ExclusionListStore.shared.add(id)
                    }
                    isPresented = false
                }
                .disabled(selectedBundleID.isEmpty && manualBundleID.trimmingCharacters(in: .whitespaces).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 480)
        .onAppear {
            runningApps = NSWorkspace.shared.runningApplications
                .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
                .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
        }
    }
}
