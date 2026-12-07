//
//  ImportExport.swift
//  Ditto
//
//  JSON bundle for backing up and sharing your snippet library.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

// MARK: - Codable bundle

/// Version 1 carries names only: categories match by name and snippets by
/// title, text and category name. Share links (`ditto://import`) use it.
/// Version 2, the backup format File → Export writes, adds each row's UUID,
/// the snippet → category link by UUID, and copy history, so restoring a
/// backup brings back the same rows. Version 1 readers ignore the added keys.
struct DittoExport: Codable {
    static let nameOnlyVersion = 1
    static let backupVersion = 2

    struct ExportCategory: Codable {
        let name: String
        let symbolName: String
        let colorName: String
        let sortIndex: Int
        // Version 2
        var uuid: UUID? = nil
        var createdAt: Date? = nil
    }
    struct ExportSnippet: Codable {
        let title: String
        let content: String
        let sortIndex: Int
        let isPinned: Bool
        let categoryName: String?
        let createdAt: Date
        // Version 2
        var uuid: UUID? = nil
        var categoryID: UUID? = nil
        var copyCount: Int? = nil
        var lastCopiedAt: Date? = nil
    }

    let version: Int
    let exportedAt: Date
    let categories: [ExportCategory]
    let snippets: [ExportSnippet]
}

// MARK: - FileDocument

struct DittoDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Helpers

private let isoEncoder: JSONEncoder = {
    let e = JSONEncoder()
    e.outputFormatting = [.prettyPrinted, .sortedKeys]
    e.dateEncodingStrategy = .iso8601
    return e
}()

private let isoDecoder: JSONDecoder = {
    let d = JSONDecoder()
    d.dateDecodingStrategy = .iso8601
    return d
}()

/// A backup (version 2, with identity and copy history) by default; pass
/// `asBackup: false` for a name-only bundle to share.
func exportDitto(snippets: [Snippet], categories: [Category], asBackup: Bool = true) throws -> Data {
    let exportCategories = categories.map {
        DittoExport.ExportCategory(name: $0.name, symbolName: $0.symbolName,
                                   colorName: $0.colorName, sortIndex: $0.sortIndex,
                                   uuid: asBackup ? $0.uuid : nil,
                                   createdAt: asBackup ? $0.createdAt : nil)
    }
    let exportSnippets = snippets.map {
        DittoExport.ExportSnippet(title: $0.title, content: $0.content,
                                  sortIndex: $0.sortIndex, isPinned: $0.isPinned,
                                  categoryName: $0.category?.name, createdAt: $0.createdAt,
                                  uuid: asBackup ? $0.uuid : nil,
                                  categoryID: asBackup ? $0.category?.uuid : nil,
                                  copyCount: asBackup ? $0.copyCount : nil,
                                  lastCopiedAt: asBackup ? $0.lastCopiedAt : nil)
    }
    let bundle = DittoExport(version: asBackup ? DittoExport.backupVersion : DittoExport.nameOnlyVersion,
                             exportedAt: .now, categories: exportCategories, snippets: exportSnippets)
    return try isoEncoder.encode(bundle)
}

/// Build a self-contained `ditto://import` link for the given content. The
/// bundle JSON is URL-safe base64-encoded (RFC 4648 §5) so it survives being
/// pasted into a URL — pairs with `SnippetURL.decodeBase64URL`.
func dittoImportLink(snippets: [Snippet], categories: [Category]) -> URL? {
    guard let data = try? exportDitto(snippets: snippets, categories: categories, asBackup: false) else { return nil }
    let encoded = data.base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
    return URL(string: "ditto://import?data=\(encoded)")
}

/// Adds a bundle's snippets and categories to the library, skipping what's
/// already there. With `matchIdentity` (restoring a File → Export backup),
/// rows that carry a UUID match by UUID and come back with that UUID, their
/// copy history, and their own category even when two categories share a
/// name. Without it (`ditto://import` links, shared bundles), and for rows
/// without a UUID, categories match by name and snippets by title, text and
/// category.
func importDitto(data: Data, into context: ModelContext, keepCategories: Bool = true,
                 matchIdentity: Bool = true) throws {
    let bundle = try isoDecoder.decode(DittoExport.self, from: data)
    let useIdentity = matchIdentity && bundle.version >= DittoExport.backupVersion

    // Categories by name (case-insensitive): reuse an existing category
    // rather than creating a duplicate. Existing categories keep their own
    // color/icon so a re-import never clobbers the user's customizations.
    // When keepCategories is false, imported snippets become uncategorized.
    let existingCategories = (try? context.fetch(FetchDescriptor<Category>())) ?? []
    var categoryMap: [String: Category] = [:]
    var categoriesByID: [UUID: Category] = [:]
    for cat in existingCategories {
        categoryMap[cat.name.lowercased()] = categoryMap[cat.name.lowercased()] ?? cat
        if let id = cat.uuid { categoriesByID[id] = cat }
    }
    if keepCategories {
        // A name shared by several categories in a backup can't be matched by
        // name: each of them is its own category.
        let bundleNameCounts = Dictionary(bundle.categories.map { ($0.name.lowercased(), 1) }, uniquingKeysWith: +)
        var maxCategoryIndex = existingCategories.map(\.sortIndex).max() ?? -1
        for ec in bundle.categories {
            let key = ec.name.lowercased()
            if useIdentity, let id = ec.uuid {
                if categoriesByID[id] != nil { continue }
                if bundleNameCounts[key] == 1, let sameName = categoryMap[key] {
                    categoriesByID[id] = sameName
                    continue
                }
            } else if categoryMap[key] != nil {
                continue
            }
            maxCategoryIndex += 1
            let category = Category(name: ec.name, symbolName: ec.symbolName,
                                    colorName: ec.colorName, sortIndex: maxCategoryIndex)
            if useIdentity, let id = ec.uuid {
                category.uuid = id
                categoriesByID[id] = category
            }
            if useIdentity, let createdAt = ec.createdAt { category.createdAt = createdAt }
            context.insert(category)
            categoryMap[key] = categoryMap[key] ?? category
        }
    }

    // Skip snippets that already exist — same UUID, or same content, title
    // and category — so re-importing the same bundle is idempotent. New items
    // are appended after the current highest sortIndex, in the bundle's order.
    let existingSnippets = (try? context.fetch(FetchDescriptor<Snippet>())) ?? []
    let existingIDs = Set(existingSnippets.compactMap(\.uuid))
    struct DedupKey: Hashable { let category: PersistentIdentifier?, title: String, content: String }
    var seen = Set(existingSnippets.map {
        DedupKey(category: $0.category?.persistentModelID, title: $0.title, content: $0.content)
    })
    var maxSnippetIndex = existingSnippets.map(\.sortIndex).max() ?? -1
    let ordered = useIdentity ? bundle.snippets.sorted { $0.sortIndex < $1.sortIndex } : bundle.snippets
    for es in ordered {
        if useIdentity, let id = es.uuid, existingIDs.contains(id) { continue }
        var category: Category?
        if keepCategories {
            if useIdentity, let categoryID = es.categoryID {
                category = categoriesByID[categoryID]
                    ?? es.categoryName.flatMap { categoryMap[$0.lowercased()] }
            } else {
                category = es.categoryName.flatMap { categoryMap[$0.lowercased()] }
            }
        }
        let key = DedupKey(category: category?.persistentModelID, title: es.title, content: es.content)
        guard !seen.contains(key) else { continue }
        seen.insert(key)
        maxSnippetIndex += 1
        let snippet = Snippet(title: es.title, content: es.content,
                              sortIndex: maxSnippetIndex, isPinned: es.isPinned,
                              category: category)
        snippet.createdAt = es.createdAt   // preserve original date (the init defaults to now)
        if useIdentity {
            if let id = es.uuid { snippet.uuid = id }
            snippet.copyCount = es.copyCount ?? 0
            snippet.lastCopiedAt = es.lastCopiedAt
        }
        context.insert(snippet)
    }

    try context.save()
}
