import SwiftUI
import SwiftData

struct SnippetEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Category.sortIndex) private var categories: [Category]

    var snippet: Snippet?
    var defaultCategory: Category?
    /// Called after a new snippet is saved, so the library can show it.
    var onAdded: (Snippet) -> Void = { _ in }

    @State private var title = ""
    @State private var content = ""
    @State private var selectedCategory: Category?
    @State private var isConfirmingDelete = false
    /// The category list is pushed and popped through this path, not through
    /// `dismiss`: a navigation-link Picker's `dismiss` closed the whole sheet.
    @State private var path: [CategoryRoute] = []
    /// `onAppear` runs again each time the category list pops back; load the
    /// draft only once, or the pick is overwritten by `defaultCategory`.
    @State private var didLoad = false
    @State private var saveError: String?
    /// The snippet's values when the editor opened. Saving writes only the
    /// fields that differ from these, so a field changed on another device
    /// while the editor was open keeps its newer value.
    @State private var original: (uuid: UUID?, title: String, content: String, categoryID: UUID?)?
    @FocusState private var nameFocused: Bool

    private var isEditing: Bool { snippet != nil }
    private var isEmpty: Bool { content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The sheet takes on its category's color, so you can see where a
    /// snippet will live before you save it.
    private var accent: Color {
        selectedCategory.map { SnippetColor.color(for: $0.colorName) } ?? .blue
    }

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                Section("Name") {
                    TextField("Optional — e.g. Daily hashtags", text: $title)
                        .focused($nameFocused)
                        .submitLabel(.next)
                }

                Section {
                    TextEditor(text: $content)
                        .frame(minHeight: 140)
                } header: {
                    HStack {
                        Text("Content")
                        Spacer()
                        if isEmpty {
                            // The system Paste button reads the clipboard
                            // without the "allow paste" prompt.
                            PasteButton(payloadType: String.self) { strings in
                                guard let text = strings.first else { return }
                                content = text
                            }
                            .labelStyle(.titleAndIcon)
                            .buttonBorderShape(.capsule)
                            .controlSize(.small)
                        }
                    }
                } footer: {
                    HStack {
                        if let url = URL(string: content.trimmingCharacters(in: .whitespacesAndNewlines)),
                           url.scheme?.hasPrefix("http") == true, let host = url.host() {
                            Label(host, systemImage: "link")
                        }
                        Spacer()
                        Text(content.count == 1 ? "1 character" : "\(content.count) characters")
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    .animation(.snappy, value: content.count)
                }

                Section {
                    categoryPicker
                }

                if isEditing {
                    Section {
                        Button("Delete Snippet", role: .destructive) {
                            isConfirmingDelete = true
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .tint(accent)
            .animation(.snappy, value: selectedCategory?.persistentModelID)
            .navigationTitle(isEditing ? "Edit Snippet" : "New Snippet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Save" : "Add", role: .confirm) { save() }
                        .disabled(isEmpty)
                }
            }
            .confirmationDialog("Delete this snippet?", isPresented: $isConfirmingDelete,
                                titleVisibility: .visible) {
                Button("Delete Snippet", role: .destructive) { deleteSnippet() }
            }
            .navigationDestination(for: CategoryRoute.self) { _ in categoryList }
            .sensoryFeedback(.selection, trigger: selectedCategory?.persistentModelID)
            .alert("Couldn't save the snippet", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
            .onAppear {
                guard !didLoad else { return }
                didLoad = true
                if let snippet {
                    title = snippet.title
                    content = snippet.content
                    selectedCategory = snippet.category
                    original = (snippet.uuid, snippet.title, snippet.content, snippet.category?.uuid)
                } else {
                    selectedCategory = defaultCategory
                    nameFocused = true
                }
            }
        }
    }

    /// A pushed list rather than a row of chips: it stays readable however
    /// many categories there are, and each row keeps its icon and color.
    private var categoryPicker: some View {
        NavigationLink(value: CategoryRoute.picker) {
            LabeledContent("Category") {
                Text(selectedCategory?.name ?? "None")
            }
        }
    }

    private var categoryList: some View {
        List {
            categoryRow(nil)
            ForEach(categories) { categoryRow($0) }
        }
        .navigationTitle("Category")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func categoryRow(_ category: Category?) -> some View {
        Button {
            selectedCategory = category
            if !path.isEmpty { path.removeLast() }
        } label: {
            HStack {
                categoryLabel(category)
                    .foregroundStyle(.primary)
                Spacer()
                if selectedCategory?.persistentModelID == category?.persistentModelID {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(accent)
                }
            }
            .contentShape(Rectangle())
        }
    }

    private func categoryLabel(_ category: Category?) -> some View {
        Label {
            Text(category?.name ?? "None")
        } icon: {
            Image(systemName: category?.symbolName ?? "tray")
                .foregroundStyle(category.map { SnippetColor.color(for: $0.colorName) } ?? .gray)
        }
    }

    private func save() {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        // A category deleted (here or by sync) while the sheet was open is
        // dropped rather than saved as a dangling reference.
        let category = selectedCategory.flatMap { picked in
            categories.first { $0.persistentModelID == picked.persistentModelID }
        }
        var added: Snippet?
        if snippet != nil {
            guard let original, let current = currentRow(original.uuid) else {
                saveError = "This snippet was deleted, possibly on another device. Copy your text before closing the editor."
                return
            }
            do {
                try modelContext.changeUndoably(actionName: "Edit Snippet") {
                    if title != original.title { current.title = title }
                    if content != original.content { current.content = content }
                    if category?.uuid != original.categoryID { current.category = category }
                }
            } catch {
                saveError = error.localizedDescription
                return
            }
        } else {
            added = modelContext.insertUndoably(actionName: "New Snippet") {
                let new = Snippet(title: title, content: content,
                                  sortIndex: Snippet.topSortIndex(in: modelContext),
                                  category: category)
                modelContext.insert(new)
                return new
            }
        }
        do {
            try modelContext.save()
        } catch {
            saveError = error.localizedDescription
            return
        }
        if let added { onAdded(added) }
        dismiss()
    }

    /// The row with this UUID as it is now, after any iCloud changes that
    /// arrived while the editor was open; nil if it was deleted.
    private func currentRow(_ uuid: UUID?) -> Snippet? {
        guard let uuid else { return snippet }
        var descriptor = FetchDescriptor<Snippet>(predicate: #Predicate { $0.uuid == uuid })
        descriptor.fetchLimit = 1
        return (try? modelContext.fetch(descriptor))?.first
    }

    private func deleteSnippet() {
        guard let snippet else { return }
        modelContext.deleteUndoably(snippets: [snippet], actionName: "Delete Snippet")
        dismiss()
    }
}

private enum CategoryRoute: Hashable { case picker }
