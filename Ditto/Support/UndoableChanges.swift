//
//  UndoableChanges.swift
//  Ditto
//
//  SwiftData can't reverse a delete once it has been saved: undo puts the
//  row back in the context, but the next save drops it again (or crashes).
//  Ditto saves after every change, so deleting — and redoing an insert,
//  which is the same thing in reverse — can't use SwiftData's own undo.
//  Instead, deletes snapshot the rows and register an undo that rebuilds
//  them (same UUIDs, so Spotlight and Shortcuts still match), and inserts
//  register an undo that runs that delete.
//
//  Edits, moves, pins, and reorders don't use SwiftData's undo either: it
//  points at the row object, and undoing a delete rebuilds the row as a new
//  object, so a later undo of an edit would reach for the deleted one and
//  crash. They record the changed values by UUID and write them back to
//  whichever row has that UUID when the undo runs.
//

import SwiftData
import Foundation

extension ModelContext {
    /// Deletes snippets and categories (a category takes its snippets with
    /// it) as one undoable step.
    func deleteUndoably(snippets: [Snippet] = [], categories: [Category] = [], actionName: String) {
        let snapshot = LibrarySnapshot(snippets: snippets, categories: categories)
        guard !snapshot.isEmpty else { return }
        withoutUndoRegistration {
            for category in categories {
                // The relationship nullifies, so delete the snippets too.
                for snippet in category.snippets ?? [] { delete(snippet) }
                delete(category)
            }
            for snippet in snapshot.looseSnippets { delete(snippet) }
            saveReportingErrors()
        }
        registerUndo(actionName) { $0.restore(snapshot, actionName: actionName) }
    }

    /// Runs `insert`, saves, and makes whatever snippets and categories it
    /// added one undoable step.
    func insertUndoably<T>(actionName: String, _ insert: () throws -> T) rethrows -> T {
        let before = libraryIDs()
        let result = try withoutUndoRegistration {
            let result = try insert()
            saveReportingErrors()
            return result
        }
        let after = libraryIDs()
        let added = LibraryIDs(snippets: after.snippets.subtracting(before.snippets),
                               categories: after.categories.subtracting(before.categories))
        if !added.isEmpty {
            registerUndo(actionName) { $0.deleteUndoably(added, actionName: actionName) }
        }
        return result
    }

    /// Runs `change` (edits, pins, moves, reorders), saves, and makes it one
    /// undoable step that finds its rows by UUID.
    @discardableResult
    func changeUndoably(actionName: String, _ change: () -> Void) -> Bool {
        let before = LibraryFields(self)
        let saved = withoutUndoRegistration {
            change()
            return saveReportingErrors()
        }
        registerRevert(to: before.changed(in: LibraryFields(self)), actionName: actionName)
        return saved
    }

    /// Runs `body` without SwiftData recording it on the undo stack.
    func withoutUndoRegistration<T>(_ body: () throws -> T) rethrows -> T {
        undoManager?.disableUndoRegistration()
        defer { undoManager?.enableUndoRegistration() }
        return try body()
    }

    // MARK: - Private

    private func registerUndo(_ actionName: String, _ handler: @escaping (ModelContext) -> Void) {
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: self, handler: handler)
        undoManager.setActionName(actionName)
    }

    private func deleteUndoably(_ ids: LibraryIDs, actionName: String) {
        let snippets = ((try? fetch(FetchDescriptor<Snippet>())) ?? [])
            .filter { $0.uuid.map(ids.snippets.contains) ?? false }
        let categories = ((try? fetch(FetchDescriptor<Category>())) ?? [])
            .filter { $0.uuid.map(ids.categories.contains) ?? false }
        // Snippets filed into these categories since (by Shortcuts, sync, or
        // a move) weren't added by the action being undone: unfile them so
        // the category's cascade doesn't delete them.
        let others = categories.flatMap { $0.snippets ?? [] }
            .filter { !($0.uuid.map(ids.snippets.contains) ?? false) }
        if !others.isEmpty {
            withoutUndoRegistration {
                for snippet in others { snippet.category = nil }
                saveReportingErrors()
            }
        }
        deleteUndoably(snippets: snippets, categories: categories, actionName: actionName)
    }

    private func restore(_ snapshot: LibrarySnapshot, actionName: String) {
        let restored = withoutUndoRegistration {
            var restored = LibraryIDs()
            var categoriesByID: [UUID: Category] = [:]
            for existing in (try? fetch(FetchDescriptor<Category>())) ?? [] {
                if let id = existing.uuid { categoriesByID[id] = existing }
            }
            for saved in snapshot.categories {
                let category = saved.make()
                insert(category)
                if let id = category.uuid { categoriesByID[id] = category; restored.categories.insert(id) }
                for savedSnippet in saved.snippets {
                    let snippet = savedSnippet.make(category: category)
                    insert(snippet)
                    if let id = snippet.uuid { restored.snippets.insert(id) }
                }
            }
            for saved in snapshot.snippets {
                let snippet = saved.make(category: saved.categoryID.flatMap { categoriesByID[$0] })
                insert(snippet)
                if let id = snippet.uuid { restored.snippets.insert(id) }
            }
            saveReportingErrors()
            return restored
        }
        registerUndo(actionName) { $0.deleteUndoably(restored, actionName: actionName) }
    }

    /// Registers an undo that writes `old` back, and whose own undo (the
    /// redo) writes back what it replaced.
    private func registerRevert(to old: LibraryFields, actionName: String) {
        guard !old.isEmpty else { return }
        registerUndo(actionName) { context in
            let current = LibraryFields(context)
            context.withoutUndoRegistration {
                context.apply(old)
                context.saveReportingErrors()
            }
            context.registerRevert(to: current.changed(in: LibraryFields(context)), actionName: actionName)
        }
    }

    /// Writes saved values onto the rows that have those UUIDs now. Rows
    /// that are gone are skipped.
    private func apply(_ fields: LibraryFields) {
        var categoriesByID: [UUID: Category] = [:]
        for category in (try? fetch(FetchDescriptor<Category>())) ?? [] {
            guard let id = category.uuid else { continue }
            if categoriesByID[id] == nil { categoriesByID[id] = category }
            guard let saved = fields.categories[id] else { continue }
            if category.name != saved.name { category.name = saved.name }
            if category.symbolName != saved.symbolName { category.symbolName = saved.symbolName }
            if category.colorName != saved.colorName { category.colorName = saved.colorName }
            if category.sortIndex != saved.sortIndex { category.sortIndex = saved.sortIndex }
        }
        for snippet in (try? fetch(FetchDescriptor<Snippet>())) ?? [] {
            guard let id = snippet.uuid, let saved = fields.snippets[id] else { continue }
            if snippet.title != saved.title { snippet.title = saved.title }
            if snippet.content != saved.content { snippet.content = saved.content }
            if snippet.sortIndex != saved.sortIndex { snippet.sortIndex = saved.sortIndex }
            if snippet.isPinned != saved.isPinned { snippet.isPinned = saved.isPinned }
            if snippet.category?.uuid != saved.categoryID {
                if let categoryID = saved.categoryID {
                    // A category deleted since leaves the snippet where it is.
                    if let category = categoriesByID[categoryID] { snippet.category = category }
                } else {
                    snippet.category = nil
                }
            }
        }
    }

    private func libraryIDs() -> LibraryIDs {
        LibraryIDs(snippets: Set(((try? fetch(FetchDescriptor<Snippet>())) ?? []).compactMap(\.uuid)),
                   categories: Set(((try? fetch(FetchDescriptor<Category>())) ?? []).compactMap(\.uuid)))
    }
}

private struct LibraryIDs {
    var snippets: Set<UUID> = []
    var categories: Set<UUID> = []
    var isEmpty: Bool { snippets.isEmpty && categories.isEmpty }
}

/// The user-editable fields of every snippet and category, by UUID.
private struct LibraryFields {
    struct SnippetFields: Equatable {
        let title: String
        let content: String
        let sortIndex: Int
        let isPinned: Bool
        let categoryID: UUID?
    }

    struct CategoryFields: Equatable {
        let name: String
        let symbolName: String
        let colorName: String
        let sortIndex: Int
    }

    var snippets: [UUID: SnippetFields] = [:]
    var categories: [UUID: CategoryFields] = [:]

    var isEmpty: Bool { snippets.isEmpty && categories.isEmpty }

    init(_ context: ModelContext) {
        for snippet in (try? context.fetch(FetchDescriptor<Snippet>())) ?? [] {
            guard let id = snippet.uuid else { continue }
            snippets[id] = SnippetFields(title: snippet.title, content: snippet.content,
                                         sortIndex: snippet.sortIndex, isPinned: snippet.isPinned,
                                         categoryID: snippet.category?.uuid)
        }
        for category in (try? context.fetch(FetchDescriptor<Category>())) ?? [] {
            guard let id = category.uuid else { continue }
            categories[id] = CategoryFields(name: category.name, symbolName: category.symbolName,
                                            colorName: category.colorName, sortIndex: category.sortIndex)
        }
    }

    private init() {}

    /// These values, kept only for rows whose values differ in `other`.
    func changed(in other: LibraryFields) -> LibraryFields {
        var result = LibraryFields()
        result.snippets = snippets.filter { id, fields in other.snippets[id].map { $0 != fields } ?? false }
        result.categories = categories.filter { id, fields in other.categories[id].map { $0 != fields } ?? false }
        return result
    }
}

/// Plain values for deleted rows, enough to rebuild them exactly.
private struct LibrarySnapshot {
    struct SavedSnippet {
        let uuid: UUID?
        let title: String
        let content: String
        let sortIndex: Int
        let createdAt: Date
        let lastCopiedAt: Date?
        let copyCount: Int
        let isPinned: Bool
        let categoryID: UUID?

        init(_ snippet: Snippet) {
            uuid = snippet.uuid
            title = snippet.title
            content = snippet.content
            sortIndex = snippet.sortIndex
            createdAt = snippet.createdAt
            lastCopiedAt = snippet.lastCopiedAt
            copyCount = snippet.copyCount
            isPinned = snippet.isPinned
            categoryID = snippet.category?.uuid
        }

        func make(category: Category?) -> Snippet {
            let snippet = Snippet(title: title, content: content, sortIndex: sortIndex,
                                  isPinned: isPinned, category: category)
            snippet.uuid = uuid ?? snippet.uuid
            snippet.createdAt = createdAt
            snippet.lastCopiedAt = lastCopiedAt
            snippet.copyCount = copyCount
            return snippet
        }
    }

    struct SavedCategory {
        let uuid: UUID?
        let name: String
        let symbolName: String
        let colorName: String
        let sortIndex: Int
        let createdAt: Date
        let snippets: [SavedSnippet]

        init(_ category: Category) {
            uuid = category.uuid
            name = category.name
            symbolName = category.symbolName
            colorName = category.colorName
            sortIndex = category.sortIndex
            createdAt = category.createdAt
            snippets = (category.snippets ?? []).map { SavedSnippet($0) }
        }

        func make() -> Category {
            let category = Category(name: name, symbolName: symbolName,
                                    colorName: colorName, sortIndex: sortIndex)
            category.uuid = uuid ?? category.uuid
            category.createdAt = createdAt
            return category
        }
    }

    let categories: [SavedCategory]
    /// Snippets deleted on their own, not along with their category.
    let snippets: [SavedSnippet]
    let looseSnippets: [Snippet]

    init(snippets: [Snippet], categories: [Category]) {
        let deletedCategories = Set(categories.map(\.persistentModelID))
        looseSnippets = snippets.filter {
            guard let category = $0.category else { return true }
            return !deletedCategories.contains(category.persistentModelID)
        }
        self.categories = categories.map { SavedCategory($0) }
        self.snippets = looseSnippets.map { SavedSnippet($0) }
    }

    var isEmpty: Bool { categories.isEmpty && snippets.isEmpty }
}
