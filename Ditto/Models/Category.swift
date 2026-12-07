//
//  Category.swift
//  Ditto
//

import SwiftData
import Foundation

@Model
final class Category {
    var name: String = ""
    var symbolName: String = "tag.fill"
    var colorName: String = "blue"
    var sortIndex: Int = 0
    var createdAt: Date = Date.now
    /// Stable identity for App Intents / Spotlight. Optional (schema default
    /// nil) so existing rows migrate cleanly; backfilled at launch by DittoStore.
    var uuid: UUID? = nil

    /// Optional because CloudKit requires every relationship to be.
    /// Nullify, not cascade: when a category deletion arrives from iCloud,
    /// a snippet filed into it here that the other device never saw becomes
    /// uncategorized instead of being deleted. Deleting a category in the
    /// app deletes its snippets explicitly (ModelContext.deleteUndoably).
    @Relationship(deleteRule: .nullify, inverse: \Snippet.category)
    var snippets: [Snippet]? = []

    init(
        name: String,
        symbolName: String = "tag.fill",
        colorName: String = "blue",
        sortIndex: Int = 0
    ) {
        self.name = name
        self.symbolName = symbolName
        self.colorName = colorName
        self.sortIndex = sortIndex
        self.uuid = UUID()
    }
}
