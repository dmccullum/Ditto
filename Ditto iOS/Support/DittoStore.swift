//
//  DittoStore.swift
//  DittoiOS
//
//  Owns the shared ModelContainer so every entry point — the app UI and
//  App Intents (Siri, Shortcuts, Spotlight) — talks to the same store.
//

import SwiftData
import Foundation

@MainActor
enum DittoStore {
    /// Opens the App Group store with CloudKit mirroring into
    /// iCloud.com.danielmccullum.ditto; falls back to the same store without
    /// CloudKit when sync is switched off in Settings or the build lacks the
    /// iCloud entitlement.
    static let container: ModelContainer = {
        let schema = Schema([Snippet.self, Category.self])
        #if DEBUG
        if DemoLibrary.isEnabled { return DemoLibrary.makeContainer(schema: schema) }
        #endif
        // The store lives in the App Group container so widgets can read it.
        SharedStore.migrateLegacyStoreIfNeeded()
        let syncEnabled = CloudSync.enabledSetting
        if syncEnabled { CloudSync.backUpBeforeFirstSyncIfNeeded() }
        let cloudConfig = ModelConfiguration(
            url: SharedStore.storeURL,
            cloudKitDatabase: .private(CloudSync.containerIdentifier)
        )
        let localConfig = ModelConfiguration(url: SharedStore.storeURL, cloudKitDatabase: .none)
        let container: ModelContainer
        var cloudError: (any Error)?
        do {
            guard syncEnabled else { throw CocoaError(.featureUnsupported) }
            container = try ModelContainer(for: schema, configurations: cloudConfig)
        } catch {
            if syncEnabled { cloudError = error }
            do {
                container = try ModelContainer(for: schema, configurations: localConfig)
            } catch {
                // Last resort: the local store can't be opened (e.g. an
                // incompatible schema change). Move it aside — never delete —
                // so the data stays recoverable, then start fresh.
                StoreRecovery.backupStore()
                container = try! ModelContainer(for: schema, configurations: localConfig)
            }
        }
        backfillUUIDs(container.mainContext)
        #if DEBUG
        DemoLibrary.seedSharedStoreIfEmpty(container.mainContext)
        #endif
        if !syncEnabled {
            CloudSync.shared.startDisabled(container)
        } else if let cloudError {
            CloudSync.shared.startLocal(container, reason: cloudError.localizedDescription)
        } else {
            CloudSync.shared.start(container)
        }
        WidgetSync.start()
        return container
    }()

    /// True when running the in-memory demo library (`-DittoDemo`, Debug only).
    /// Used to keep demo content out of Spotlight and Shortcuts.
    static var isDemo: Bool {
        #if DEBUG
        DemoLibrary.isEnabled
        #else
        false
        #endif
    }

    /// Give every pre-existing row a stable UUID (new rows get one in init).
    /// App Intents and Spotlight use these to identify items across launches.
    private static func backfillUUIDs(_ context: ModelContext) {
        var dirty = false
        for snippet in (try? context.fetch(FetchDescriptor<Snippet>())) ?? [] where snippet.uuid == nil {
            snippet.uuid = UUID()
            dirty = true
        }
        for category in (try? context.fetch(FetchDescriptor<Category>())) ?? [] where category.uuid == nil {
            category.uuid = UUID()
            dirty = true
        }
        if dirty { try? context.save() }
    }
}
