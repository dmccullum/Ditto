//
//  SampleData.swift
//  Ditto
//
//  Seeds a few example categories + snippets the first time the app runs, so
//  it doesn't open to an empty void.
//

import SwiftData
import Foundation

enum SampleData {
    /// Inserts the starter library. CloudSync decides when: once per
    /// device, into an empty library, after iCloud has had a chance to
    /// bring an existing library down.
    static func seed(_ context: ModelContext) {
        let hashtags = Category(name: "Hashtags", symbolName: "number", colorName: "pink", sortIndex: 0)
        let links = Category(name: "Links", symbolName: "link", colorName: "blue", sortIndex: 1)
        let bios = Category(name: "Bios & Blurbs", symbolName: "text.quote", colorName: "purple", sortIndex: 2)

        context.insert(hashtags)
        context.insert(links)
        context.insert(bios)

        let seeds: [(String, String, Category)] = [
            ("Daily content tags", "#contentcreator #socialmedia #marketing #digitalmarketing #branding", hashtags),
            ("Launch day", "#newlaunch #comingsoon #excited #staytuned #bigannouncement", hashtags),
            ("Link in bio", "https://linktr.ee/yourbrand", links),
            ("Newsletter signup", "https://yourbrand.com/subscribe", links),
            ("Short bio", "Helping brands tell better stories, one post at a time. ✨", bios)
        ]

        for (index, seed) in seeds.enumerated() {
            let snippet = Snippet(title: seed.0, content: seed.1, sortIndex: index, category: seed.2)
            context.insert(snippet)
        }

        try? context.save()
    }
}
