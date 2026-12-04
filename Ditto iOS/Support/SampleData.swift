import SwiftData
import Foundation

enum SampleData {
    /// Inserts the starter library. CloudSync decides when: once per
    /// device, into an empty library, after iCloud has had a chance to
    /// bring an existing library down.
    static func seed(_ context: ModelContext) {
        let hashtags = Category(name: "Hashtags", symbolName: "number", colorName: "pink", sortIndex: 0)
        let links    = Category(name: "Links",    symbolName: "link",   colorName: "blue", sortIndex: 1)
        let bios     = Category(name: "Bios & Blurbs", symbolName: "text.quote", colorName: "purple", sortIndex: 2)

        context.insert(hashtags)
        context.insert(links)
        context.insert(bios)

        let seeds: [(String, String, Category)] = [
            ("Daily content tags", "#contentcreator #socialmedia #marketing #digitalmarketing #branding", hashtags),
            ("Launch day", "#newlaunch #comingsoon #excited #staytuned #bigannouncement", hashtags),
            ("Link in bio", "https://linktr.ee/yourbrand", links),
            ("Newsletter signup", "https://yourbrand.com/subscribe", links),
            ("Short bio", "Helping brands tell better stories, one post at a time. ✨", bios),
        ]
        for (i, seed) in seeds.enumerated() {
            context.insert(Snippet(title: seed.0, content: seed.1, sortIndex: i, category: seed.2))
        }
        try? context.save()
    }
}
