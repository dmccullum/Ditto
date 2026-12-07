//
//  DittoTests.swift
//  DittoTests
//
//  Unit tests for the pure logic that backs sharing and import/export:
//  the JSON bundle, ditto:// URL handling, and sort-index bookkeeping.
//

import Testing
import Foundation
import SwiftData
@testable import Ditto

/// The model type, not Foundation's Objective-C `Category`.
private typealias Category = Ditto.Category

@MainActor
@Suite struct DittoTests {

    /// Runs a test body against a fresh in-memory store. The container is
    /// kept alive for the whole body — models crash if it deallocates early.
    private func withStore(_ body: (ModelContext) throws -> Void) throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: Snippet.self, Category.self,
                                           configurations: config)
        try withExtendedLifetime(container) {
            try body(container.mainContext)
        }
    }

    @discardableResult
    private func seed(_ context: ModelContext) throws -> (Category, [Snippet]) {
        let category = Category(name: "Hashtags", symbolName: "number",
                                colorName: "pink", sortIndex: 0)
        context.insert(category)
        let snippets = [
            Snippet(title: "Daily", content: "#one #two", sortIndex: 0,
                    isPinned: true, category: category),
            Snippet(title: "", content: "Line one\nLine two", sortIndex: 1),
            Snippet(title: "Emoji", content: "✨🚀 ünïcødé + / =", sortIndex: 2),
        ]
        snippets.forEach(context.insert)
        try context.save()
        return (category, snippets)
    }

    // MARK: - Export / import bundle

    @Test func exportImportRoundTrip() throws {
        try withStore { source in
            let (category, snippets) = try seed(source)
            let data = try exportDitto(snippets: snippets, categories: [category])

            try withStore { destination in
                try importDitto(data: data, into: destination)

                let categories = try destination.fetch(FetchDescriptor<Category>())
                let imported = try destination.fetch(FetchDescriptor<Snippet>())
                #expect(categories.count == 1)
                #expect(categories.first?.name == "Hashtags")
                #expect(imported.count == 3)

                let daily = try #require(imported.first { $0.title == "Daily" })
                #expect(daily.category?.name == "Hashtags")
                #expect(daily.isPinned)
                #expect(daily.content == "#one #two")
            }
        }
    }

    @Test func importIsIdempotent() throws {
        try withStore { source in
            let (category, snippets) = try seed(source)
            let data = try exportDitto(snippets: snippets, categories: [category])

            try withStore { destination in
                try importDitto(data: data, into: destination)
                try importDitto(data: data, into: destination)

                let snippetCount = try destination.fetch(FetchDescriptor<Snippet>()).count
                let categoryCount = try destination.fetch(FetchDescriptor<Category>()).count
                #expect(snippetCount == 3)
                #expect(categoryCount == 1)
            }
        }
    }

    @Test func importCanDropCategories() throws {
        try withStore { source in
            let (category, snippets) = try seed(source)
            let data = try exportDitto(snippets: snippets, categories: [category])

            try withStore { destination in
                try importDitto(data: data, into: destination, keepCategories: false)

                let categories = try destination.fetch(FetchDescriptor<Category>())
                #expect(categories.isEmpty)
                let imported = try destination.fetch(FetchDescriptor<Snippet>())
                #expect(imported.count == 3)
                #expect(imported.allSatisfy { $0.category == nil })
            }
        }
    }

    @Test func importMergesCategoriesCaseInsensitively() throws {
        try withStore { source in
            let (category, snippets) = try seed(source)
            let data = try exportDitto(snippets: snippets, categories: [category])

            try withStore { destination in
                let existing = Category(name: "HASHTAGS", symbolName: "flame",
                                        colorName: "red", sortIndex: 0)
                destination.insert(existing)
                try destination.save()

                try importDitto(data: data, into: destination)

                let categories = try destination.fetch(FetchDescriptor<Category>())
                #expect(categories.count == 1)
                // The existing category keeps its own look — imports never clobber it.
                #expect(categories.first?.symbolName == "flame")
            }
        }
    }

    // MARK: - ditto:// links

    @Test func importLinkRoundTrip() throws {
        try withStore { source in
            let (category, snippets) = try seed(source)
            let link = try #require(dittoImportLink(snippets: snippets, categories: [category]))

            // URL-safe base64: no characters that need escaping in a query value
            // (the payload after "data=").
            let query = try #require(link.query)
            let payload = try #require(query.split(separator: "=", maxSplits: 1).last.map(String.init))
            #expect(!payload.contains("+") && !payload.contains("/") && !payload.contains("="))

            try withStore { destination in
                #expect(SnippetURL.handle(link, context: destination))
                let snippetCount = try destination.fetch(FetchDescriptor<Snippet>()).count
                let categoryCount = try destination.fetch(FetchDescriptor<Category>()).count
                #expect(snippetCount == 3)
                #expect(categoryCount == 1)
            }
        }
    }

    @Test func addLinkCreatesSnippetAndCategory() throws {
        try withStore { context in
            let url = try #require(URL(string:
                "ditto://add?content=Hello%20world&title=Greeting&category=Intros"))

            #expect(SnippetURL.handle(url, context: context))

            let fetched = try context.fetch(FetchDescriptor<Snippet>())
            let snippet = try #require(fetched.first)
            #expect(snippet.title == "Greeting")
            #expect(snippet.content == "Hello world")
            #expect(snippet.category?.name == "Intros")
        }
    }

    @Test func addLinkReusesCategoryCaseInsensitively() throws {
        try withStore { context in
            let existing = Category(name: "intros", symbolName: "person",
                                    colorName: "teal", sortIndex: 0)
            context.insert(existing)
            try context.save()

            let url = try #require(URL(string: "ditto://add?content=Hi&category=INTROS"))
            #expect(SnippetURL.handle(url, context: context))

            let categoryCount = try context.fetch(FetchDescriptor<Category>()).count
            #expect(categoryCount == 1)
            let fetched = try context.fetch(FetchDescriptor<Snippet>())
            let snippet = try #require(fetched.first)
            #expect(snippet.category?.persistentModelID == existing.persistentModelID)
        }
    }

    @Test func addLinkIgnoresCategoryWhenAskedTo() throws {
        try withStore { context in
            let url = try #require(URL(string: "ditto://add?content=Hi&category=Intros"))
            #expect(SnippetURL.handle(url, context: context, keepCategories: false))

            let categories = try context.fetch(FetchDescriptor<Category>())
            #expect(categories.isEmpty)
            let fetched = try context.fetch(FetchDescriptor<Snippet>())
            let snippet = try #require(fetched.first)
            #expect(snippet.category == nil)
        }
    }

    @Test func addLinkRequiresContent() throws {
        try withStore { context in
            let url = try #require(URL(string: "ditto://add?title=NoContent"))
            #expect(!SnippetURL.handle(url, context: context))
            let snippets = try context.fetch(FetchDescriptor<Snippet>())
            #expect(snippets.isEmpty)
        }
    }

    // MARK: - Sort index

    @Test func topSortIndexPlacesNewSnippetsFirst() throws {
        try withStore { context in
            #expect(Snippet.topSortIndex(in: context) == 0)

            try seed(context)
            let top = Snippet.topSortIndex(in: context)
            #expect(top == -1)

            context.insert(Snippet(title: "New", content: "x", sortIndex: top))
            try context.save()
            let lowest = try context.fetch(FetchDescriptor<Snippet>())
                .min { $0.sortIndex < $1.sortIndex }
            #expect(lowest?.title == "New")
        }
    }

    // MARK: - Model helpers

    @Test func displayTitleFallsBackToFirstContentLine() {
        #expect(Snippet(title: "  ", content: "First line\nSecond").displayTitle == "First line")
        #expect(Snippet(title: "Named", content: "Body").displayTitle == "Named")
        #expect(Snippet(title: "", content: "   ").displayTitle == "Untitled snippet")
    }

    @Test func searchRanksTitleMatchesAheadOfContentMatches() {
        let titleExact = Snippet(title: "Deploy", content: "unrelated", sortIndex: 3)
        let titlePrefix = Snippet(title: "Deployment notes", content: "unrelated", sortIndex: 2)
        let titleContains = Snippet(title: "Production deploy", content: "unrelated", sortIndex: 1)
        let contentPrefix = Snippet(title: "Release", content: "Deploy this first", sortIndex: 0)
        let contentContains = Snippet(title: "Checklist", content: "How to deploy safely", sortIndex: 4)

        let results = SnippetSearch.results(
            for: "deploy",
            in: [contentContains, contentPrefix, titleContains, titlePrefix, titleExact]
        )

        #expect(results.map(\.title) == [
            "Deploy", "Deployment notes", "Production deploy", "Release", "Checklist"
        ])
    }

    @Test func searchIncludesContentAndIgnoresCase() {
        let match = Snippet(title: "Greeting", content: "Hello WORLD")
        let miss = Snippet(title: "Farewell", content: "Goodbye")

        #expect(SnippetSearch.results(for: "world", in: [miss, match]).map(\.title) == ["Greeting"])
    }

    // MARK: - Undo

    /// SwiftData's own undo loses a saved delete on the next save; these
    /// cover the snapshot-based undo that replaces it.
    @Test func undoDeleteSnippetSurvivesSave() throws {
        try withStore { context in
            let (category, snippets) = try seed(context)
            context.undoManager = UndoManager()
            context.undoManager?.groupsByEvent = false
            let id = snippets[0].uuid

            context.undoManager?.beginUndoGrouping()
            context.deleteUndoably(snippets: [snippets[0]], actionName: "Delete Snippet")
            context.undoManager?.endUndoGrouping()
            #expect(try context.fetchCount(FetchDescriptor<Snippet>()) == 2)

            context.undoManager?.undo()
            try context.save()
            let restored = try context.fetch(FetchDescriptor<Snippet>()).first { $0.uuid == id }
            #expect(restored?.title == "Daily")
            #expect(restored?.isPinned == true)
            #expect(restored?.category?.persistentModelID == category.persistentModelID)

            context.undoManager?.redo()
            #expect(try context.fetchCount(FetchDescriptor<Snippet>()) == 2)
        }
    }

    @Test func undoDeleteCategoryRestoresItsSnippets() throws {
        try withStore { context in
            let (category, _) = try seed(context)
            context.undoManager = UndoManager()
            context.undoManager?.groupsByEvent = false

            context.undoManager?.beginUndoGrouping()
            context.deleteUndoably(categories: [category], actionName: "Delete Category")
            context.undoManager?.endUndoGrouping()
            #expect(try context.fetchCount(FetchDescriptor<Category>()) == 0)
            #expect(try context.fetchCount(FetchDescriptor<Snippet>()) == 2)

            context.undoManager?.undo()
            try context.save()
            let categories = try context.fetch(FetchDescriptor<Category>())
            #expect(categories.map(\.name) == ["Hashtags"])
            #expect(categories.first?.snippets?.map(\.title) == ["Daily"])
            #expect(try context.fetchCount(FetchDescriptor<Snippet>()) == 3)
        }
    }

    @Test func redoInsertSurvivesSave() throws {
        try withStore { context in
            try seed(context)
            context.undoManager = UndoManager()
            context.undoManager?.groupsByEvent = false

            context.undoManager?.beginUndoGrouping()
            context.insertUndoably(actionName: "New Snippet") {
                context.insert(Snippet(title: "New", content: "new"))
            }
            context.undoManager?.endUndoGrouping()
            #expect(try context.fetchCount(FetchDescriptor<Snippet>()) == 4)

            context.undoManager?.undo()
            #expect(try context.fetchCount(FetchDescriptor<Snippet>()) == 3)
            context.undoManager?.redo()
            try context.save()
            #expect(try context.fetch(FetchDescriptor<Snippet>()).contains { $0.title == "New" })
        }
    }

    // MARK: - Copying several snippets

    @Test func joinedPutsShortLinesOnePerLine() {
        let longTags = (1...20).map { "#hashtag\($0)" }.joined(separator: " ")
        #expect(longTags.count > 80)
        #expect(Clipboard.joined(["https://example.com/a", "#one #two", longTags, "@ditto"])
                == "https://example.com/a\n#one #two\n\(longTags)\n@ditto")
    }

    @Test func joinedSeparatesParagraphsWithBlankLine() {
        let sentence = String(repeating: "This is a long sentence of prose. ", count: 4)
        #expect(Clipboard.joined(["Link: https://a.b", sentence])
                == "Link: https://a.b\n\n\(sentence.trimmingCharacters(in: .whitespaces))")
        #expect(Clipboard.joined(["Hi,\nThanks!", "short"]) == "Hi,\nThanks!\n\nshort")
    }

    @Test func joinedLeavesASingleSnippetUntouched() {
        #expect(Clipboard.joined(["  keep my spacing\n"]) == "  keep my spacing\n")
    }

    @Test func newModelsGetStableUUIDs() {
        let a = Snippet(content: "one")
        let b = Snippet(content: "two")
        #expect(a.uuid != nil)
        #expect(a.uuid != b.uuid)
        #expect(Category(name: "C").uuid != nil)
    }

    // MARK: Backup format (version 2)

    @Test func backupRestoresIdentityHistoryAndSameNameCategories() throws {
        var data = Data()
        var ids: [UUID?] = []
        var categoryIDs: [UUID?] = []
        try withStore { context in
            let a = Category(name: "Work", sortIndex: 0)
            let b = Category(name: "Work", sortIndex: 1)
            context.insert(a); context.insert(b)
            let first = Snippet(title: "Sign-off", content: "Thanks", sortIndex: 0, category: a)
            let second = Snippet(title: "Sign-off", content: "Thanks", sortIndex: 1, isPinned: true, category: b)
            second.copyCount = 7
            second.lastCopiedAt = Date(timeIntervalSince1970: 1_700_000_000)
            context.insert(first); context.insert(second)
            try context.save()
            ids = [first.uuid, second.uuid]
            categoryIDs = [a.uuid, b.uuid]
            data = try exportDitto(snippets: [first, second], categories: [a, b])
        }
        try withStore { context in
            try importDitto(data: data, into: context)
            let snippets = try context.fetch(FetchDescriptor<Snippet>(sortBy: [SortDescriptor(\.sortIndex)]))
            let categories = try context.fetch(FetchDescriptor<Category>())
            #expect(categories.count == 2)
            #expect(Set(categories.map(\.uuid)) == Set(categoryIDs))
            #expect(snippets.map(\.uuid) == ids)
            #expect(snippets[1].copyCount == 7)
            #expect(snippets[1].isPinned)
            #expect(snippets[1].lastCopiedAt == Date(timeIntervalSince1970: 1_700_000_000))
            #expect(snippets[1].category?.uuid == categoryIDs[1])
            #expect(snippets[0].category?.uuid == categoryIDs[0])
            // Restoring the same backup again adds nothing.
            try importDitto(data: data, into: context)
            #expect(try context.fetchCount(FetchDescriptor<Snippet>()) == 2)
        }
    }

    @Test func shareLinksStayNameOnly() throws {
        try withStore { context in
            let (category, snippets) = try seed(context)
            let data = try exportDitto(snippets: snippets, categories: [category], asBackup: false)
            let json = String(decoding: data, as: UTF8.self)
            #expect(!json.contains("uuid"))
            #expect(!json.contains("copyCount"))
            #expect(json.contains("\"version\" : 1"))
        }
    }

    @Test func backupIgnoresIdentityWhenAskedTo() throws {
        try withStore { context in
            let (category, snippets) = try seed(context)
            let data = try exportDitto(snippets: snippets, categories: [category])
            try withStore { other in
                try importDitto(data: data, into: other, matchIdentity: false)
                let restored = try other.fetch(FetchDescriptor<Snippet>())
                #expect(restored.count == snippets.count)
                #expect(Set(restored.map(\.uuid)).isDisjoint(with: Set(snippets.map(\.uuid))))
            }
        }
    }

    @Test func deletingACategoryDeletesItsSnippets() throws {
        try withStore { context in
            let (category, _) = try seed(context)
            let before = try context.fetchCount(FetchDescriptor<Snippet>())
            let inCategory = category.snippets?.count ?? 0
            context.deleteUndoably(categories: [category], actionName: "Delete Category")
            #expect(try context.fetchCount(FetchDescriptor<Snippet>()) == before - inCategory)
        }
    }
}
