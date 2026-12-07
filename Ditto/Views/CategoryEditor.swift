//
//  CategoryEditor.swift
//  Ditto
//
//  Sheet for creating or editing a category: name, icon, and color.
//

import SwiftUI
import SwiftData

struct CategoryEditor: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var allCategories: [Category]

    var category: Category?

    @State private var name = ""
    @State private var symbolName = "tag.fill"
    @State private var colorName = "blue"
    @FocusState private var nameFocused: Bool
    /// The category's values when the editor opened. Saving writes only the
    /// fields that differ from these, so a field changed on another device
    /// while the editor was open keeps its newer value.
    @State private var original: (uuid: UUID?, name: String, symbolName: String, colorName: String)?

    private var isEditing: Bool { category != nil }
    private var accent: Color { SnippetColor.color(for: colorName) }

    /// Another category with this name, ignoring case and surrounding spaces.
    /// Names that differ only by case read as the same category, so they’re
    /// turned away here.
    private var namesake: Category? {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return nil }
        return allCategories.first {
            $0.persistentModelID != category?.persistentModelID
                && $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == key
        }
    }

    private let columns = [GridItem(.adaptive(minimum: 44), spacing: 8)]

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Name") {
                    HStack {
                        Image(systemName: symbolName)
                            .foregroundStyle(accent)
                            .frame(width: 24)
                        TextField(
                            text: $name,
                            prompt: Text("e.g. Hashtags").foregroundStyle(.secondary)
                        ) { EmptyView() }
                        .multilineTextAlignment(.leading)
                        .focused($nameFocused)
                    }
                    if let namesake {
                        Text("There’s already a category named “\(namesake.name)”.")
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                }

                Section("Color") {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(SnippetColor.allCases) { swatch in
                            let selected = colorName == swatch.rawValue
                            Button { colorName = swatch.rawValue } label: {
                                Circle()
                                    .fill(swatch.color)
                                    .frame(width: 30, height: 30)
                                    .overlay(
                                        Circle().strokeBorder(.primary, lineWidth: selected ? 2.5 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(swatch.displayName)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .help(swatch.displayName)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Icon") {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(CategorySymbol.options, id: \.self) { symbol in
                            let selected = symbolName == symbol
                            Button { symbolName = symbol } label: {
                                Image(systemName: symbol)
                                    .font(.system(size: 16))
                                    .frame(width: 38, height: 38)
                                    .foregroundStyle(selected ? .white : accent)
                                    .background(selected ? accent : accent.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(CategorySymbol.spokenName(for: symbol))
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isEditing ? "Save" : "Add") { save() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || namesake != nil)
            }
            .padding()
        }
        .frame(width: 420, height: 560)
        .navigationTitle(isEditing ? "Edit Category" : "New Category")
        .defaultFocus($nameFocused, true)
        .onAppear(perform: loadInitialValues)
    }

    private func loadInitialValues() {
        guard let category else {
            colorName = freshColor
            return
        }
        name = category.name
        symbolName = category.symbolName
        colorName = category.colorName
        original = (category.uuid, category.name, category.symbolName, category.colorName)
    }

    /// New categories start on a color the library isn't using yet, so a
    /// fresh category looks fresh instead of yet another blue.
    private var freshColor: String {
        let used = Set(allCategories.map(\.colorName))
        let preferred: [SnippetColor] = [.blue, .orange, .green, .purple, .pink, .teal,
                                         .indigo, .red, .mint, .gold, .cyan, .rose]
        return (preferred.first { !used.contains($0.rawValue) } ?? .blue).rawValue
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, namesake == nil else { return }

        if category != nil {
            // The row as it is now; gone if it was deleted on another device.
            guard let original, let current = currentRow(original.uuid) else {
                dismiss()
                return
            }
            let saved = modelContext.changeUndoably(actionName: "Edit Category") {
                if trimmed != original.name { current.name = trimmed }
                if symbolName != original.symbolName { current.symbolName = symbolName }
                if colorName != original.colorName { current.colorName = colorName }
            }
            guard saved else { return }
        } else {
            let nextIndex = (allCategories.map(\.sortIndex).max() ?? -1) + 1
            modelContext.insertUndoably(actionName: "New Category") {
                modelContext.insert(Category(name: trimmed, symbolName: symbolName,
                                             colorName: colorName, sortIndex: nextIndex))
            }
            guard modelContext.saveReportingErrors() else { return }
        }
        dismiss()
    }

    private func currentRow(_ uuid: UUID?) -> Category? {
        guard let uuid else { return category }
        var descriptor = FetchDescriptor<Category>(predicate: #Predicate { $0.uuid == uuid })
        descriptor.fetchLimit = 1
        return (try? modelContext.fetch(descriptor))?.first
    }
}
