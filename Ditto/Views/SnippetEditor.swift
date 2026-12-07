//
//  SnippetEditor.swift
//  Ditto
//
//  Sheet for creating or editing a snippet. Handles both cases: pass an
//  existing snippet to edit it, or nil to create a new one.
//

import SwiftUI
import SwiftData

struct SnippetEditor: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Category.sortIndex) private var categories: [Category]

    /// The snippet being edited, or nil when creating a new one.
    var snippet: Snippet?
    /// Pre-selected category when creating from within a category.
    var defaultCategory: Category?
    /// Pre-filled content (e.g. when creating from a paste).
    var defaultContent: String = ""

    @State private var title = ""
    @State private var content = ""
    @State private var selectedCategory: Category?
    @State private var saveError: String?
    /// The snippet's values when the editor opened. Saving writes only the
    /// fields that differ from these, so a field changed on another device
    /// while the editor was open keeps its newer value.
    @State private var original: Original?

    private struct Original {
        let uuid: UUID?
        let title: String
        let content: String
        let categoryID: UUID?
    }

    private enum Field { case content, name, category }
    @FocusState private var focus: Field?

    private var isEditing: Bool { snippet != nil }

    private var isEmpty: Bool {
        content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(isEditing ? "Edit Snippet" : "New Snippet")
                .font(.title2.bold())

            field("Name (optional)") {
                TextField("e.g. Daily content tags", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .focused($focus, equals: .name)
            }

            field("Content", trailing: "\(content.count) characters") {
                TextEditor(text: $content)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .frame(height: 150)
                    .padding(6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(nsColor: .textBackgroundColor))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(.quaternary)
                    )
                    .focused($focus, equals: .content)
                    // TextEditor would insert a literal tab; move focus instead.
                    // Tab goes on to Category when Keyboard Navigation lets
                    // pop-up buttons take focus, else wraps to Name.
                    // Shift-Tab goes back to Name; it can arrive as Tab with
                    // Shift held or as a backtab character.
                    .onKeyPress(keys: [.tab, KeyEquivalent("\u{19}")]) { press in
                        let forward = press.key == .tab && !press.modifiers.contains(.shift)
                        focus = forward && NSApp.isFullKeyboardAccessEnabled ? .category : .name
                        return .handled
                    }
            }

            field("Category") {
                Picker("Category", selection: $selectedCategory) {
                    Text("None").tag(Category?.none)
                    ForEach(categories) { category in
                        Label(category.name, systemImage: category.symbolName)
                            .tag(Category?.some(category))
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .focused($focus, equals: .category)
            }

            Spacer(minLength: 0)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isEditing ? "Save" : "Add") { save() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460, height: 470)
        // Cursor starts in Name (the first field); Tab drops into Content.
        .defaultFocus($focus, .name)
        .onAppear(perform: loadInitialValues)
        .alert("Couldn't save the snippet", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }

    /// A left-aligned labelled field, optional trailing label (e.g. char count).
    @ViewBuilder
    private func field<Content: View>(
        _ label: String,
        trailing: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if let trailing {
                    Text(trailing)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            content()
        }
    }

    private func loadInitialValues() {
        if let snippet {
            title = snippet.title
            content = snippet.content
            selectedCategory = snippet.category
            original = Original(uuid: snippet.uuid, title: snippet.title,
                                content: snippet.content, categoryID: snippet.category?.uuid)
        } else {
            content = defaultContent
            selectedCategory = defaultCategory
        }
    }

    private func save() {
        let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedContent.isEmpty else { return }

        if snippet != nil {
            guard let original, let current = currentRow(original.uuid) else {
                saveError = "This snippet was deleted, possibly on another device. Copy your text before closing the editor."
                return
            }
            // changeUndoably saves, and reports a failed save itself.
            let saved = modelContext.changeUndoably(actionName: "Edit Snippet") {
                if title != original.title { current.title = title }
                if content != original.content { current.content = content }
                if selectedCategory?.uuid != original.categoryID { current.category = selectedCategory }
            }
            if saved { dismiss() }
            return
        }
        modelContext.insertUndoably(actionName: "New Snippet") {
            modelContext.insert(Snippet(title: title, content: content,
                                        sortIndex: Snippet.topSortIndex(in: modelContext),
                                        category: selectedCategory))
        }
        do {
            try modelContext.save()
        } catch {
            saveError = error.localizedDescription
            return
        }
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
}
