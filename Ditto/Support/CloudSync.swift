//
//  CloudSync.swift
//  Ditto
//
//  iCloud sync around the SwiftData store. SwiftData mirrors the store into
//  the private database of iCloud.com.danielmccullum.ditto (the Mac and iOS
//  apps share it); this type handles what SwiftData doesn't: a one-time
//  backup before the first upload, seeding the starter library only when
//  iCloud has nothing to bring down, merging exact duplicates after each
//  import, and the status line in Settings. Compiled into both apps from
//  identical copies in Ditto/Support and Ditto iOS/Support.
//

import CloudKit
import CoreData
import Foundation
import Observation
import SwiftData
import os

@MainActor
@Observable
final class CloudSync {
    static let shared = CloudSync()
    static let containerIdentifier = "iCloud.com.danielmccullum.ditto"

    enum Status: Equatable {
        /// Switched off in Settings; the library stays on this device.
        case turnedOff
        /// Waiting for the iCloud account check.
        case checking
        /// Signed in; changes sync.
        case on
        /// No iCloud account on this device; the library stays local.
        case noAccount
        /// iCloud is restricted or temporarily unavailable.
        case unavailable
        /// The store opened without CloudKit; carries the reason.
        case failed(String)
    }

    private(set) var status: Status = .checking

    /// The Settings switch, on by default. The store reads it when it opens,
    /// so a change takes effect at the next launch; until then
    /// `needsRelaunch` is true.
    var isEnabled: Bool = CloudSync.enabledSetting {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey) }
    }
    /// The switch's value when the store opened.
    @ObservationIgnored let enabledAtLaunch = CloudSync.enabledSetting
    var needsRelaunch: Bool { isEnabled != enabledAtLaunch }

    private static let enabledKey = "iCloudSyncEnabled"
    static var enabledSetting: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }
    /// End of the most recent successful import or export.
    private(set) var lastSynced: Date?
    /// Why the most recent import, export or setup failed; cleared by the
    /// next success.
    private(set) var lastError: String?

    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var pendingMerge: Task<Void, Never>?
    @ObservationIgnored private var awaitingFirstImport = false
    /// An import has succeeded since the store opened. Recorded on its own,
    /// not only while `awaitingFirstImport`, so an import that finishes
    /// during the account check isn't missed.
    @ObservationIgnored private var hasImported = false

    /// Posted on the main queue after iCloud changes are imported and the
    /// duplicate pass has run, so widgets, controls and Spotlight can
    /// refresh; ModelContext.didSave doesn't fire for imports.
    static let didImportChanges = Notification.Name("DittoCloudSyncDidImportChanges")

    nonisolated static let log = Logger(subsystem: "com.danielmccullum.ditto", category: "CloudSync")

    private static let backupDoneKey = "CloudSyncBackupDone"
    private static let librarySeededKey = "LibrarySeeded"
    /// Duplicate categories this device moved snippets out of, by UUID, with
    /// when: deleted only after an export that started later, so the moves
    /// reach iCloud before the deletion does.
    private static let awaitingExportKey = "CloudSyncCategoriesAwaitingExport"
    /// Start of the most recent successful export, across launches. An
    /// export that started after a save carries that save's changes.
    private static let lastExportKey = "CloudSyncLastExport"

    // MARK: Before the store opens

    /// Copy the existing store to `Backups/Before iCloud <date>/` next to it,
    /// once per device, before CloudKit first mirrors it. Never deleted.
    static func backUpBeforeFirstSyncIfNeeded() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: backupDoneKey) else { return }
        guard SharedStore.storeExists else {
            // Nothing to protect on a fresh install.
            defaults.set(true, forKey: backupDoneKey)
            return
        }
        let fileManager = FileManager.default
        let stamp = ISO8601DateFormatter().string(from: .now).replacingOccurrences(of: ":", with: "-")
        let folder = SharedStore.directory.appending(path: "Backups/Before iCloud \(stamp)", directoryHint: .isDirectory)
        do {
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
            for name in SharedStore.storeFiles {
                let source = SharedStore.directory.appending(path: name)
                guard fileManager.fileExists(atPath: source.path(percentEncoded: false)) else { continue }
                try fileManager.copyItem(at: source, to: folder.appending(path: name))
            }
            defaults.set(true, forKey: backupDoneKey)
            log.info("Backed up the store before the first iCloud sync to \(folder.path(percentEncoded: false), privacy: .public)")
        } catch {
            log.error("Couldn't back up the store before iCloud sync: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: After the store opens

    /// Sync is switched off: the store opened without CloudKit on purpose.
    func startDisabled(_ container: ModelContainer) {
        self.container = container
        status = .turnedOff
        seedIfFirstRun(container.mainContext)
    }

    /// Sync is switched on but the store opened without CloudKit. Doesn't
    /// seed: once sync works, the samples would upload into a library that
    /// may already be in iCloud. The next launch with CloudKit seeds if
    /// iCloud has nothing.
    func startLocal(_ container: ModelContainer, reason: String) {
        self.container = container
        status = .failed(reason)
        Self.log.error("iCloud sync is off: \(reason, privacy: .public)")
    }

    /// The store opened with CloudKit mirroring.
    func start(_ container: ModelContainer) {
        self.container = container
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main
        ) { notification in
            guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event else { return }
            let type = event.type, succeeded = event.succeeded
            let started = event.startDate, ended = event.endDate
            let message = event.error?.localizedDescription
            MainActor.assumeIsolated {
                CloudSync.shared.handle(type: type, succeeded: succeeded, started: started, ended: ended, error: message)
            }
        })
        observers.append(center.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Task { await CloudSync.shared.refreshAccountStatus() } }
        })

        Task {
            await refreshAccountStatus()
            let context = container.mainContext
            if UserDefaults.standard.bool(forKey: Self.librarySeededKey) || Self.libraryIsEmpty(context) == false {
                seedIfFirstRun(context)
                scheduleMerge()
            } else if hasImported {
                // The first import finished during the account check.
                seedIfFirstRun(context)
            } else {
                // A new device: wait for the first successful import before
                // deciding the library is empty, so the starter samples
                // never upload into an existing library. handle(type:…)
                // seeds then. Signed out or while iCloud fails, the library
                // stays empty: seeding now would upload the samples once the
                // account signs in.
                awaitingFirstImport = true
            }
        }
    }

    private func handle(type: NSPersistentCloudKitContainer.EventType, succeeded: Bool,
                        started: Date, ended: Date?, error: String?) {
        guard let ended else { return }
        if succeeded {
            lastSynced = ended
            lastError = nil
        } else if let error {
            lastError = error
            Self.log.error("iCloud \(type == .import ? "import" : type == .export ? "export" : "setup", privacy: .public) failed: \(error, privacy: .public)")
        }
        if type == .export, succeeded {
            UserDefaults.standard.set(started, forKey: Self.lastExportKey)
            // Duplicate categories whose moves this export carried can go now.
            if !Self.categoriesAwaitingExport.isEmpty { scheduleMerge() }
        }
        guard type == .import, succeeded else { return }
        hasImported = true
        if awaitingFirstImport, let container {
            awaitingFirstImport = false
            seedIfFirstRun(container.mainContext)
        }
        scheduleMerge()
    }

    func refreshAccountStatus() async {
        if case .failed = status { return }
        if status == .turnedOff { return }
        do {
            switch try await CKContainer(identifier: Self.containerIdentifier).accountStatus() {
            case .available: status = .on
            case .noAccount: status = .noAccount
            default: status = .unavailable
            }
        } catch {
            status = .unavailable
        }
    }

    // MARK: Starter library

    private static func libraryIsEmpty(_ context: ModelContext) -> Bool {
        let categories = (try? context.fetchCount(FetchDescriptor<Category>())) ?? 0
        let snippets = (try? context.fetchCount(FetchDescriptor<Snippet>())) ?? 0
        return categories == 0 && snippets == 0
    }

    /// Seed the starter library once per device, and only into an empty
    /// library, so deleting the samples never brings them back.
    private func seedIfFirstRun(_ context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.librarySeededKey) else { return }
        defaults.set(true, forKey: Self.librarySeededKey)
        guard Self.libraryIsEmpty(context) else { return }
        SampleData.seed(context)
    }

    // MARK: Duplicates

    /// Merge after imports settle; imports arrive in bursts.
    private func scheduleMerge() {
        pendingMerge?.cancel()
        pendingMerge = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let container else { return }
            Self.mergeDuplicates(in: container)
            NotificationCenter.default.post(name: Self.didImportChanges, object: nil)
        }
    }

    /// Two devices can each hold the same snippet: the starter samples, or a
    /// library imported on both. Categories with the same name become one;
    /// snippets with the same title, text and category become one, keeping
    /// the total copy count, the latest copy date and the pin. The oldest
    /// row (then the lowest UUID) wins, so every device picks the same one.
    ///
    /// A duplicate category is deleted only when it's empty and, if this
    /// device moved snippets out of it, only after an export that started after
    /// the move, so the moves reach iCloud before the deletion does. A
    /// snippet another device files into it later isn't lost either:
    /// Category.snippets nullifies, so it just becomes uncategorized.
    static func mergeDuplicates(in container: ModelContainer) {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let categories = ((try? context.fetch(FetchDescriptor<Category>())) ?? []).sorted(by: isOlder)

        var keepers: [String: Category] = [:]
        var movedSnippets = 0, deletedCategories = 0
        var awaitingExport = categoriesAwaitingExport
        let lastExport = UserDefaults.standard.object(forKey: lastExportKey) as? Date ?? .distantPast
        for category in categories {
            // Exact names only: "Projects" and "projects" can be two
            // categories someone made on purpose.
            let key = category.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else { continue }
            guard let keeper = keepers[key] else {
                keepers[key] = category
                continue
            }
            if category.snippets?.isEmpty ?? true {
                if let id = category.uuid, let movedAt = awaitingExport[id], lastExport <= movedAt { continue }
                if let id = category.uuid { awaitingExport[id] = nil }
                context.delete(category)
                deletedCategories += 1
            } else {
                for snippet in category.snippets ?? [] {
                    snippet.category = keeper
                    movedSnippets += 1
                }
                if let id = category.uuid { awaitingExport[id] = .now }
            }
        }
        // Forget categories that are gone (deleted here or elsewhere).
        let remaining = Set(categories.compactMap(\.uuid))
        awaitingExport = awaitingExport.filter { remaining.contains($0.key) }

        struct SnippetKey: Hashable { let category: PersistentIdentifier?, title: String, content: String }
        let snippets = ((try? context.fetch(FetchDescriptor<Snippet>())) ?? []).sorted(by: isOlder)
        var snippetKeepers: [SnippetKey: Snippet] = [:]
        var mergedSnippets = 0
        // Blank snippets are skipped: one may be open in an editor.
        for snippet in snippets where !snippet.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let key = SnippetKey(category: snippet.category?.persistentModelID, title: snippet.title, content: snippet.content)
            guard let keeper = snippetKeepers[key] else {
                snippetKeepers[key] = snippet
                continue
            }
            keeper.copyCount += snippet.copyCount
            keeper.isPinned = keeper.isPinned || snippet.isPinned
            if let copied = snippet.lastCopiedAt, copied > (keeper.lastCopiedAt ?? .distantPast) {
                keeper.lastCopiedAt = copied
            }
            context.delete(snippet)
            mergedSnippets += 1
        }

        guard context.hasChanges else {
            categoriesAwaitingExport = awaitingExport
            return
        }
        do {
            try context.save()
            categoriesAwaitingExport = awaitingExport
            log.info("Merged duplicates: \(mergedSnippets) snippets, moved \(movedSnippets), deleted \(deletedCategories) empty categories")
        } catch {
            log.error("Couldn't merge duplicates: \(error.localizedDescription, privacy: .public)")
        }
        // Categories emptied by this pass are deleted on a pass after the
        // next successful export; handle(type:…) schedules it.
    }

    private static var categoriesAwaitingExport: [UUID: Date] {
        get {
            let stored = UserDefaults.standard.dictionary(forKey: awaitingExportKey) as? [String: Date] ?? [:]
            return Dictionary(uniqueKeysWithValues: stored.compactMap { key, date in UUID(uuidString: key).map { ($0, date) } })
        }
        set {
            UserDefaults.standard.set(Dictionary(uniqueKeysWithValues: newValue.map { ($0.key.uuidString, $0.value) }),
                                      forKey: awaitingExportKey)
        }
    }

    private static func isOlder(_ a: Category, _ b: Category) -> Bool {
        a.createdAt != b.createdAt ? a.createdAt < b.createdAt : (a.uuid?.uuidString ?? "") < (b.uuid?.uuidString ?? "")
    }

    private static func isOlder(_ a: Snippet, _ b: Snippet) -> Bool {
        a.createdAt != b.createdAt ? a.createdAt < b.createdAt : (a.uuid?.uuidString ?? "") < (b.uuid?.uuidString ?? "")
    }

    #if DEBUG
    /// Demo library (`-DittoDemo`): show sync as on and just synced, without touching iCloud.
    func showDemoStatus() {
        status = .on
        lastSynced = .now
    }
    #endif

    // MARK: Settings text

    var summary: String {
        switch status {
        case .turnedOff: "Off"
        case .checking: "Checking…"
        case .on:
            if lastError != nil { "Not Syncing" }
            else if let lastSynced { "Synced \(lastSynced.formatted(.relative(presentation: .named)))" }
            else { "On" }
        case .noAccount: "Off"
        case .unavailable: "Unavailable"
        case .failed: "Off"
        }
    }

    var detail: String {
        switch status {
        case .turnedOff:
            return "Snippets stay on this device. Your library in iCloud is kept, and syncs again when you turn this back on."
        case .checking:
            return "Checking your iCloud account."
        case .on:
            if let lastError {
                return "Ditto couldn't reach iCloud and will try again. Changes stay on this device until then. (\(lastError))"
            }
            return "Snippets and categories sync with Ditto on your other devices signed in to this Apple Account."
        case .noAccount:
            return "Sign in to iCloud to sync snippets with your other devices. Until then they stay on this device."
        case .unavailable:
            return "iCloud isn't available right now. Changes stay on this device and sync when it is."
        case .failed(let reason):
            return "Ditto couldn't start iCloud sync, so snippets stay on this device. \(reason)"
        }
    }
}
